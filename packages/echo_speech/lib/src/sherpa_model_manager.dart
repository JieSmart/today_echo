/// 模型管理实现：环境检查（连通性选源、空间、内存）→ 按档逐文件下载（断点续传）→
/// sha256 校验 → 原子落盘 → 清理其他档位的独有文件。
///
/// 目录布局：`<modelsRoot>/<ModelFile.path>`；下载中的文件写在 `<path>.part`，
/// 校验通过后 rename 为正式文件，因此中途断电或暂停不会留下「看似可用」的坏文件，
/// 而 `.part` 会在下次下载时续传。当前档位记录在应用注入的 `ConfigStore`
/// （SQLite 的 `model.tier` 键）；未注入时回退到 `<modelsRoot>/tier.txt`。
library;

import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:echo_core/echo_core.dart';
import 'package:path/path.dart' as p;

import 'model_downloader.dart';
import 'model_manifest.dart';

/// 模型安装/删除链路的日志标签（与转写、降噪同属语音链路）。
const _logTag = '语音';

/// 模型下载/校验过程中的失败（消息为中文，可直接展示）。
class SpeechModelException implements Exception {
  SpeechModelException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 读取物理内存与剩余空间等平台信息（由 App 层按平台注入）。
abstract interface class DeviceProbe {
  /// 例如「macOS 26.6 · Apple M4 Pro」。
  Future<String> platformLabel();
  Future<int?> totalMemoryBytes();
  Future<int?> freeDiskBytes(String path);

  /// 是否为移动设备（影响推荐档位）。
  bool get isMobile;
}

/// 基于 sherpa-onnx 模型清单的 [ModelManager] 实现。
final class SherpaModelManager implements ModelManager {
  SherpaModelManager({
    required this.modelsRoot,
    required this._device,
    Map<ModelTier, List<ModelFile>>? tierFiles,
    ModelDownloader? downloader,
    ModelFile? probeFile,
    this.config,
    this.verifyHashes = true,
    this._speedWindow = const Duration(seconds: 3),
  }) : _tierFiles = tierFiles ?? kTierFiles,
       _downloader = downloader ?? DioModelDownloader(),
       _probeFile = probeFile ?? kProbeFile;

  final String modelsRoot;
  final DeviceProbe _device;
  final Map<ModelTier, List<ModelFile>> _tierFiles;
  final ModelDownloader _downloader;
  final ModelFile _probeFile;
  final Duration _speedWindow;

  /// 应用注入的配置存储（生产为 SQLite）；null 时档位标记回退到 `tier.txt`。
  ///
  /// 保留文件回退是为了让 echo_speech 的既有测试与验收包无需装配数据库。
  final ConfigStore? config;

  /// 下载完成后是否做 sha256 校验（测试可关闭以加快速度）。
  final bool verifyHashes;

  bool _pauseRequested = false;

  File get _tierMarker => File(p.join(modelsRoot, 'tier.txt'));

  String _abs(ModelFile f) => p.join(modelsRoot, f.path);

  List<ModelFile> _files(ModelTier tier) => _tierFiles[tier] ?? const [];

  /// 某档的模型路径。
  SpeechModelPaths pathsFor(ModelTier tier) => SpeechModelPaths(modelsRoot, tier);

  bool _filesPresent(ModelTier tier) {
    // 实时字幕模型（liveAsr）不参与档位完整性判定：老安装缺它时档位仍视为
    // 已安装（后处理照常），只是录制没有实时字幕，由模型页单独补全。
    final files = _files(tier).where((f) => f.kind != SpeechModelKind.liveAsr);
    var any = false;
    for (final f in files) {
      any = true;
      final file = File(_abs(f));
      if (!file.existsSync() || file.lengthSync() != f.bytes) return false;
    }
    return any;
  }

  /// 实时字幕选用标记的回退文件（未注入 ConfigStore 时用）。
  File get _liveAsrMarker => File(p.join(modelsRoot, 'live_asr.txt'));

  /// 用户手动操作过实时字幕型号的回退标记（未注入 ConfigStore 时用）。
  File get _liveAsrChoiceMarker => File(p.join(modelsRoot, 'live_asr_choice_touched.txt'));

