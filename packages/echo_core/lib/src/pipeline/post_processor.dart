/// 后处理流水线：降噪 → 转写 → 说话人分离 → 句子归属 → 保存文字稿。
///
/// 处理 `RecordingRepository.pending()` 中的片段（recorded / denoised / failed，失败片段会被重试）。
/// 每个片段串行处理：
/// - 先降噪，转写与说话人分离都优先使用降噪版（回放同理）；降噪失败不阻断，
///   此时回退原始版（error 记录在 Recording 上）；
/// - 转写或分离失败把片段标记为 failed 并继续下一个；
/// - 说话人归属用纯函数 [assignSpeakers]；
/// - 单个片段的失败不影响其余片段。
///
/// 串行执行且防重入：处理进行中时再次调用 [runNow] / [processPending] 是空操作。
/// 自动触发入口是 [processPending]（受「仅充电时处理」设置限制）；[runNow] 忽略该限制。
/// 原始音频已被保留策略清理（rawPath 为空）的片段会被跳过，无法再处理。
/// [retranscribe] 面向用户手动触发：对单个已完成片段用当前设置重跑转写并覆盖文字稿，
/// 与流水线共用防重入与进度流，失败不改变片段状态。
library;

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:echo_logging/echo_logging.dart';

import '../contracts/control.dart';
import '../contracts/platform.dart';
import '../contracts/speech.dart';
import '../contracts/storage.dart';
import '../models/app_settings.dart';
import '../models/recording.dart';
import '../models/transcript.dart';
import 'assign_speakers.dart';
import 'wav_health.dart';

/// 降噪文件时长与片段时长允许的最大偏差（秒）：超出视为文件损坏
/// （写盘中断、被截断），需要重新降噪或回退原始音频。
const double _maxDurationDriftSeconds = 2.0;

/// [PostProcessor] 的可配置依赖集合之外的策略注入：
/// 返回当前的设置（用于读取 processOnlyWhenCharging）。
typedef SettingsLoader = Future<AppSettings> Function();

/// 离线后处理控制器。
final class PostProcessor implements PipelineController {
  /// 创建后处理流水线。
  ///
  /// [loadSettings] 与 [powerState] 都提供时，「仅充电时处理」的设置才生效；
  /// [dataDir] 用于确定降噪文件的输出目录 `<dataDir>/denoised`；
  /// [onError] 用于观测内部捕获的异常。
  PostProcessor({
    required this._recordings,
    required this._transcripts,
    required this._denoiser,
    required this._transcriber,
    required this._diarizer,
    required this._dataDir,
    this._loadSettings,
    this._powerState,
    this._onError,
  });

  final RecordingRepository _recordings;
  final TranscriptRepository _transcripts;
  final Denoiser _denoiser;
  final Transcriber _transcriber;
  final Diarizer _diarizer;
  final String _dataDir;
  final SettingsLoader? _loadSettings;
  final PowerState? _powerState;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  final _progressController = StreamController<PipelineProgress>.broadcast(sync: true);
  var _busy = false;

  @override
  Stream<PipelineProgress> get progress => _progressController.stream;

  /// 立即处理所有待处理片段，忽略「仅充电时处理」的限制。
  @override
  Future<void> runNow() => _run(manual: true);

  /// 自动触发入口：遵守「仅充电时处理」设置（开启且未充电时跳过本次）。
  Future<void> processPending() => _run(manual: false);

  Future<void> _run({required bool manual}) async {
    if (_busy) {
      EchoLog.debug(EchoTag.speech, '后处理请求忽略：上一轮仍在进行（${manual ? '手动' : '自动'}触发）');
      return;
    }
    _busy = true;
    final watch = Stopwatch()..start();
    EchoLog.verbose(EchoTag.speech, '后处理进入（${manual ? '手动' : '自动'}触发）');
    var total = 0;
    try {
      if (!manual && !await _allowedToRun()) {
        EchoLog.info(EchoTag.speech, '仅充电时处理：当前未充电，跳过本轮');
        return;
      }
      final items = await _recordings.pending();
      total = items.length;
      if (total > 0) {
        EchoLog.info(EchoTag.speech, '后处理开始（${manual ? '手动触发' : '自动触发'}，待处理 $total 段）');
      } else {
        EchoLog.verbose(EchoTag.speech, '后处理：没有待处理片段');
      }
      for (var i = 0; i < items.length; i++) {
        final recording = items[i];
        _emit(pending: items.length - i, currentId: recording.id);
        if (recording.rawPath.isEmpty) {
          EchoLog.warning(
            EchoTag.speech,
            '跳过第 ${i + 1}/$total 段 ${echoShortId(recording.id)}：原始音频已被保留策略清理',
          );
          continue; // 原始音频已被保留策略清理，无法再处理。
        }
        EchoLog.verbose(EchoTag.speech, '开始处理第 ${i + 1}/$total 段 ${echoShortId(recording.id)}');
        await _processOne(recording);
      }
    } finally {
      _busy = false;
      _emit(pending: 0, currentId: null);
      if (total > 0) {
        EchoLog.info(
          EchoTag.speech,
          '后处理完成（$total 段，总耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
        );
      } else {
        EchoLog.verbose(EchoTag.speech, '后处理退出（无片段，耗时 ${watch.elapsedMilliseconds}ms）');
      }
      EchoLog.verbose(
        EchoTag.speech,
        '_run 返回（${manual ? '手动' : '自动'}触发，处理 $total 段，'
        '耗时 ${watch.elapsedMilliseconds}ms）',
      );
    }
  }

