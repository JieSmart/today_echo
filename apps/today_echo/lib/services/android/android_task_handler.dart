/// Android 前台服务中的录音引擎一侧（TaskHandler isolate）。
///
/// flutter_foreground_task 为前台服务创建**独立 FlutterEngine**，只执行
/// [echoRecorderTaskCallback] 入口点：引擎（麦克风采集 + VAD + 写盘）整体跑在
/// 服务 isolate 里，与官方 record_service 示例一致。主 isolate 被 App 划走、
/// Activity 销毁时服务 isolate 继续录音。
///
/// 与主 isolate 的协议（只能传基础类型与 Map/List）：
/// - 服务 → 主：{'evt': 'ready'}、[encodeRecorderStatus] 的状态 map；
/// - 主 → 服务：{'cmd': 'startListening' | 'stopListening' | 'reinit' | 'finishSegment'}，
///   startListening / reinit 的 map 内附带引擎配置字段。
///
/// 磁盘空间在服务 isolate 内查不了（独立引擎，主 Activity 的 MethodChannel
/// 不可达），片段落库也在主 isolate 对账完成 —— 分别由 DiskWatchdog 与
/// startup_repair 负责。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:record/record.dart' show InputDevice;

import '../recorder_status_codec.dart';
import '../recording_engine.dart';

/// 前台服务回调入口（必须是顶层函数）。
@pragma('vm:entry-point')
void echoRecorderTaskCallback() {
  FlutterForegroundTask.setTaskHandler(EchoRecorderTaskHandler());
}

/// 服务 isolate 引擎配置：从主 isolate 的命令 map 解析出的强类型视图。
///
/// 独立于 [EchoRecorderTaskHandler] 的纯数据层：解析规则可单测，装配函数
/// 只吃这份配置，避免命令 map 的字段名散落在生命周期逻辑里。
final class EchoRecorderTaskConfig {
  const EchoRecorderTaskConfig({
    required this.dataRoot,
    required this.vadModelPath,
    required this.liveAsrModelRoot,
    required this.liveAsrSource,
    required this.asrBaseUrl,
    required this.liveAsrOptionId,
    required this.liveAsrTier,
    required this.liveAsrGlossary,
    required this.inputDeviceId,
    required this.inputDeviceLabel,
    required this.silenceTimeoutMinutes,
    required this.minFreeBytes,
  });

  /// 从命令 map 解析（字段与 [AndroidRecorderConfig.buildCommand] 对齐）。
  factory EchoRecorderTaskConfig.fromCommand(Map<Object?, Object?> data) {
    final glossaryRaw = data['liveAsrGlossary'];
    return EchoRecorderTaskConfig(
      dataRoot: data['dataRoot'] as String,
      vadModelPath: data['vadModelPath'] as String,
      liveAsrModelRoot: data['liveAsrModelRoot'] as String?,
      liveAsrSource: data['liveAsrSource'] as String? ?? 'local',
      asrBaseUrl: data['asrBaseUrl'] as String?,
      liveAsrOptionId: data['liveAsrOptionId'] as String?,
      liveAsrTier: data['liveAsrTier'] as String?,
      liveAsrGlossary: glossaryRaw is List ? List<String>.from(glossaryRaw) : const [],
      inputDeviceId: (data['inputDeviceId'] as String?)?.trim() ?? '',
      inputDeviceLabel: (data['inputDeviceLabel'] as String?)?.trim() ?? '',
      silenceTimeoutMinutes: data['silenceTimeoutMinutes'] as int,
      minFreeBytes: data['minFreeBytes'] as int,
    );
  }

  final String dataRoot;
  final String vadModelPath;
  final String? liveAsrModelRoot;
  final String liveAsrSource;
  final String? asrBaseUrl;
  final String? liveAsrOptionId;
  final String? liveAsrTier;
  final List<String> liveAsrGlossary;
  final String inputDeviceId;
  final String inputDeviceLabel;
  final int silenceTimeoutMinutes;
  final int minFreeBytes;
}

/// 服务 isolate 内引擎装配的可注入签名（测试用 fake 捕获配置）。
typedef TaskEngineBuilder = RecordingEngine Function(
  EchoRecorderTaskConfig config,
  void Function(Object error, StackTrace stackTrace) onError,
);