  @override
  Future<ModelTier?> installedTier() async {
    final config = this.config;
    final recorded = config != null
        ? await config.read(ConfigKeys.modelTier)
        : (_tierMarker.existsSync() ? _tierMarker.readAsStringSync().trim() : null);
    if (recorded != null) {
      final name = recorded.trim();
      for (final t in ModelTier.values) {
        if (t.name == name && _filesPresent(t)) {
          EchoLog.debug(_logTag, '已安装档位：${t.name}（按记录 $name）');
          return t;
        }
      }
    }
    // 标记缺失（如手动拷贝模型）时，按「中 → 低 → 高 → max」找一个文件齐全的档位。
    for (final t in const [ModelTier.medium, ModelTier.low, ModelTier.high, ModelTier.max]) {
      if (_filesPresent(t)) {
        EchoLog.debug(_logTag, '已安装档位：${t.name}（按文件齐全度探测）');
        return t;
      }
    }
    EchoLog.debug(_logTag, '未安装任何语音模型档位');
    return null;
  }

  @override
  Future<bool> isReady() async => await installedTier() != null;

  @override
  List<LiveAsrOptionInfo> liveAsrCatalog() => [
    for (final o in kLiveAsrOptions) LiveAsrOptionInfo(id: o.id, downloadBytes: o.downloadBytes),
  ];

  @override
  Future<String?> liveAsrSelected() async {
    final config = this.config;
    final recorded = config != null
        ? await config.read(ConfigKeys.liveAsrModel)
        : (_liveAsrMarker.existsSync() ? _liveAsrMarker.readAsStringSync().trim() : null);
    final id = recorded?.trim();
    if (id == null || id.isEmpty) {
      EchoLog.debug(_logTag, '实时字幕型号：未选择');
      return null;
    }
    // 目录里不存在的 id（版本变化 / 配置残留）按未选择处理。
    if (liveAsrOptionById(id) == null) {
      EchoLog.warning(_logTag, '实时字幕型号 $id 不在目录中，按未选择处理');
      return null;
    }
    EchoLog.debug(_logTag, '实时字幕型号：$id');
    return id;
  }

  Future<void> _writeLiveAsrSelection(String optionId) async {
    final config = this.config;
    if (config != null) {
      await config.write(ConfigKeys.liveAsrModel, optionId);
      if (_liveAsrMarker.existsSync()) _liveAsrMarker.deleteSync();
      return;
    }
    _liveAsrMarker.writeAsStringSync(optionId);
  }

  Future<void> _clearLiveAsrSelection(String optionId) async {
    final config = this.config;
    if (config != null) {
      final recorded = await config.read(ConfigKeys.liveAsrModel);
      if (recorded != null && recorded.trim() == optionId) {
        await config.write(ConfigKeys.liveAsrModel, null);
      }
      return;
    }
    if (_liveAsrMarker.existsSync() && _liveAsrMarker.readAsStringSync().trim() == optionId) {
      _liveAsrMarker.deleteSync();
    }
  }

  @override
  Future<bool> liveAsrInstalled(String optionId) async {
    final option = liveAsrOptionById(optionId);
    if (option == null) {
      EchoLog.warning(_logTag, '实时字幕安装检查：未知型号 $optionId');
      return false;
    }
    final done = option.files.every(_isDone);
    EchoLog.debug(_logTag, '实时字幕 $optionId 安装状态：${done ? '已装齐' : '未装齐'}');
    return done;
  }

  @override
  Future<bool> liveAsrReady() async {
    final id = await liveAsrSelected();
    if (id == null) return false;
    return liveAsrInstalled(id);
  }

  @override
  List<FileProgress> manifestForLiveAsr(String optionId) {
    final option = liveAsrOptionById(optionId);
    if (option == null) return const [];
    return List.unmodifiable([
      for (final f in option.files)
        FileProgress(
          kind: f.kind,
          name: f.name,
          totalBytes: f.bytes,
          receivedBytes: _isDone(f) ? f.bytes : _partBytes(f),
          state: _isDone(f) ? FileState.done : FileState.waiting,
        ),
    ]);
  }

