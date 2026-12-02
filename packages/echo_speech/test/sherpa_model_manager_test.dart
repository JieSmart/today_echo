/// SherpaModelManager 的单元测试：用假下载器与小模型清单验证
/// 环境检查与推荐、测速选源、逐文件下载、断点续传、校验失败换源、暂停续传、
/// 切换档位后删除旧档的独有文件。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const gh = 'https://github.com/k2-fsa/sherpa-onnx/releases/download';
const hf = 'https://hf-mirror.com';
const ms = 'https://www.modelscope.cn';

/// 可编程的假下载器：按 URL 返回内容；可模拟续传、失败、连通性与暂停。
final class FakeDownloader implements ModelDownloader {
  FakeDownloader(this.contents, {this.reachableSources = const {}});

  final Map<String, List<int>> contents;

  /// URL 前缀 → 是否可达；缺失表示该来源不可达。
  final Set<String> reachableSources;

  final downloads = <String>[];
  final probed = <String>[];
  final resumedFrom = <String, int>{};
  final failUrls = <String>{};

  /// URL 含此片段的文件下载到一半时挂起，直到 [cancel] 被调用。
  String? hangOn;
  Completer<void>? _hang;

  @override
  Stream<int> download({required String url, required String savePath}) async* {
    downloads.add(url);
    if (failUrls.contains(url)) throw const SocketException('connection refused');
    final bytes = contents[url];
    if (bytes == null) throw StateError('假下载器没有配置 $url');
    final file = File(savePath);
    final existing = file.existsSync() ? file.lengthSync() : 0;
    if (existing > 0) resumedFrom[url] = existing;
    final sink = file.openWrite(mode: FileMode.append);
    try {
      for (var i = existing; i < bytes.length; i++) {
        sink.add([bytes[i]]);
        if (hangOn != null && url.contains(hangOn!) && i + 1 == bytes.length ~/ 2) {
          await sink.flush();
          final hang = _hang = Completer<void>();
          yield i + 1;
          await hang.future;
          throw const DownloadCancelled();
        }
        yield i + 1;
      }
    } finally {
      await sink.close();
    }
  }

  @override
  Future<Duration> probe(String url, {Duration timeout = Duration.zero}) async {
    probed.add(url);
    for (final prefix in reachableSources) {
      if (url.startsWith(prefix)) return const Duration(milliseconds: 50);
    }
    throw const SocketException('unreachable');
  }

  @override
  void cancel() {
    final hang = _hang;
    if (hang != null && !hang.isCompleted) hang.complete();
  }
}

final class FakeDevice implements DeviceProbe {
  FakeDevice({this.memory = 16 << 30, this.free = 100 << 30});

  final int? memory;
  final int? free;

  @override
  bool get isMobile => false;
  @override
  Future<String> platformLabel() async => 'macOS 测试机';
  @override
  Future<int?> totalMemoryBytes() async => memory;
  @override
  Future<int?> freeDiskBytes(String path) async => free;
}

/// 测试文件：路径 + 内容；体积与 sha256 由内容算出。
/// [onModelScope] 为 true 时该文件只在 ModelScope 提供单文件（hf/github 为 null）。
final class Fixture {
  Fixture(
    this.path,
    this.content, {
    this.kind = SpeechModelKind.asr,
    this.onGithub = true,
    this.onModelScope = false,
  });

  final String path;
  final String content;
  final SpeechModelKind kind;
  final bool onGithub;
  final bool onModelScope;

  List<int> get bytes => utf8.encode(content);

  ModelFile get file => ModelFile(
    kind: kind,
    path: path,
    bytes: bytes.length,
    sha256: sha256.convert(bytes).toString(),
    hf: onModelScope ? null : 'fake/$path',
    github: onGithub && !onModelScope ? 'fake/$path' : null,
    modelscope: onModelScope ? 'fake/repo/resolve/master/$path' : null,
  );
}

/// 内存版配置存储（模拟应用注入的 SQLite `ConfigStore`）。
final class FakeConfigStore implements ConfigStore {
  final values = <String, String>{};