/// 服务 isolate 内的录音任务。
final class EchoRecorderTaskHandler extends TaskHandler {
  EchoRecorderTaskHandler({
    TaskEngineBuilder? engineBuilder,
    void Function(Map<String, Object?> data)? sendToMain,
    void Function(String notificationText)? updateService,
    this.retryDelays = const [Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 5)],
  }) : _engineBuilder = engineBuilder ?? _buildEngine,
       _sendToMain = sendToMain ?? FlutterForegroundTask.sendDataToMain,
       _updateService =
           updateService ?? ((text) => FlutterForegroundTask.updateService(notificationText: text));
  RecordingEngine? _engine;
  StreamSubscription<RecorderStatus>? _subscription;
  StreamSubscription<double>? _levelSubscription;
  StreamSubscription<List<LiveUtterance>>? _liveSubscription;

  final TaskEngineBuilder _engineBuilder;
  final void Function(Map<String, Object?> data) _sendToMain;
  final void Function(String notificationText) _updateService;

  /// 音频中断后的重建退避序列（最后一项为上限），与桌面控制器同构。
  final List<Duration> retryDelays;

  Timer? _retryTimer;
  int _retryStrikes = 0;

  /// 引擎配置（startListening / reinit 命令携带）。
  EchoRecorderTaskConfig? _config;

  /// 主 isolate 是否要求监听（配置未就绪时先记住，ready 后再启动引擎）。
  bool _listenRequested = false;

  /// 测试钩子：当前是否持有引擎。
  @visibleForTesting
  bool get debugHasEngine => _engine != null;

  /// 测试钩子：仍存活的引擎流订阅数（status / level / liveTranscript）。
  @visibleForTesting
  int get debugActiveSubscriptions => [
    _subscription,
    _levelSubscription,
    _liveSubscription,
  ].where((subscription) => subscription != null).length;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    // 通知主 isolate：命令通道已就绪。
    _sendToMain(const {'evt': 'ready'});
  }

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  void onReceiveData(Object data) {
    if (data is! Map) {
      return;
    }
    switch (data['cmd']) {
      case 'startListening':
        _config = EchoRecorderTaskConfig.fromCommand(data);
        _listenRequested = true;
        _resetRetry();
        _ensureEngine();
      case 'reinit':
        _config = EchoRecorderTaskConfig.fromCommand(data);
        _resetRetry();
        if (_listenRequested) {
          _restartEngine();
        }
      case 'stopListening':
        // 用户主动停止：取消所有在途重建，服务不再自愈。
        _listenRequested = false;
        _resetRetry();
        _teardownEngine();
      case 'finishSegment':
        // 手动收尾当前片段；未在录音时引擎侧是空操作，监听继续。
        _engine?.recorder.finishSegment();
      case 'retryListening':
        // 暂停（装配失败 / 麦克风被回收）后重试：重建引擎再启动。
        _listenRequested = true;
        _resetRetry();
        _restartEngine();
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    _resetRetry();
    await _teardownEngine();
    if (_listenRequested) {
      // 被系统终止时告知主 isolate（用户要求停止的不算）。
      _sendToMain(
        encodeRecorderStatus(
          const RecorderStatus(phase: RecorderPhase.paused, pauseReason: '前台服务被系统终止'),
        ),
      );
    }
  }

  /// 装配并启动引擎（已运行、缺配置或用户已停止时为空操作）。
  Future<void> _ensureEngine() async {
    final config = _config;
    if (!_listenRequested || _engine != null || config == null) {
      return;
    }
    try {
      final engine = _engineBuilder(config, (error, stackTrace) {
        _sendToMain({'evt': 'engineError', 'message': '$error'});
      });
      _subscription = engine.recorder.status.listen((status) {
        _sendToMain(encodeRecorderStatus(status));
        _updateNotification(status);
        _onEngineStatus(status);
      });
      // 实时电平转发给主 isolate（界面波形）；约 10 Hz，开销可忽略。
      _levelSubscription = engine.recorder.levels.listen((level) {
        _sendToMain(<String, Object?>{'level': level});
        // 只有真实非零帧才算恢复；暂停时补发的 0 不能取消重试。
        if (level > 0) {
          _resetRetry();
        }
      });
      // 实时转写行转发给主 isolate（HUD 与「今天」页字幕）；文本变化时才发，
      // 帧率与电平流同量级，跨 isolate 开销可忽略。
      _liveSubscription = engine.recorder.liveTranscript.listen((lines) {
        _sendToMain(<String, Object?>{'evt': 'live', 'lines': encodeLiveUtterances(lines)});
      });
      _engine = engine;
      await engine.recorder.startListening();
      if (!_listenRequested) {
        // 启动期间用户已 stop：别把刚装配好的引擎挂回去。
        await _teardownEngine();
      }
    } catch (error) {
      // 服务 isolate 装配失败（模型缺失 / VAD 加载失败）不能让用户看到
      // 「正在监听」却没在录：清理半成品并回传暂停原因。
      _sendToMain({'evt': 'engineError', 'message': '$error'});
      await _teardownEngine();
      if (!_listenRequested) {
        return; // 用户已主动停止：不要再用 paused 覆盖 stopped。
      }
      _sendToMain(
        encodeRecorderStatus(
          RecorderStatus(phase: RecorderPhase.paused, pauseReason: '录音引擎启动失败：$error'),
        ),
      );
    }
  }

  /// 停止当前引擎（收尾片段、释放 VAD）。
  Future<void> _teardownEngine() async {
    final engine = _engine;
    if (engine == null) {
      return;
    }
    _engine = null;
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    final levelSubscription = _levelSubscription;
    _levelSubscription = null;
    await levelSubscription?.cancel();
    final liveSubscription = _liveSubscription;
    _liveSubscription = null;
    await liveSubscription?.cancel();
    await engine.recorder.stopListening();
    engine.vad.dispose();
    engine.live?.dispose();
  }

  /// 设置变化后的重建：收尾当前片段，用新配置重启。
  Future<void> _restartEngine() async {
    await _teardownEngine();
    if (!_listenRequested) {
      return;
    }
    await _ensureEngine();
  }

  /// 引擎状态驱动的服务侧自愈：音频中断（以及启动失败）的 paused 按
  /// [retryDelays] 退避重建；回到 listening / recording 即取消重试。
  void _onEngineStatus(RecorderStatus status) {
    switch (status.phase) {
      case RecorderPhase.listening:
      case RecorderPhase.recording:
        _resetRetry();
      case RecorderPhase.paused:
        final reason = status.pauseReason;
        if (!_listenRequested || reason == null) {
          return;
        }
        if (reason.startsWith(kAudioInterruptedPausePrefix) ||
            reason.startsWith(kAudioStartFailedPausePrefix)) {
          _scheduleRetry();
        }
      case RecorderPhase.stopped:
        // 用户 stop 由命令侧同步取消重试；非用户 stopped 不在这里自愈。
        break;
    }
  }

  void _scheduleRetry() {
    if (!_listenRequested || _retryTimer != null) {
      return;
    }
    final delays = retryDelays;
    final delay = delays.isEmpty
        ? const Duration(seconds: 1)
        : delays[_retryStrikes < delays.length ? _retryStrikes : delays.length - 1];
    _retryStrikes++;
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      if (!_listenRequested) {
        return;
      }
      unawaited(_restartEngine());
    });
  }

  void _resetRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _retryStrikes = 0;
  }

  void _updateNotification(RecorderStatus status) {
    final text = switch (status.phase) {
      RecorderPhase.listening => '正在聆听，等待人声',
      RecorderPhase.recording => '正在录音',
      RecorderPhase.paused => status.pauseReason ?? '监听已暂停',
      RecorderPhase.stopped => '监听已停止',
    };
    _updateService(text);
  }

  /// 生产装配：与主 isolate 的 buildRecordingEngine 参数保持一致。
  static RecordingEngine _buildEngine(
    EchoRecorderTaskConfig config,
    void Function(Object error, StackTrace stackTrace) onError,
  ) {
    final inputDevice = config.inputDeviceId.isEmpty
        ? null
        : InputDevice(
            id: config.inputDeviceId,
            label: config.inputDeviceLabel.isEmpty ? config.inputDeviceId : config.inputDeviceLabel,
          );
    return buildRecordingEngine(
      dataRoot: config.dataRoot,
      vadModelPath: config.vadModelPath,
      liveAsrModelRoot: config.liveAsrModelRoot,
      liveAsrSource: config.liveAsrSource,
      asrBaseUrl: config.asrBaseUrl,
      liveAsrOptionId: config.liveAsrOptionId,
      liveAsrTier: tierFromName(config.liveAsrTier),
      liveAsrGlossary: config.liveAsrGlossary,
      inputDevice: inputDevice,
      silenceTimeoutMinutes: config.silenceTimeoutMinutes,
      minFreeBytes: config.minFreeBytes,
      recordings: const NoopRecordingRepository(),
      diskSpace: const UnavailableDiskSpace(),
      onError: onError,
    );
  }
}