  @override
  Stream<ModelDownloadSnapshot> installLiveAsr(String optionId, {DownloadSource? source}) async* {
    final option = liveAsrOptionById(optionId);
    if (option == null) {
      EchoLog.error(_logTag, '安装实时字幕模型失败：未知型号 $optionId');
      throw SpeechModelException('未知的实时字幕型号：$optionId');
    }
    _pauseRequested = false;
    final files = option.files;
    // 伪流式（0 文件）没有什么可下载，不必探测下载源，避免首次补默认时联网。
    final chosen = files.isEmpty
        ? (source ?? DownloadSource.github)
        : (source ?? (await _probeAll()).firstOrNull?.source ?? DownloadSource.github);
    echoLog(_logTag, '开始安装实时字幕模型 $optionId（${files.length} 个文件，来源 ${chosen.name}）');
    final state = manifestForLiveAsr(optionId).toList();
    final speed = _SpeedMeter(_speedWindow);
    final snapshotTier = await installedTier() ?? ModelTier.medium;
    ModelDownloadSnapshot snap(DownloadSource s) => ModelDownloadSnapshot(
      // 快照的 tier 对实时字幕安装无意义，只保证进度展示可复用。
      tier: snapshotTier,
      source: s,
      files: List.unmodifiable(state),
      bytesPerSecond: speed.rate,
    );

    yield snap(chosen);
    yield* _downloadAll(files: files, state: state, snap: snap, chosen: chosen, speed: speed);
    await _writeLiveAsrSelection(optionId);
    echoLog(_logTag, '实时字幕模型 $optionId 安装完成（共 ${files.length} 个文件），已设为选用');
    speed.reset();
    yield snap(chosen);
  }

  @override
  Future<void> removeLiveAsr(String optionId) async {
    final option = liveAsrOptionById(optionId);
    if (option == null) {
      EchoLog.warning(_logTag, '删除实时字幕模型：未知型号 $optionId');
      return;
    }
    var removed = 0;
    for (final f in option.files) {
      for (final path in [_abs(f), '${_abs(f)}.part']) {
        final file = File(path);
        if (file.existsSync()) {
          file.deleteSync();
          removed++;
        }
      }
    }
    await _clearLiveAsrSelection(optionId);
    _pruneEmptyDirs(Directory(modelsRoot));
    echoLog(_logTag, '已删除实时字幕模型 $optionId（$removed 个文件）');
  }

  @override
  Future<void> markLiveAsrChoiceTouched() async {
    final config = this.config;
    if (config != null) {
      await config.write(ConfigKeys.liveAsrChoiceTouched, 'true');
      if (_liveAsrChoiceMarker.existsSync()) _liveAsrChoiceMarker.deleteSync();
      EchoLog.debug(_logTag, '已记录实时字幕型号手动选择标记（SQLite）');
      return;
    }
    _liveAsrChoiceMarker.writeAsStringSync('true');
    EchoLog.debug(_logTag, '已记录实时字幕型号手动选择标记（文件回退）');
  }

  Future<bool> _liveAsrChoiceWasTouched() async {
    final config = this.config;
    if (config != null) {
      return (await config.read(ConfigKeys.liveAsrChoiceTouched))?.trim() == 'true';
    }
    return _liveAsrChoiceMarker.existsSync() &&
        _liveAsrChoiceMarker.readAsStringSync().trim() == 'true';
  }

  @override
  Future<void> ensureLiveAsrDefault() async {
    // 已有选用、用户手动操作过、或还没装任何档位：都不该自动补默认。
    if (await liveAsrSelected() != null) return;
    if (await _liveAsrChoiceWasTouched()) {
      EchoLog.debug(_logTag, '实时字幕默认补装跳过：用户手动选择过');
      return;
    }
    if (await installedTier() == null) return;
    // 伪流式复用已装档位的识别模型，0 文件、不下载，只写选用标记。
    EchoLog.debug(_logTag, '实时字幕默认补装：选用伪流式（复用档位模型）');
    await installLiveAsr(kPseudoLiveAsrOptionId).drain<void>();
  }