  /// 写入过的键（按顺序；含 null 删除）——用于断言自动补默认只写一次。
  final writes = <String>[];

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async {
    writes.add(key);
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

void main() {
  final shared = Fixture('vad/vad.onnx', 'shared-vad', kind: SpeechModelKind.vad);
  final low = Fixture('asr/low/model.onnx', 'low-model-content');
  final mid = Fixture('asr/mid/model.onnx', 'medium-model-content!!');
  final midHfOnly = Fixture('asr/mid/tokens.txt', 'tokens', onGithub: false);
  final high = Fixture('asr/high/model.onnx', 'high-model-content-is-the-biggest');
  final all = [shared, low, mid, midHfOnly, high];

  late Directory root;
  late FakeDownloader downloader;
  final tiers = {
    ModelTier.low: [shared.file, low.file],
    ModelTier.medium: [shared.file, mid.file, midHfOnly.file],
    ModelTier.high: [shared.file, high.file],
  };

  Map<String, List<int>> contents() => {
    for (final f in all) ...{
      f.file.urlFor(DownloadSource.github): f.bytes,
      f.file.urlFor(DownloadSource.hfMirror): f.bytes,
      f.file.urlFor(DownloadSource.modelScope): f.bytes,
    },
  };

  setUp(() async {
    root = await Directory.systemTemp.createTemp('echo_models');
    downloader = FakeDownloader(contents(), reachableSources: {gh, hf});
  });

  tearDown(() => root.delete(recursive: true));

  SherpaModelManager manager() => SherpaModelManager(
    modelsRoot: root.path,
    device: FakeDevice(),
    tierFiles: tiers,
    downloader: downloader,
    probeFile: shared.file,
  );

  File onDisk(Fixture f) => File(p.join(root.path, f.path));

  group('环境检查', () {
    test('可达来源排在前面，第一个可达的作为推荐来源', () async {
      final report = await manager().checkEnvironment();
      expect(report.probes.map((p) => p.source), [
        DownloadSource.github,
        DownloadSource.hfMirror,
        DownloadSource.modelScope,
      ]);
      expect(report.bestSource!.source, DownloadSource.github);
      expect(report.network, CheckLevel.ok);
      expect(report.platformLabel, 'macOS 测试机');
      expect(report.recommended, ModelTier.medium);
    });

    test('GitHub 不可达时选镜像；全部不可达时网络为 blocked', () async {
      downloader = FakeDownloader(contents(), reachableSources: {hf});
      expect((await manager().checkEnvironment()).bestSource!.source, DownloadSource.hfMirror);
      downloader = FakeDownloader(contents());
      final report = await manager().checkEnvironment();
      expect(report.bestSource, isNull);
      expect(report.network, CheckLevel.blocked);
      expect(report.probes.every((p) => p.error != null), isTrue);
    });

    test('ModelScope 源被探测，且探测 URL 是 Qwen3-1.7B tokenizer 小文件', () async {
      downloader = FakeDownloader(contents(), reachableSources: {gh, hf, ms});
      final report = await manager().checkEnvironment();
      expect(report.probes.map((p) => p.source), contains(DownloadSource.modelScope));
      expect(downloader.probed.where((u) => u.startsWith(ms)).toList(), [
        kModelScopeProbeFile.urlFor(DownloadSource.modelScope),
      ]);
    });

    test('默认推荐中档；内存或空间不足时推荐低档；从不自动推荐高档', () {
      final m = manager();
      const g = 1 << 30;
      ModelTier rec(int? mem, int? free, {bool mobile = false}) =>
          m.recommendTier(memoryBytes: mem, freeDiskBytes: free, isMobile: mobile);
      expect(rec(24 * g, 500 * g), ModelTier.medium);
      expect(rec(3 * g, 500 * g), ModelTier.low);
      expect(rec(4 * g, 500 * g, mobile: true), ModelTier.low);
      expect(rec(8 * g, 500 * g, mobile: true), ModelTier.medium);
      expect(rec(24 * g, 100), ModelTier.low);
      expect(rec(null, null), ModelTier.medium);
    });

    test('磁盘检查：放不下为 blocked，余量少于 5GB 为 warning', () {
      const g = 1 << 30;
      EnvironmentReport r(int free) => EnvironmentReport(
        platformLabel: '',
        totalMemoryBytes: 8 * g,
        freeDiskBytes: free,
        probes: const [],
        recommended: ModelTier.medium,
        installed: null,
      );
      expect(r(g ~/ 2).diskFor(200 << 20), CheckLevel.blocked);
      expect(r(3 * g).diskFor(200 << 20), CheckLevel.warning);
      expect(r(50 * g).diskFor(200 << 20), CheckLevel.ok);
    });

    test('tiers() 给出各档下载体积与术语表支持', () {
      final infos = manager().tiers();
      expect(infos.map((i) => i.tier), ModelTier.values);
      expect(infos.firstWhere((i) => i.tier == ModelTier.high).supportsGlossary, isTrue);
      // max 档同为 Qwen3 系，支持术语表。
      expect(infos.firstWhere((i) => i.tier == ModelTier.max).supportsGlossary, isTrue);
      expect(
        infos.firstWhere((i) => i.tier == ModelTier.low).downloadBytes,
        shared.bytes.length + low.bytes.length,
      );
    });
  });

  group('安装', () {
    test('逐文件下载、校验后就绪，并记录档位', () async {
      final m = manager();
      expect(await m.isReady(), isFalse);
      final snaps = await m.install(ModelTier.medium).toList();
      expect(snaps.last.isDone, isTrue);
      expect(snaps.last.fraction, 1);
      expect(snaps.last.remaining, Duration.zero);
      expect(await m.installedTier(), ModelTier.medium);
      expect(onDisk(mid).readAsStringSync(), mid.content);
      expect(File(p.join(root.path, 'tier.txt')).readAsStringSync(), 'medium');
      final received = snaps.map((s) => s.receivedBytes).toList();
      for (var i = 1; i < received.length; i++) {
        expect(received[i], greaterThanOrEqualTo(received[i - 1]));
      }
    });

    test('注入 ConfigStore 时档位写入配置库、不生成 tier.txt，并能从库读回', () async {
      final config = FakeConfigStore();
      final m = SherpaModelManager(
        modelsRoot: root.path,
        device: FakeDevice(),
        tierFiles: tiers,
        downloader: downloader,
        probeFile: shared.file,
        config: config,
      );

      await m.install(ModelTier.medium).drain<void>();

      expect(config.values[ConfigKeys.modelTier], 'medium');
      expect(File(p.join(root.path, 'tier.txt')).existsSync(), isFalse);
      expect(await m.installedTier(), ModelTier.medium);

      // remove 同步清理配置库里的档位键。
      await m.remove(ModelTier.medium);
      expect(config.values.containsKey(ConfigKeys.modelTier), isFalse);
      expect(await m.installedTier(), isNull);
    });

    test('自动选可达来源；GitHub 没有单文件的回落到镜像', () async {
      await manager().install(ModelTier.medium).drain<void>();
      expect(downloader.downloads, contains('$gh/fake/${shared.path}'));
      expect(downloader.downloads, contains('$hf/fake/${midHfOnly.path}'));
    });

    test('只在 ModelScope 提供单文件的文件：任何来源都直接下 ModelScope，不重复尝试', () async {
      final msOnly = Fixture('asr/ms-only/model.onnx', 'ms-only-content', onModelScope: true);
      downloader = FakeDownloader(
        {
          shared.file.urlFor(DownloadSource.github): shared.bytes,
          shared.file.urlFor(DownloadSource.hfMirror): shared.bytes,
          msOnly.file.urlFor(DownloadSource.modelScope): msOnly.bytes,
        },
        reachableSources: {gh, hf, ms},
      );
      final m = SherpaModelManager(
        modelsRoot: root.path,
        device: FakeDevice(),
        tierFiles: {
          ModelTier.max: [shared.file, msOnly.file],
        },
        downloader: downloader,
        probeFile: shared.file,
      );
      await m.install(ModelTier.max, source: DownloadSource.github).drain<void>();
      // github / hfMirror 对该文件的 urlFor 回落到同一 ModelScope 地址，
      // 去重后只发一次下载请求。
      expect(downloader.downloads.where((u) => u.contains('ms-only')), hasLength(1));
      expect(downloader.downloads.singleWhere((u) => u.contains('ms-only')), startsWith(ms));
      expect(await m.installedTier(), ModelTier.max);
    });

    test('installedTier：marker 缺失时也能扫出已装齐的 max 档', () async {
      final msOnly = Fixture('asr/ms-only/model.onnx', 'ms-only-content', onModelScope: true);
      final m = SherpaModelManager(
        modelsRoot: root.path,
        device: FakeDevice(),
        tierFiles: {
          ModelTier.max: [shared.file, msOnly.file],
        },
        downloader: downloader,
        probeFile: shared.file,
      );
      for (final f in [shared, msOnly]) {
        onDisk(f)
          ..createSync(recursive: true)
          ..writeAsBytesSync(f.bytes);
      }
      expect(await m.installedTier(), ModelTier.max);
    });

    test('已存在且大小正确的文件跳过', () async {
      final m = manager();
      await m.install(ModelTier.medium).drain<void>();
      downloader.downloads.clear();
      await m.install(ModelTier.medium).drain<void>();
      expect(downloader.downloads, isEmpty);
    });

    test('断点续传：.part 已有部分内容时从断点继续', () async {
      File('${onDisk(mid).path}.part')
        ..createSync(recursive: true)
        ..writeAsBytesSync(mid.bytes.sublist(0, 5));
      final first = await manager().install(ModelTier.medium).first;
      expect(first.files.firstWhere((f) => f.name == 'model.onnx').receivedBytes, 5);
      await manager().install(ModelTier.medium).drain<void>();
      expect(downloader.resumedFrom.values, contains(5));
      expect(onDisk(mid).readAsStringSync(), mid.content);
    });

    test('校验失败删除坏文件并换另一个来源重试', () async {
      downloader.contents[mid.file.urlFor(DownloadSource.github)] = utf8.encode(
        'X' * mid.bytes.length,
      );
      await manager().install(ModelTier.medium).drain<void>();
      expect(onDisk(mid).readAsStringSync(), mid.content);
      expect(downloader.downloads.where((u) => u.endsWith(mid.path)), hasLength(2));
    });

    test('两个来源都失败时抛出中文错误，档位不被标记', () async {
      downloader.failUrls.addAll([
        high.file.urlFor(DownloadSource.github),
        high.file.urlFor(DownloadSource.hfMirror),
      ]);
      final m = manager();
      await expectLater(
        m.install(ModelTier.high).drain<void>(),
        throwsA(
          isA<SpeechModelException>().having((e) => e.message, 'message', contains('网络连接失败')),
        ),
      );
      expect(await m.installedTier(), isNull);
    });

    test('暂停：流以 ModelDownloadPaused 结束，已下载部分保留并可续传', () async {
      final m = manager();
      downloader.hangOn = high.path;
      final half = high.bytes.length ~/ 2;
      final done = Completer<Object?>();
      m
          .install(ModelTier.high, source: DownloadSource.github)
          .listen(
            (s) {
              final cur = s.current;
              if (cur != null && cur.name == 'model.onnx' && cur.receivedBytes == half) m.pause();
            },
            onError: (Object e) => done.complete(e),
            onDone: () {
              if (!done.isCompleted) done.complete(null);
            },
          );
      expect(await done.future, isA<ModelDownloadPaused>());
      expect(File('${onDisk(high).path}.part').lengthSync(), half);

      downloader.hangOn = null;
      await m.install(ModelTier.high).drain<void>();
      expect(await m.installedTier(), ModelTier.high);
      expect(downloader.resumedFrom[high.file.urlFor(DownloadSource.github)], half);
    });

    test('切换档位：新档完成后删除旧档的独有文件，共用文件保留', () async {
      final m = manager();
      await m.install(ModelTier.medium).drain<void>();
      await m.install(ModelTier.high).drain<void>();
      expect(await m.installedTier(), ModelTier.high);
      expect(onDisk(mid).existsSync(), isFalse);
      expect(onDisk(midHfOnly).existsSync(), isFalse);
      expect(Directory(p.join(root.path, 'asr/mid')).existsSync(), isFalse);
      expect(onDisk(shared).existsSync(), isTrue);
    });

    test('remainingBytesFor 扣除已完成部分', () async {
      final m = manager();
      expect(m.remainingBytesFor(ModelTier.low), shared.bytes.length + low.bytes.length);
      await m.install(ModelTier.medium).drain<void>();
      expect(m.remainingBytesFor(ModelTier.low), low.bytes.length);
    });

    test('remove 删除该档文件与档位标记', () async {
      final m = manager();
      await m.install(ModelTier.low).drain<void>();
      await m.remove(ModelTier.low);
      expect(await m.installedTier(), isNull);
      expect(onDisk(low).existsSync(), isFalse);
    });

    test('remove 未安装的档位：保留已安装档的文件与标记', () async {
      final m = manager();
      await m.install(ModelTier.medium).drain<void>();
      // 用户在模型页删除低档（未安装）：不能误伤已安装的中档。
      await m.remove(ModelTier.low);
      expect(await m.installedTier(), ModelTier.medium);
      expect(onDisk(mid).existsSync(), isTrue);
      expect(onDisk(midHfOnly).existsSync(), isTrue);
      expect(File(p.join(root.path, 'tier.txt')).readAsStringSync(), 'medium');
      // 共用文件按 keep 集合保留。
      expect(onDisk(shared).existsSync(), isTrue);
    });

    test('remove 已安装档但另一档文件也在时只删目标档（keep 集合）', () async {
      final m = manager();
      await m.install(ModelTier.low).drain<void>();
      // 手动放入高档文件但未安装（marker 仍是 low）。
      onDisk(high)
        ..createSync(recursive: true)
        ..writeAsBytesSync(high.bytes);
      await m.remove(ModelTier.low);
      expect(onDisk(low).existsSync(), isFalse);
      // 已安装档是 low 本身（installed == tier），keep 集合为空 →
      // shared 属于 low 档文件会被删；high 不属于 low 档，不该被删。
      expect(onDisk(high).existsSync(), isTrue, reason: '非目标档文件不应被删');
    });

    test('installedTier：marker 缺失时按 中 → 低 → 高 扫描文件推断', () async {
      // 手动拷贝模型（无 tier.txt）。
      for (final f in [shared, mid, midHfOnly]) {
        onDisk(f)
          ..createSync(recursive: true)
          ..writeAsBytesSync(f.bytes);
      }
      expect(await manager().installedTier(), ModelTier.medium);
    });

    test('installedTier：marker 内容为垃圾值时同样走文件推断', () async {
      File(p.join(root.path, 'tier.txt'))
        ..createSync(recursive: true)
        ..writeAsStringSync('not-a-tier');
      for (final f in [shared, low]) {
        onDisk(f)
          ..createSync(recursive: true)
          ..writeAsBytesSync(f.bytes);
      }
      expect(await manager().installedTier(), ModelTier.low);
    });

    test('installedTier：文件不全（大小不符）不算已安装', () async {
      File(p.join(root.path, 'tier.txt'))
        ..createSync(recursive: true)
        ..writeAsStringSync('low');
      onDisk(shared)
        ..createSync(recursive: true)
        ..writeAsBytesSync(shared.bytes);
      onDisk(low)
        ..createSync(recursive: true)
        ..writeAsBytesSync(utf8.encode('truncated')); // 大小不符
      expect(await manager().installedTier(), isNull);
    });

    test('下载产物大小不符（服务端截断）：换源重试，最终产物完整或报错', () async {
      // 两个来源都返回截断内容（少于清单字节数）。
      for (final source in DownloadSource.values) {
        downloader.contents[mid.file.urlFor(source)] = mid.bytes.sublist(0, 3);
      }
      final m = manager();
      await expectLater(
        m.install(ModelTier.medium).drain<void>(),
        throwsA(isA<SpeechModelException>()),
      );
      // 没有产出坏文件，也没有遗留 .part（被校验删除）。
      expect(onDisk(mid).existsSync(), isFalse);
      expect(File('${onDisk(mid).path}.part').existsSync(), isFalse);
      expect(await m.installedTier(), isNull);
    });
  });

  group('manifestFor', () {
    test('空目录：全部 waiting、0 已收，总量与清单一致', () {
      final files = manager().manifestFor(ModelTier.medium);
      expect(files, hasLength(3));
      expect(files.every((f) => f.state == FileState.waiting), isTrue);
      expect(files.every((f) => f.receivedBytes == 0), isTrue);
      expect(
        files.fold<int>(0, (s, f) => s + f.totalBytes),
        shared.bytes.length + mid.bytes.length + midHfOnly.bytes.length,
      );
    });

    test('已完整落盘的文件标 done，.part 带已收字节，缺失为 waiting 0', () async {
      // 先完整安装中档（shared 等文件落盘），再给高档放半个 .part。
      await manager().install(ModelTier.medium).drain<void>();
      File('${onDisk(high).path}.part')
        ..createSync(recursive: true)
        ..writeAsBytesSync(high.bytes.sublist(0, 10));
      final files = manager().manifestFor(ModelTier.high);
      // 共用文件已完整落盘 → done（下载时会跳过）。
      final sharedFile = files.firstWhere((f) => f.name == shared.file.name);
      expect(sharedFile.state, FileState.done);
      expect(sharedFile.receivedBytes, shared.bytes.length);
      // 高档独有文件只有 .part → waiting、已收断点字节。
      final highFile = files.firstWhere((f) => f.state != FileState.done);
      expect(highFile.state, FileState.waiting);
      expect(highFile.receivedBytes, 10);
      expect(highFile.totalBytes, high.bytes.length);
    });

    test('已装档位缺实时字幕模型时，liveAsr 文件显示为待下载', () {
      final liveAsr = Fixture('live/zip.onnx', 'live-model', kind: SpeechModelKind.liveAsr);
      final m = SherpaModelManager(
        modelsRoot: root.path,
        device: FakeDevice(),
        tierFiles: {
          ModelTier.medium: [shared.file, mid.file, liveAsr.file],
        },
        downloader: downloader,
        probeFile: shared.file,
      );
      // 档位本体（shared + mid）落盘，liveAsr 缺失。
      for (final f in [shared, mid]) {
        onDisk(f)
          ..createSync(recursive: true)
          ..writeAsBytesSync(f.bytes);
      }
      final files = m.manifestFor(ModelTier.medium);
      expect(files.firstWhere((f) => f.kind == SpeechModelKind.liveAsr).state, FileState.waiting);
      expect(files.firstWhere((f) => f.kind == SpeechModelKind.vad).state, FileState.done);
    });

    test('与 install() 首个快照逐文件一致：下载前看到的 = 实际下载做的', () async {
      File('${onDisk(mid).path}.part')
        ..createSync(recursive: true)
        ..writeAsBytesSync(mid.bytes.sublist(0, 5));
      final m = manager();
      final manifest = m.manifestFor(ModelTier.medium);
      final first = await m.install(ModelTier.medium).first;
      expect(first.files, hasLength(manifest.length));
      for (var i = 0; i < manifest.length; i++) {
        expect(first.files[i].kind, manifest[i].kind);
        expect(first.files[i].name, manifest[i].name);
        expect(first.files[i].totalBytes, manifest[i].totalBytes);
        expect(first.files[i].receivedBytes, manifest[i].receivedBytes);
        expect(first.files[i].state, manifest[i].state);
      }
    });

    test('返回不可变列表，外部修改不影响后续读取', () {
      final m = manager();
      expect(() => m.manifestFor(ModelTier.low).clear(), throwsUnsupportedError);
    });
  });

  group('实时字幕目录：伪流式 offline-pseudo', () {
    // 目录来自内置清单（kLiveAsrOptions），与测试注入的 tierFiles 无关；
    // 伪流式无文件清单，全部断言不需要任何落盘文件。
    SherpaModelManager pseudoManager(FakeConfigStore? config) => SherpaModelManager(
      modelsRoot: root.path,
      device: FakeDevice(),
      tierFiles: tiers,
      downloader: downloader,
      probeFile: shared.file,
      config: config,
    );

    test('目录含伪流式项：体积 0，且未落盘任何文件即视为已安装', () async {
      final m = pseudoManager(null);
      final catalog = m.liveAsrCatalog();
      expect(catalog.map((o) => o.id), contains(kPseudoLiveAsrOptionId));
      expect(catalog.firstWhere((o) => o.id == kPseudoLiveAsrOptionId).downloadBytes, 0);
      expect(await m.liveAsrInstalled(kPseudoLiveAsrOptionId), isTrue);
      expect(await m.liveAsrReady(), isFalse, reason: '未选用时不算就绪');
    });

    test('installLiveAsr 不触发任何下载，只写选用标记并就绪', () async {
      final config = FakeConfigStore();
      final m = pseudoManager(config);
      final snaps = await m.installLiveAsr(kPseudoLiveAsrOptionId).toList();
      expect(downloader.downloads, isEmpty, reason: '伪流式无需下载任何文件');
      expect(config.values[ConfigKeys.liveAsrModel], kPseudoLiveAsrOptionId);
      expect(await m.liveAsrSelected(), kPseudoLiveAsrOptionId);
      expect(await m.liveAsrReady(), isTrue);
      // 快照空表：总量 0、已完成。
      expect(snaps.last.files, isEmpty);
      expect(snaps.last.isDone, isTrue);
    });

    test('ensureLiveAsrDefault：已装档位且从未选择时补伪流式，只补一次且不写 touched', () async {
      final config = FakeConfigStore();
      final m = pseudoManager(config);
      await m.install(ModelTier.medium).drain<void>();
      expect(await m.liveAsrSelected(), isNull);

      await m.ensureLiveAsrDefault();
      expect(await m.liveAsrSelected(), kPseudoLiveAsrOptionId);
      expect(config.values[ConfigKeys.liveAsrModel], kPseudoLiveAsrOptionId);
      expect(config.values.containsKey(ConfigKeys.liveAsrChoiceTouched), isFalse);
      expect(config.writes.where((k) => k == ConfigKeys.liveAsrModel), hasLength(1));

      // 再跑一次（模拟下次启动）：已有选用，不重复写。
      await m.ensureLiveAsrDefault();
      expect(config.writes.where((k) => k == ConfigKeys.liveAsrModel), hasLength(1));
    });

    test('ensureLiveAsrDefault：touched 后不补（用户主动删除过）', () async {
      final config = FakeConfigStore();
      final m = pseudoManager(config);
      await m.install(ModelTier.medium).drain<void>();
      await m.markLiveAsrChoiceTouched();
      expect(config.values[ConfigKeys.liveAsrChoiceTouched], 'true');

      await m.ensureLiveAsrDefault();
      expect(await m.liveAsrSelected(), isNull);
      expect(config.values.containsKey(ConfigKeys.liveAsrModel), isFalse);
    });

    test('ensureLiveAsrDefault：未装档位不补', () async {
      final config = FakeConfigStore();
      final m = pseudoManager(config);
      expect(await m.installedTier(), isNull);
      await m.ensureLiveAsrDefault();
      expect(await m.liveAsrSelected(), isNull);
      expect(config.writes, isEmpty);
    });

    test('ensureLiveAsrDefault：已有选用型号不覆盖', () async {
      final config = FakeConfigStore();
      final m = pseudoManager(config);
      await m.install(ModelTier.medium).drain<void>();
      await config.write(ConfigKeys.liveAsrModel, 'paraformer');
      final writesBefore = config.writes.length;

      await m.ensureLiveAsrDefault();
      expect(config.values[ConfigKeys.liveAsrModel], 'paraformer');
      expect(config.writes, hasLength(writesBefore));
    });

    test('manifestForLiveAsr 为空表，removeLiveAsr 清除选用', () async {
      final config = FakeConfigStore();
      final m = pseudoManager(config);
      await m.installLiveAsr(kPseudoLiveAsrOptionId).drain<void>();
      expect(m.manifestForLiveAsr(kPseudoLiveAsrOptionId), isEmpty);
      await m.removeLiveAsr(kPseudoLiveAsrOptionId);
      expect(config.values.containsKey(ConfigKeys.liveAsrModel), isFalse);
      expect(await m.liveAsrSelected(), isNull);
    });
  });

  group('ModelDownloadSnapshot', () {
    const files = [
      FileProgress(
        kind: SpeechModelKind.asr,
        name: 'a',
        totalBytes: 1000,
        receivedBytes: 400,
        state: FileState.downloading,
      ),
    ];

    test('剩余时间按速度估算', () {
      const s = ModelDownloadSnapshot(
        tier: ModelTier.medium,
        source: DownloadSource.github,
        files: files,
        bytesPerSecond: 200,
      );
      expect(s.remaining, const Duration(seconds: 3));
      expect(s.fraction, 0.4);
      expect(s.current!.name, 'a');
    });

    test('速度未知时剩余时间为 null', () {
      const s = ModelDownloadSnapshot(
        tier: ModelTier.medium,
        source: DownloadSource.github,
        files: files,
        bytesPerSecond: 0,
      );
      expect(s.remaining, isNull);
    });
  });
}