  Future<void> _processOne(Recording recording) async {
    EchoLog.verbose(
      EchoTag.speech,
      '处理片段 ${echoShortId(recording.id)}（时长 ${recording.duration.inSeconds}s，'
      '状态 ${recording.status.name}，原始音频=${recording.rawPath.isEmpty ? '已清理' : '在'}，'
      '降噪版=${recording.denoisedPath == null || recording.denoisedPath!.isEmpty ? '无' : '有'}）',
    );
    var error = recording.error;
    var denoisedPath = recording.denoisedPath;

    // 1. 降噪：转写与回放都优先用降噪版，减轻环境噪声对识别的影响。
    //    已有降噪文件但已损坏（缺失/截断/近静音）时同样重做——坏文件会反复
    //    产出同一坏结果，而原始音频可能是好的（工单 #1）。
    if (recording.denoisedPath == null ||
        recording.denoisedPath!.isEmpty ||
        !_denoisedHealthy(recording)) {
      final output = '$_dataDir/denoised/${recording.id}.wav';
      final denoiseWatch = Stopwatch()..start();
      EchoLog.verbose(EchoTag.speech, '片段 ${echoShortId(recording.id)}：降噪开始');
      try {
        await _denoiser.denoise(inputPath: recording.rawPath, outputPath: output);
        EchoLog.debug(
          EchoTag.speech,
          '片段 ${echoShortId(recording.id)}：降噪完成'
          '（耗时 ${(denoiseWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
        );
        denoisedPath = output;
        await _recordings.upsert(
          recording.copyWith(
            status: ProcessingStatus.denoised,
            clearError: true,
            denoisedPath: output,
          ),
        );
        error = null;
      } catch (denoiseError, stackTrace) {
        _reportError(denoiseError, stackTrace);
        error = '降噪失败：$denoiseError';
        EchoLog.error(
          EchoTag.speech,
          '片段 ${echoShortId(recording.id)}：降噪失败'
          '（${denoiseWatch.elapsedMilliseconds}ms），回退原始音频继续',
          denoiseError,
          stackTrace,
        );
      }
    }

    // 2. 转写用原始音频（实测降噪版更差，工单 #1 第二轮拍板），说话人分离
    //    用降噪版（降噪对 SNR 有利）；降噪失败时两者都回退原始版。
    final diarizePath = (denoisedPath == null || denoisedPath.isEmpty)
        ? recording.rawPath
        : denoisedPath;
    try {
      final pipelineWatch = Stopwatch()..start();
      final utterances = await _transcribeAndAssign(recording.rawPath, diarizePath);
      await _saveTranscript(recording.id, utterances);
      await _recordings.upsert(
        recording.copyWith(
          status: ProcessingStatus.completed,
          error: error,
          denoisedPath: denoisedPath,
        ),
      );
      final speakers = utterances.map((u) => u.speaker).whereType<int>().toSet().length;
      EchoLog.info(
        EchoTag.speech,
        '片段 ${echoShortId(recording.id)} 处理完成'
        '（${utterances.length} 句、$speakers 个说话人，'
        '转写分离耗时 ${(pipelineWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
      );
      if (error != null) {
        EchoLog.warning(EchoTag.speech, '片段 ${echoShortId(recording.id)} 完成但带错误：$error');
      }
    } catch (pipelineError, stackTrace) {
      _reportError(pipelineError, stackTrace);
      error = error == null ? '转写失败：$pipelineError' : '$error；转写失败：$pipelineError';
      await _recordings.upsert(
        recording.copyWith(
          status: ProcessingStatus.failed,
          error: error,
          denoisedPath: denoisedPath,
        ),
      );
      EchoLog.error(
        EchoTag.speech,
        '片段 ${echoShortId(recording.id)} 处理失败（状态 recorded/denoised→failed）',
        pipelineError,
        stackTrace,
      );
    }
  }