  @override
  List<ModelTierInfo> tiers() => [
    for (final t in ModelTier.values)
      ModelTierInfo(
        tier: t,
        downloadBytes: _sum(_files(t)),
        diskBytes: _sum(_files(t)),
        supportsGlossary: t == ModelTier.high || t == ModelTier.max,
      ),
  ];

  /// 从当前状态安装 [tier] 还需下载的字节数（已就绪的文件不计）。
  int remainingBytesFor(ModelTier tier) {
    var total = 0;
    for (final f in _files(tier)) {
      final done = File(_abs(f));
      if (done.existsSync() && done.lengthSync() == f.bytes) continue;
      final part = File('${_abs(f)}.part');
      total += f.bytes - (part.existsSync() ? part.lengthSync().clamp(0, f.bytes) : 0);
    }
    return total;
  }

  static int _sum(List<ModelFile> files) => files.fold(0, (s, f) => s + f.bytes);

  @override
  Future<EnvironmentReport> checkEnvironment() async {
    Directory(modelsRoot).createSync(recursive: true);
    final watch = Stopwatch()..start();
    final results = await Future.wait([
      _device.platformLabel(),
      _device.totalMemoryBytes(),
      _device.freeDiskBytes(modelsRoot),
      _probeAll(),
    ]);
    final memory = results[1] as int?;
    final free = results[2] as int?;
    final probes = results[3]! as List<SourceProbe>;
    final installed = await installedTier();
    final report = EnvironmentReport(
      platformLabel: results[0]! as String,
      totalMemoryBytes: memory,
      freeDiskBytes: free,
      probes: probes,
      recommended: recommendTier(
        memoryBytes: memory,
        freeDiskBytes: free,
        isMobile: _device.isMobile,
      ),
      installed: installed,
    );
    echoLog(
      _logTag,
      '环境检查：${report.platformLabel}，'
      '内存 ${memory == null ? '未知' : _mb(memory)}，'
      '可用空间 ${free == null ? '未知' : _mb(free)}，推荐 ${report.recommended.name} 档'
      '（耗时 ${watch.elapsedMilliseconds}ms）',
    );
    return report;
  }

  /// 推荐档位：默认中档；内存不足 4GB 或空间不够中档时降到低档。
  /// 高档与 max 档体积大、速度慢，只作为用户主动选择的升级，不自动推荐。
  ModelTier recommendTier({
    required int? memoryBytes,
    required int? freeDiskBytes,
    required bool isMobile,
  }) {
    const gib = 1024 * 1024 * 1024;
    final mediumNeed = _sum(_files(ModelTier.medium)) + EnvironmentReport.reserveBytes;
    if (freeDiskBytes != null && freeDiskBytes < mediumNeed) return ModelTier.low;
    if (memoryBytes != null && memoryBytes < (isMobile ? 6 : 4) * gib) return ModelTier.low;
    return ModelTier.medium;
  }

  Future<List<SourceProbe>> _probeAll() async {
    final probes = await Future.wait([for (final source in DownloadSource.values) _probe(source)]);
    probes.sort((a, b) {
      if (a.reachable != b.reachable) return a.reachable ? -1 : 1;
      return (a.latency ?? Duration.zero).compareTo(b.latency ?? Duration.zero);
    });
    EchoLog.debug(
      _logTag,
      '下载源探测结果：${probes.map((p) => '${p.source.name}=${p.reachable ? '${p.latency?.inMilliseconds}ms' : '不可达'}').join('，')}',
    );
    return probes;
  }

  Future<SourceProbe> _probe(DownloadSource source) async {
    // 探测文件要真的存在于该来源：campplus 在 ModelScope 无镜像，
    // ModelScope 的连通性用 max 档 Qwen3-1.7B 的 tokenizer 小文件探测。
    final probeFile = source == DownloadSource.modelScope ? kModelScopeProbeFile : _probeFile;
    try {
      final r = await _downloader.probe(probeFile.urlFor(source));
      return SourceProbe(source: source, latency: r);
    } catch (error) {
      EchoLog.warning(_logTag, '下载源 ${source.name} 探测失败（${error.runtimeType}）');
      return SourceProbe(source: source, error: '连接失败');
    }
  }

