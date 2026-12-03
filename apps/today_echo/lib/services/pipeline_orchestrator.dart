/// 后处理的自动触发编排与磁盘兜底检查。
///
/// 触发时机（三个入口都调 PostProcessor.processPending()，其内部有防重入）：
/// - 启动时跑一次（补上上次退出后遗留的待处理片段）；
/// - 录音状态从 recording 回到 listening（一个片段刚写完）；
/// - 充电状态从非充电变为充电（插上电源即处理积压）。
///
/// 另含 [DiskWatchdog]：Android 前台服务 isolate 内查不了磁盘空间（独立
/// FlutterEngine，主 Activity 的 MethodChannel 不可达），由主 isolate 在
/// 监听期间周期性检查，低于阈值时停止监听并通知用户。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';

/// 自动触发的后处理入口（PostProcessor.processPending 的函数形态，便于测试替换）。
typedef AutoPostProcessor = Future<void> Function();

/// 编排器。
final class PipelineOrchestrator {
  PipelineOrchestrator({
    required this._recorder,
    required this._pipeline,
    this.followUps = const [],
    this._powerState,
    this.diskWatchdog,
    this._onError,
  });

  final RecorderController _recorder;
  final AutoPostProcessor _pipeline;

  /// 后处理完成后的后续步骤（串行依次执行，单个失败经 onError 观测不阻断）。
  ///
  /// 链路位置：PostProcessor（降噪 → 转写 → 说话人分离 → completed 落库）之后
  /// 追加任务意义判定（SegmentTriageRunner.processCompleted，见 triage_service.dart），
  /// 与后处理共用同一套触发时机与「仅充电时处理」门控（判定跟随 pipeline 运行）。
  final List<AutoPostProcessor> followUps;
  final PowerState? _powerState;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  /// 可选的磁盘兜底检查（Android 上注入，macOS 由引擎自身检查）。
  final DiskWatchdog? diskWatchdog;

  final List<StreamSubscription<void>> _subscriptions = [];
  bool _wasRecording = false;
  bool _wasCharging = false;

  /// 是否已启动。
  bool get isRunning => _subscriptions.isNotEmpty;

  /// 启动全部触发源，并立即**异步**跑一次后处理（启动补跑）+ 后续步骤。
  ///
  /// 补跑不 await（2026-10-16 真机事故修复）：高档转写一段 5 分钟音频要
  /// 数分钟，assemble() 若等它完成，主窗迟迟不出现，用户以为死机强退，
  /// 片段永远停在半程、下次启动再阻塞——死循环。异常经 _onError 观测
  /// （补跑抛错同样不能炸掉启动：那会让 assemble 抛出、界面永不出现）。
  Future<void> start() async {
    if (isRunning) {
      EchoLog.verbose(EchoTag.recorder, '后处理编排已在运行，忽略重复启动');
      return;
    }
    EchoLog.info(
      EchoTag.recorder,
      '启动后处理编排（后续步骤 ${followUps.length} 个、电源监听=${_powerState != null}、'
      '磁盘兜底=${diskWatchdog != null}）',
    );
    _subscriptions.add(_recorder.status.listen(_onRecorderStatus));
    final powerState = _powerState;
    if (powerState != null) {
      _subscriptions.add(
        powerState.watchCharging().listen(
          _onChargingChanged,
          onError: (Object error, StackTrace stackTrace) {
            EchoLog.error(EchoTag.recorder, '充电状态流异常', error, stackTrace);
            _onError?.call(error, stackTrace);
          },
        ),
      );
    }
    diskWatchdog?.start();
    _runPostProcessing();
  }

  /// 停止全部触发源。
  Future<void> stop() async {
    EchoLog.info(EchoTag.recorder, '停止后处理编排');
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    diskWatchdog?.stop();
  }

  /// 状态切换处理（公开便于直接测试相位映射）。
  void _onRecorderStatus(RecorderStatus status) {
    final isRecording = status.phase == RecorderPhase.recording;
    final justFinished = _wasRecording && status.phase == RecorderPhase.listening;
    _wasRecording = isRecording;
    if (justFinished) {
      EchoLog.debug(
        EchoTag.recorder,
        '片段收尾（录音→监听），触发后处理'
        '${status.currentRecordingId == null ? '' : '（刚结束 ${echoShortId(status.currentRecordingId!)}）'}',
      );
      _runPostProcessing();
    }
  }

  /// 充电状态变化处理（公开便于直接测试）。
  void _onChargingChanged(bool charging) {
    final justPluggedIn = charging && !_wasCharging;
    _wasCharging = charging;
    if (justPluggedIn) {
      EchoLog.debug(EchoTag.recorder, '插上电源，触发后处理积压');
      _runPostProcessing();
    }
  }

  void _runPostProcessing() {
    EchoLog.verbose(EchoTag.recorder, '请求运行后处理');
    _runAll().catchError((Object error, StackTrace stackTrace) {
      EchoLog.error(EchoTag.recorder, '后处理编排整体失败', error, stackTrace);
      _onError?.call(error, stackTrace);
    });
  }