  /// 降噪文件健康检查：缺失/空文件、时长与片段时长差超过阈值、RMS 近静音
  /// 都判坏（工单 #1）。判坏时打日志说明原因，调用方重做降噪或回退原始音频。
  bool _denoisedHealthy(Recording recording) {
    final path = recording.denoisedPath;
    if (path == null || path.isEmpty) {
      return false;
    }
    final health = checkWavHealth(path);
    if (!health.exists) {
      EchoLog.warning(EchoTag.speech, '降噪文件缺失或损坏，将重新降噪（片段 ${echoShortId(recording.id)}）');
      return false;
    }
    final drift = (health.durationSeconds - recording.duration.inMilliseconds / 1000).abs();
    if (drift > _maxDurationDriftSeconds) {
      EchoLog.warning(
        EchoTag.speech,
        '降噪文件时长异常（片段 ${echoShortId(recording.id)}：文件 '
        '${health.durationSeconds.toStringAsFixed(1)}s，片段 ${recording.duration.inSeconds}s），将重新降噪',
      );
      return false;
    }
    if (health.nearSilent) {
      EchoLog.warning(
        EchoTag.speech,
        '降噪文件近静音（片段 ${echoShortId(recording.id)}，'
        'RMS ${(health.rms ?? 0).toStringAsFixed(6)}），将重新降噪',
      );
      return false;
    }
    EchoLog.verbose(
      EchoTag.speech,
      '降噪文件健康（片段 ${echoShortId(recording.id)}：'
      '${health.durationSeconds.toStringAsFixed(1)}s，RMS ${(health.rms ?? 0).toStringAsFixed(4)}）',
    );
    return true;
  }