  @override
  void pause() {
    EchoLog.debug(_logTag, '模型下载已请求暂停');
    _pauseRequested = true;
    _downloader.cancel();
  }

  /// 下载开始前的文件状态：已完整落盘的标 done、有 `.part` 的带已收字节、
  /// 其余 waiting。`install()` 的首个快照与 `manifestFor()` 共用，保证
  /// 「下载前看到的清单」与「实际下载做的」逐文件一致。
  List<FileProgress> _initialFiles(ModelTier tier) => [
    for (final f in _files(tier))
      FileProgress(
        kind: f.kind,
        name: f.name,
        totalBytes: f.bytes,
        receivedBytes: _isDone(f) ? f.bytes : _partBytes(f),
        state: _isDone(f) ? FileState.done : FileState.waiting,
      ),
  ];

  @override
  List<FileProgress> manifestFor(ModelTier tier) => List.unmodifiable(_initialFiles(tier));

  @override
  Stream<ModelDownloadSnapshot> install(ModelTier tier, {DownloadSource? source}) async* {
    _pauseRequested = false;
    final files = _files(tier);
    final chosen = source ?? (await _probeAll()).firstOrNull?.source ?? DownloadSource.github;
    echoLog(_logTag, '开始安装 ${tier.name} 档模型（${files.length} 个文件，来源 ${chosen.name}）');
    final state = _initialFiles(tier);
    final doneCount = state.where((f) => f.state == FileState.done).length;
    EchoLog.debug(
      _logTag,
      '${tier.name} 档安装清单：${files.length} 个文件，已完整 $doneCount 个，'
      '待下载 ${files.length - doneCount} 个',
    );
    final speed = _SpeedMeter(_speedWindow);
    ModelDownloadSnapshot snap(DownloadSource s) => ModelDownloadSnapshot(
      tier: tier,
      source: s,
      files: List.unmodifiable(state),
      bytesPerSecond: speed.rate,
    );

    yield snap(chosen);
    yield* _downloadAll(files: files, state: state, snap: snap, chosen: chosen, speed: speed);
    await _writeTier(tier);
    await _removeOthers(tier);
    echoLog(_logTag, '模型安装完成（${tier.name} 档，共 ${files.length} 个文件）');
    speed.reset();
    yield snap(chosen);
  }

  /// 逐文件下载循环：档位安装与实时字幕安装共用。已完成（大小相符）的文件
  /// 跳过；当前来源失败换另一来源重试一次；全部来源失败抛出最后一个错误。
  Stream<ModelDownloadSnapshot> _downloadAll({
    required List<ModelFile> files,
    required List<FileProgress> state,
    required ModelDownloadSnapshot Function(DownloadSource) snap,
    required DownloadSource chosen,
    required _SpeedMeter speed,
  }) async* {
    for (var i = 0; i < files.length; i++) {
      final f = files[i];
      if (state[i].state == FileState.done) continue;
      // 换源时按「所选来源优先、其余来源跟随」排列；产出同一 URL 的来源跳过
      // ——urlFor 回落后（如只在 ModelScope 有单文件的文件、GitHub 缺单文件
      // 回落镜像）重复尝试同一地址只会白打一遍日志。
      final primaryUrl = f.urlFor(chosen);
      final order = [
        chosen,
        for (final s in DownloadSource.values)
          if (s != chosen && f.urlFor(s) != primaryUrl) s,
      ];
      Object? lastError;
      for (final s in order) {
        if (lastError != null) {
          EchoLog.warning(_logTag, '${f.name} 换源重试：改用 ${s.name}');
        }
        try {
          echoLog(_logTag, '开始下载 ${f.name}（第 ${i + 1}/${files.length} 个，来源 ${s.name}）');
          await for (final received in _downloadOne(f, s)) {
            speed.add(received - state[i].receivedBytes);
            state[i] = _with(state[i], received, FileState.downloading);
            yield snap(s);
          }
          state[i] = _with(state[i], f.bytes, FileState.verifying);
          yield snap(s);
          await _verifyAndPublish(f);
          state[i] = _with(state[i], f.bytes, FileState.done);
          yield snap(s);
          echoLog(_logTag, '${f.name} 完成（${_mb(f.bytes)}）');
          lastError = null;
          break;
        } on DownloadCancelled {
          if (_pauseRequested) throw const ModelDownloadPaused();
          lastError = SpeechModelException('下载被中断');
        } on SpeechModelException catch (e) {
          echoLog(_logTag, '下载 ${f.name} 失败（来源 ${s.name}）：${_describe(e)}');
          lastError = e;
          state[i] = _with(state[i], 0, FileState.waiting);
        } catch (e) {
          if (_pauseRequested) throw const ModelDownloadPaused();
          echoLog(_logTag, '下载 ${f.name} 失败（来源 ${s.name}）：${_describe(e)}');
          lastError = SpeechModelException('下载 ${f.name} 失败：${_describe(e)}');
        }
      }
      if (lastError != null) {
        echoLog(_logTag, '${f.name} 各来源均失败：$lastError');
        throw lastError;
      }
    }
  }