  /// 跑一次后处理，完成后再串行跑后续步骤（判定等）。
  Future<void> _runAll() async {
    final watch = Stopwatch()..start();
    EchoLog.debug(EchoTag.recorder, '后处理开始');
    await _pipeline();
    EchoLog.debug(EchoTag.recorder, '后处理完成（${watch.elapsedMilliseconds}ms）');
    for (var i = 0; i < followUps.length; i++) {
      final followWatch = Stopwatch()..start();
      try {
        await followUps[i]();
        EchoLog.debug(EchoTag.recorder, '后续步骤 #$i 完成（${followWatch.elapsedMilliseconds}ms）');
      } catch (error, stackTrace) {
        EchoLog.error(EchoTag.recorder, '后续步骤 #$i 失败', error, stackTrace);
        _onError?.call(error, stackTrace);
      }
    }
    EchoLog.verbose(EchoTag.recorder, '后处理编排一轮结束（总 ${watch.elapsedMilliseconds}ms）');
  }
}

/// 返回当前磁盘阈值字节数（读设置，可随设置变化）。
typedef MinFreeBytesLoader = Future<int> Function();

/// 监听期间的磁盘空间兜底检查。
final class DiskWatchdog {
  DiskWatchdog({
    required this.diskSpace,
    required this.dataDir,
    required this.minFreeBytes,
    required this.onBelowThreshold,
    this.onRecovered,
    this.interval = const Duration(minutes: 1),
  });

  /// 磁盘空间查询（主 isolate 的可用实现）。
  final DiskSpace diskSpace;

  /// 数据目录（其所在卷即录音写盘的卷）。
  final String dataDir;

  /// 当前阈值字节数（读设置，可随设置变化）。
  final MinFreeBytesLoader minFreeBytes;

  /// 低于阈值时的动作（通常：停止监听 + 通知用户）。
  final Future<void> Function(int freeBytes) onBelowThreshold;

  /// 低于阈值后恢复到阈值以上时的动作（通常：自动继续监听）。
  ///
  /// 只在「之前确实触发过 onBelowThreshold」时调用一次，避免正常监听期间
  /// 每轮都去重启引擎。
  final Future<void> Function(int freeBytes)? onRecovered;

  /// 检查间隔。
  final Duration interval;

  /// 连续多少次高于阈值才恢复（避免复制大文件时短暂回升又下降）。
  final int recoverStreak = 2;

  Timer? _timer;
  var _acting = false;
  var _below = false;
  var _aboveStreak = 0;

  bool get isRunning => _timer != null;

  /// 当前是否处于「磁盘不足已触发」状态。
  bool get belowThreshold => _below;

  void start() {
    if (_timer != null) {
      EchoLog.verbose(EchoTag.recorder, '磁盘兜底检查已在运行，忽略重复启动');
      return;
    }
    EchoLog.info(
      EchoTag.recorder,
      '启动磁盘兜底检查（每 ${interval.inSeconds} 秒，连续 $recoverStreak 次恢复才继续监听）',
    );
    _timer = Timer.periodic(interval, (_) => check());
  }

  void stop() {
    if (_timer != null) {
      EchoLog.info(EchoTag.recorder, '停止磁盘兜底检查');
    }
    _timer?.cancel();
    _timer = null;
  }

  /// 立即检查一次（公开便于测试）。异常静默（查不到就下次再查）。
  Future<void> check() async {
    if (_acting || _timer == null) {
      return;
    }
    _acting = true;
    try {
      final free = await diskSpace.freeBytes(dataDir);
      final threshold = await minFreeBytes();
      EchoLog.verbose(EchoTag.recorder, '磁盘检查：剩余 $free 字节（阈值 $threshold）');
      if (free < threshold) {
        _aboveStreak = 0;
        if (!_below) {
          _below = true;
          EchoLog.warning(EchoTag.recorder, '磁盘剩余不足：$free 字节（阈值 $threshold），触发暂停监听');
          await onBelowThreshold(free);
        }
      } else if (_below) {
        _aboveStreak++;
        EchoLog.debug(
          EchoTag.recorder,
          '磁盘空间回升（$free 字节 ≥ 阈值 $threshold），连续 $_aboveStreak/$recoverStreak 次',
        );
        if (_aboveStreak >= recoverStreak) {
          _below = false;
          _aboveStreak = 0;
          EchoLog.info(EchoTag.recorder, '磁盘空间已恢复（$free 字节），触发自动继续监听');
          await onRecovered?.call(free);
        }
      }
    } catch (error) {
      // 查询失败不阻塞录音，等下一轮。
      EchoLog.warning(EchoTag.recorder, '磁盘空间检查失败，等下一轮（${error.runtimeType}）');
    } finally {
      _acting = false;
    }
  }
}
