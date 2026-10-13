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

/// 可编程的假下载器：按 URL 返回内容；可模拟续传、失败、测速结果与暂停。
final class FakeDownloader implements ModelDownloader {
  FakeDownloader(this.contents, {this.speeds = const {}});

  final Map<String, List<int>> contents;

  /// URL 前缀 → 测速结果（字节/秒）；缺失表示该来源不可达。
  final Map<String, double> speeds;

  final downloads = <String>[];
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
  Future<({double bytesPerSecond, Duration latency})> probe(
    String url, {
    int sampleBytes = 0,
    Duration timeout = Duration.zero,
  }) async {
    for (final e in speeds.entries) {
      if (url.startsWith(e.key)) {
        return (bytesPerSecond: e.value, latency: const Duration(milliseconds: 50));
      }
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
final class Fixture {
  Fixture(this.path, this.content, {this.kind = SpeechModelKind.asr, this.onGithub = true});

  final String path;
  final String content;
  final SpeechModelKind kind;
  final bool onGithub;

  List<int> get bytes => utf8.encode(content);

  ModelFile get file => ModelFile(
    kind: kind,
    path: path,
    bytes: bytes.length,
    sha256: sha256.convert(bytes).toString(),
    hf: 'fake/$path',
    github: onGithub ? 'fake/$path' : null,
  );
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
    },
  };

  setUp(() async {
    root = await Directory.systemTemp.createTemp('echo_models');
    downloader = FakeDownloader(contents(), speeds: {gh: 2e6, hf: 1e6});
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
    test('测速按速度排序，最快的作为推荐来源', () async {
      final report = await manager().checkEnvironment();
      expect(report.probes.map((p) => p.source), [DownloadSource.github, DownloadSource.hfMirror]);
      expect(report.bestSource!.source, DownloadSource.github);
      expect(report.network, CheckLevel.ok);
      expect(report.platformLabel, 'macOS 测试机');
      expect(report.recommended, ModelTier.medium);
    });

    test('GitHub 不可达时选镜像；全部不可达时网络为 blocked', () async {
      downloader = FakeDownloader(contents(), speeds: {hf: 1e6});
      expect((await manager().checkEnvironment()).bestSource!.source, DownloadSource.hfMirror);
      downloader = FakeDownloader(contents());
      final report = await manager().checkEnvironment();
      expect(report.bestSource, isNull);
      expect(report.network, CheckLevel.blocked);
      expect(report.probes.every((p) => p.error != null), isTrue);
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

    test('自动选最快来源；GitHub 没有单文件的回落到镜像', () async {
      await manager().install(ModelTier.medium).drain<void>();
      expect(downloader.downloads, contains('$gh/fake/${shared.path}'));
      expect(downloader.downloads, contains('$hf/fake/${midHfOnly.path}'));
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