  bool _isDone(ModelFile f) {
    final file = File(_abs(f));
    return file.existsSync() && file.lengthSync() == f.bytes;
  }

  int _partBytes(ModelFile f) {
    final part = File('${_abs(f)}.part');
    return part.existsSync() ? part.lengthSync().clamp(0, f.bytes) : 0;
  }

  Stream<int> _downloadOne(ModelFile f, DownloadSource source) {
    final part = File('${_abs(f)}.part');
    part.parent.createSync(recursive: true);
    if (part.existsSync() && part.lengthSync() > f.bytes) part.deleteSync();
    return _downloader.download(url: f.urlFor(source), savePath: part.path);
  }

  Future<void> _verifyAndPublish(ModelFile f) async {
    final part = File('${_abs(f)}.part');
    final size = part.lengthSync();
    if (size != f.bytes) {
      EchoLog.warning(_logTag, '${f.name} 大小不符（${_mb(size)}，应为 ${_mb(f.bytes)}），删除后重新下载');
      part.deleteSync();
      throw SpeechModelException('${f.name} 大小不符（${_mb(size)}，应为 ${_mb(f.bytes)}），已删除，将重新下载');
    }
    if (verifyHashes) {
      final path = part.path;
      final watch = Stopwatch()..start();
      final digest = await runLoggedIsolate(() => _sha256File(path));
      if (digest != f.sha256) {
        EchoLog.error(_logTag, '${f.name} sha256 校验失败，删除损坏文件');
        part.deleteSync();
        throw SpeechModelException('${f.name} 校验失败，文件可能损坏，已删除，将重新下载');
      }
      EchoLog.debug(
        _logTag,
        '${f.name} sha256 校验通过（${_mb(f.bytes)}，${watch.elapsedMilliseconds}ms）',
      );
    }
    part.renameSync(_abs(f));
  }

  /// 删除不属于 [keep] 档位的文件（共用文件保留）。
  Future<void> _removeOthers(ModelTier keep) async {
    final keepPaths = {for (final f in _files(keep)) f.path};
    var removed = 0;
    for (final t in ModelTier.values) {
      if (t == keep) continue;
      for (final f in _files(t)) {
        if (keepPaths.contains(f.path)) continue;
        for (final path in [_abs(f), '${_abs(f)}.part']) {
          final file = File(path);
          if (file.existsSync()) {
            file.deleteSync();
            removed++;
          }
        }
      }
    }
    _pruneEmptyDirs(Directory(modelsRoot));
    if (removed > 0) {
      EchoLog.debug(_logTag, '清理其他档位文件：删除 $removed 个（保留 ${keep.name} 档）');
    }
  }