  /// 重新转写：用当前模型档位/远程设置重跑转写+分离并覆盖文字稿；失败不改状态保留旧稿。
  ///
  /// 与流水线共用 `_busy` 防重入（忙碌时抛 [StateError]）；进度照常经
  /// [progress] 流汇报，顶部状态卡能看到忙碌。失败语义与流水线不同：
  /// 转写/分离/保存抛错时**不**把片段标 failed（否则卡片会隐藏旧文字稿显示
  /// 错误页），保持 completed 与旧文字稿原样，把异常原样抛给调用方。
  ///
  /// 落稿前重读合并：转写耗时数秒，期间用户的归置动作（反悔/判删除/彻底删除）
  /// 不经 `_busy` 直写仓库——收尾 upsert 若用开始时的旧快照会把 triage 写回
  /// 原值、甚至复活已删除的片段。因此转写完成后先重读 [RecordingRepository.byId]：
  /// 片段已删除 → 记日志丢弃结果（不 save 文字稿、不 upsert、不抛错）；
  /// 还在 → 用新读的快照做收尾 upsert，用户中途改的 triage/title/triageNote
  /// 全部保留（重读与落库之间的毫秒级残余窗口，对单用户桌面端可接受）。
  Future<void> retranscribe(String recordingId) async {
    final watch = Stopwatch()..start();
    EchoLog.verbose(EchoTag.speech, 'retranscribe 调用（片段 ${echoShortId(recordingId)}）');
    if (_busy) {
      EchoLog.warning(EchoTag.speech, 'retranscribe 拒绝：后处理进行中');
      throw StateError('后处理进行中，请稍后再试');
    }
    _busy = true;
    try {
      final recording = await _recordings.byId(recordingId);
      if (recording == null) {
        EchoLog.warning(EchoTag.speech, 'retranscribe 失败：片段 ${echoShortId(recordingId)} 不存在');
        throw StateError('片段不存在');
      }
      final hasDenoised = recording.denoisedPath != null && recording.denoisedPath!.isNotEmpty;
      if (recording.rawPath.isEmpty && !hasDenoised) {
        EchoLog.warning(EchoTag.speech, 'retranscribe 失败：片段 ${echoShortId(recordingId)} 音频文件已被清理');
        throw StateError('音频文件已被清理，无法重新转写');
      }
      if (recording.rawPath.isEmpty) {
        // 只剩降噪版可用：无法重做降噪，坏了就直接报给用户（不静默回退）。
        final health = checkWavHealth(recording.denoisedPath!);
        if (!health.exists || health.nearSilent) {
          EchoLog.warning(
            EchoTag.speech,
            'retranscribe 失败：片段 ${echoShortId(recordingId)} 降噪文件损坏且原始音频已清理',
          );
          throw StateError('降噪文件已损坏且原始音频已被清理，无法重新转写');
        }
      }
      _emit(pending: 1, currentId: recording.id);
      EchoLog.info(EchoTag.speech, '重新转写片段 ${echoShortId(recording.id)}');
      try {
        // 降噪版缺失或已损坏时先补一次降噪，失败回退原始版（只记日志，不把片段标失败）。
        var denoisedPath = recording.denoisedPath;
        if (!_denoisedHealthy(recording)) {
          final output = '$_dataDir/denoised/${recording.id}.wav';
          try {
            EchoLog.verbose(EchoTag.speech, '重新转写：补降噪开始（片段 ${echoShortId(recording.id)}）');
            await _denoiser.denoise(inputPath: recording.rawPath, outputPath: output);
            denoisedPath = output;
            EchoLog.debug(EchoTag.speech, '重新转写：补降噪完成（片段 ${echoShortId(recording.id)}）');
          } catch (denoiseError, stackTrace) {
            _reportError(denoiseError, stackTrace);
            EchoLog.error(
              EchoTag.speech,
              '重新转写降噪失败（片段 ${echoShortId(recording.id)}），回退原始音频',
              denoiseError,
              stackTrace,
            );
          }
        }
        final diarizePath = (denoisedPath == null || denoisedPath.isEmpty)
            ? recording.rawPath
            : denoisedPath;
        final utterances = await _transcribeAndAssign(recording.rawPath, diarizePath);
        // 落稿前重读：转写期间片段可能已被彻底删除（行与音频都没了）。
        final fresh = await _recordings.byId(recordingId);
        if (fresh == null) {
          EchoLog.warning(EchoTag.speech, '片段 ${echoShortId(recording.id)} 已删除，丢弃重转写结果');
          return;
        }
        await _saveTranscript(recordingId, utterances);
        await _recordings.upsert(
          fresh.copyWith(
            status: ProcessingStatus.completed,
            clearError: true,
            denoisedPath: denoisedPath,
          ),
        );
        EchoLog.info(
          EchoTag.speech,
          '片段 ${echoShortId(recording.id)} 重新转写完成（${utterances.length} 句，'
          '耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
        );
      } catch (error, stackTrace) {
        _reportError(error, stackTrace);
        EchoLog.error(EchoTag.speech, '片段 ${echoShortId(recording.id)} 重新转写失败', error, stackTrace);
        rethrow;
      }
    } finally {
      _busy = false;
      _emit(pending: 0, currentId: null);
      EchoLog.verbose(EchoTag.speech, 'retranscribe 退出（耗时 ${watch.elapsedMilliseconds}ms）');
    }
  }

  /// 转写 → 说话人分离 → 句子归属（不含落库）。
  ///
  /// [_processOne] 第 2 步与 [retranscribe] 的公共主体。输入路径拆成两条
  /// （工单 #1 第二轮）：[transcribePath] 一律用原始音频（降噪版识别更差），
  /// [diarizePath] 优先降噪版（降噪对 SNR 有利，分离更准）；降噪版缺失或
  /// 损坏时调用方传原始路径，两者合一。
  ///
  /// 转写优先走 [MultiPassTranscriber]（2–3 路识别 + 合并，不比最优单路差）；
  /// 只有单路 [Transcriber]（如远程 ASR、测试假件）时回落单路。
  /// 落库（文字稿与 Recording 状态）与完成日志由调用方各自处理——流水线失败
  /// 要标 failed，重转写要保留旧稿，语义不同。
  Future<List<Utterance>> _transcribeAndAssign(String transcribePath, String diarizePath) async {
    final multiPass = _transcriber is MultiPassTranscriber
        ? _transcriber as MultiPassTranscriber
        : null;
    final useMultiPass = multiPass != null && transcribePath.isNotEmpty;
    EchoLog.verbose(
      EchoTag.speech,
      '转写开始（${useMultiPass ? '多路合并' : '单路'}，'
      '原始音频=${transcribePath.isEmpty ? '无' : '在'}，分离音频=${diarizePath.isEmpty ? '无' : '在'}）',
    );
    final List<Utterance> utterances;
    final transcribeWatch = Stopwatch()..start();
    if (useMultiPass) {
      utterances = await multiPass.transcribeMultiPass(
        rawPath: transcribePath,
        denoisedPath: diarizePath,
      );
    } else {
      // 兜底：原始音频已被保留策略清理（只剩降噪版），或转写器只有单路实现
      // （远程 ASR / 测试假件）时走单路；此时降噪版就是唯一可用的音频。
      final singlePath = transcribePath.isNotEmpty ? transcribePath : diarizePath;
      if (transcribePath.isEmpty) {
        EchoLog.warning(EchoTag.speech, '原始音频已被清理，只能用降噪版单路转写');
      }
      utterances = await _transcriber.transcribe(singlePath);
    }
    EchoLog.debug(
      EchoTag.speech,
      '转写完成（${utterances.length} 句，耗时 ${transcribeWatch.elapsedMilliseconds}ms）',
    );
    // 簇 id 重排为连续 1..K：sherpa 快速聚类的 id 非连续（真机实测两人对话
    // 出现 {1,10,11}，历史库最大到 192），直接落库会以「说话人 38」出现在
    // 界面与总结请求里（2026-10-19 第 3 轮走查发现）。
    final diarizeWatch = Stopwatch()..start();
    final turns = renumberSpeakerTurns(await _diarizer.diarize(diarizePath));
    EchoLog.debug(
      EchoTag.speech,
      '说话人分离完成（${turns.length} 个轮次，耗时 ${diarizeWatch.elapsedMilliseconds}ms）',
    );
    final assigned = assignSpeakers(utterances, turns);
    final speakers = assigned.map((u) => u.speaker).whereType<int>().toSet().length;
    EchoLog.verbose(EchoTag.speech, '句子归属完成（${assigned.length} 句、$speakers 个说话人）');
    return assigned;
  }

  /// 归属后的句子整篇覆盖该片段的旧文字稿。
  ///
  /// 保护（工单 #1）：新结果为 0 句且旧稿有内容时不覆盖——重转写空结果会把
  /// 好稿变没稿。此时抛 [StateError]，调用方各自处理：重转写 rethrow 给用户
  /// 可读错误并保留旧稿；流水线标 failed 等待重试。
  Future<void> _saveTranscript(String recordingId, List<Utterance> assigned) async {
    if (assigned.isEmpty) {
      final existing = await _transcripts.byRecording(recordingId);
      final hasOldText = existing != null && existing.utterances.isNotEmpty;
      if (hasOldText) {
        EchoLog.warning(
          EchoTag.speech,
          '片段 ${echoShortId(recordingId)}：重新识别得到 0 句，保留原稿（${existing.utterances.length} 句）',
        );
        throw StateError('重新识别得到 0 句，为避免把已有文字稿清空，已保留原稿');
      }
      EchoLog.debug(EchoTag.speech, '片段 ${echoShortId(recordingId)}：0 句文字稿且无旧稿，按空稿保存');
    }
    final watch = Stopwatch()..start();
    await _transcripts.save(
      Transcript(recordingId: recordingId, utterances: assigned, savedAt: clock.now()),
    );
    EchoLog.verbose(
      EchoTag.speech,
      '片段 ${echoShortId(recordingId)} 文字稿已保存（${assigned.length} 句，'
      '耗时 ${watch.elapsedMilliseconds}ms）',
    );
  }

  /// 「仅充电时处理」：设置未开启、未注入设置/电源状态，或正在充电时允许运行。
  Future<bool> _allowedToRun() async {
    final loadSettings = _loadSettings;
    final powerState = _powerState;
    if (loadSettings == null || powerState == null) {
      return true;
    }
    final AppSettings settings;
    try {
      settings = await loadSettings();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      EchoLog.error(EchoTag.speech, '读取「仅充电时处理」设置失败，按允许处理继续', error, stackTrace);
      return true;
    }
    if (!settings.processOnlyWhenCharging) {
      return true;
    }
    try {
      final charging = await powerState.isCharging();
      EchoLog.verbose(EchoTag.speech, '电源状态查询：${charging ? '充电中' : '未充电'}');
      return charging;
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      EchoLog.error(EchoTag.speech, '查询充电状态失败，按允许处理继续', error, stackTrace);
      return true;
    }
  }

  void _emit({required int pending, required String? currentId}) {
    _progressController.add(PipelineProgress(pending: pending, currentRecordingId: currentId));
  }

  void _reportError(Object error, StackTrace stackTrace) {
    final handler = _onError;
    if (handler != null) {
      handler(error, stackTrace);
    }
  }
}