  /// 写入档位标记：注入 [ConfigStore] 时进 SQLite，否则回退 `tier.txt`。
  Future<void> _writeTier(ModelTier tier) async {
    final config = this.config;
    if (config != null) {
      await config.write(ConfigKeys.modelTier, tier.name);
      // 迁移期可能还留着旧标记文件，写库后顺手清掉，避免下次读到过期的档位。
      if (_tierMarker.existsSync()) _tierMarker.deleteSync();
      EchoLog.debug(_logTag, '档位标记已写入 SQLite：${tier.name}');
      return;
    }
    _tierMarker.writeAsStringSync(tier.name);
    EchoLog.debug(_logTag, '档位标记已写入 tier.txt：${tier.name}');
  }

  /// 清除 [tier] 对应的档位标记（只在标记确实指向该档时清）。
  Future<void> _clearTier(ModelTier tier) async {
    final config = this.config;
    if (config != null) {
      final recorded = await config.read(ConfigKeys.modelTier);
      if (recorded != null && recorded.trim() == tier.name) {
        await config.write(ConfigKeys.modelTier, null);
        EchoLog.debug(_logTag, '已清除 SQLite 档位标记：${tier.name}');
      }
      return;
    }
    if (_tierMarker.existsSync() && _tierMarker.readAsStringSync().trim() == tier.name) {
      _tierMarker.deleteSync();
      EchoLog.debug(_logTag, '已清除 tier.txt 档位标记：${tier.name}');
    }
  }

  @override
  Future<void> remove(ModelTier tier) async {
    final installed = await installedTier();
    final keep = {
      if (installed != null && installed != tier) ..._files(installed).map((f) => f.path),
    };
    var removed = 0;
    for (final f in _files(tier)) {
      if (keep.contains(f.path)) continue;
      for (final path in [_abs(f), '${_abs(f)}.part']) {
        final file = File(path);
        if (file.existsSync()) {
          file.deleteSync();
          removed++;
        }
      }
    }
    await _clearTier(tier);
    _pruneEmptyDirs(Directory(modelsRoot));
    echoLog(_logTag, '已删除 ${tier.name} 档模型（$removed 个文件）');
  }

  void _pruneEmptyDirs(Directory dir) {
    if (!dir.existsSync()) return;
    for (final child in dir.listSync().whereType<Directory>()) {
      _pruneEmptyDirs(child);
      if (child.listSync().isEmpty) child.deleteSync();
    }
  }

  static FileProgress _with(FileProgress f, int received, FileState state) => FileProgress(
    kind: f.kind,
    name: f.name,
    totalBytes: f.totalBytes,
    receivedBytes: received.clamp(0, f.totalBytes),
    state: state,
  );

  static String _mb(int bytes) => '${(bytes / 1e6).toStringAsFixed(1)} MB';

  static String _describe(Object e) {
    final s = e.toString();
    if (s.contains('SocketException') || s.contains('connection')) return '网络连接失败';
    if (s.contains('timeout') || s.contains('Timeout')) return '网络超时';
    return s.length > 80 ? '${s.substring(0, 80)}…' : s;
  }
}

String _sha256File(String path) {
  final sink = _DigestSink();
  final input = sha256.startChunkedConversion(sink);
  final raf = File(path).openSync();
  try {
    final buffer = List<int>.filled(1 << 20, 0);
    while (true) {
      final n = raf.readIntoSync(buffer);
      if (n <= 0) break;
      input.add(n == buffer.length ? buffer : buffer.sublist(0, n));
    }
  } finally {
    raf.closeSync();
  }
  input.close();
  return sink.value.toString();
}

final class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}

/// 滑动窗口下载速度计。
final class _SpeedMeter {
  _SpeedMeter(this.window);

  final Duration window;
  final _samples = <(DateTime, int)>[];

  void add(int bytes) {
    if (bytes <= 0) return;
    final now = DateTime.now();
    _samples.add((now, bytes));
    _samples.removeWhere((s) => now.difference(s.$1) > window);
  }

  double get rate {
    if (_samples.isEmpty) return 0;
    final now = DateTime.now();
    _samples.removeWhere((s) => now.difference(s.$1) > window);
    if (_samples.isEmpty) return 0;
    final span = now.difference(_samples.first.$1).inMicroseconds / 1e6;
    final total = _samples.fold(0, (s, e) => s + e.$2);
    return total / (span < 0.5 ? 0.5 : span);
  }

  void reset() => _samples.clear();
}
