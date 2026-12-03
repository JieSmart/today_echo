/// 主 isolate 一侧的 Android 录音控制代理与前台服务编排。
///
/// [AndroidForegroundRecorderProxy] 实现 [RecorderController]：把
/// startListening / stopListening 翻译成「启动前台服务 + 向服务 isolate 发命令」，
/// 并把服务 isolate 回传的状态 map 重放为状态流。ready 握手保证命令不会
/// 早于 TaskHandler 注册而丢失。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:record/record.dart';

import '../recorder_status_codec.dart';
import 'android_task_handler.dart' show echoRecorderTaskCallback;

/// 服务 isolate 引擎所需的配置（由装配层按当前设置提供，可随设置更新）。
final class AndroidRecorderConfig {
  const AndroidRecorderConfig({
    required this.dataRoot,
    required this.vadModelPath,
    this.liveAsrModelRoot,
    this.liveAsrSource = 'local',
    this.asrBaseUrl,
    this.liveAsrOptionId,
    this.liveAsrTier,
    this.liveAsrGlossary = const [],
    this.inputDeviceId = '',
    this.inputDeviceLabel = '',
    this.logLevel = EchoLogLevel.info,
    required this.silenceTimeoutMinutes,
    required this.minFreeBytes,
  });

  final String dataRoot;
  final String vadModelPath;

  /// 实时字幕模型根目录；本地档下选用型号文件不齐全时服务侧引擎不装实时
  /// 转写器（远程档不看这里）。
  final String? liveAsrModelRoot;

  /// 实时字幕识别来源（'local' | 'remote'）与远程服务根地址，见
  /// buildRecordingEngine 同名参数。
  final String liveAsrSource;
  final String? asrBaseUrl;

  /// 选用的实时字幕型号 id（见 echo_speech 的 kLiveAsrOptions）。
  final String? liveAsrOptionId;

  /// 当前已装识别档位（伪流式实时字幕复用其离线识别模型）与术语表，见
  /// buildRecordingEngine 同名参数。
  final ModelTier? liveAsrTier;
  final List<String> liveAsrGlossary;

  /// 设置里选用的麦克风（空 id = 系统默认）；服务 isolate 用它构造
  /// record 的 InputDevice，设备失效时由 MicFrameSource 回退默认。
  final String inputDeviceId;
  final String inputDeviceLabel;

  /// 服务 isolate 的日志等级（随命令下发，运行中可改）。
  final EchoLogLevel logLevel;
  final int silenceTimeoutMinutes;
  final int minFreeBytes;

  Map<String, Object?> buildCommand(String cmd) => <String, Object?>{
    'cmd': cmd,
    'dataRoot': dataRoot,
    'vadModelPath': vadModelPath,
    'liveAsrModelRoot': liveAsrModelRoot,
    'liveAsrSource': liveAsrSource,
    'asrBaseUrl': asrBaseUrl,
    'liveAsrOptionId': liveAsrOptionId,
    'liveAsrTier': liveAsrTier?.name,
    'liveAsrGlossary': liveAsrGlossary,
    'inputDeviceId': inputDeviceId,
    'inputDeviceLabel': inputDeviceLabel,
    'logLevel': logLevel.name,
    'silenceTimeoutMinutes': silenceTimeoutMinutes,
    'minFreeBytes': minFreeBytes,
  };
}

/// 主 isolate 的录音控制器代理（仅 Android 使用）。
final class AndroidForegroundRecorderProxy implements RecorderController {
  AndroidForegroundRecorderProxy({
    required this._configProvider,
    Future<void> Function()? stopService,
  }) : _stopServiceImpl = stopService ?? _stopServiceIfRunning;

  final Future<AndroidRecorderConfig> Function() _configProvider;
  final Future<void> Function() _stopServiceImpl;

  final _statusController = StreamController<RecorderStatus>.broadcast();
  final _levelController = StreamController<double>.broadcast();
  final _liveTranscriptController = StreamController<List<LiveUtterance>>.broadcast();
  RecorderStatus _current = RecorderStatus.stopped;
  var _listenRequested = false;

  /// 未消费的 ready 标记：服务先于 startListening 起来时置位。
  var _serviceReady = false;

  @override
  RecorderStatus get current => _current;

  @override
  Stream<RecorderStatus> get status => _statusController.stream;

  @override
  Stream<double> get levels => _levelController.stream;

  /// 实时转写流：服务 isolate 的流式识别行经此转发（见 recorder_status_codec）。
  @override
  Stream<List<LiveUtterance>> get liveTranscript => _liveTranscriptController.stream;

  /// 初始化通信端口与插件配置（App 启动时调用一次），并注册数据回调。
  void init() {
    EchoLog.info(EchoTag.recorder, 'Android 录音代理初始化通信端口与前台服务配置');
    FlutterForegroundTask.initCommunicationPort();
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'today_echo_recorder',
        channelName: '今日回响监听服务',
        channelDescription: '后台监听与录音的前台服务通知',
        channelImportance: NotificationChannelImportance.LOW,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        autoRunOnBoot: false, // Android 14+ 不允许开机启动麦克风前台服务。
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
      ),
    );
  }

  @override
  Future<void> startListening() async {
    EchoLog.verbose(
      EchoTag.recorder,
      'Android 开始监听请求（当前 ${_current.phase.name}、已请求=$_listenRequested、'
      '服务就绪=$_serviceReady）',
    );
    if (_listenRequested) {
      // 暂停态（服务被杀 / 引擎装配失败）再点「开始」：让服务重建引擎，
      // 而不是直接返回导致用户要点两次。
      if (_current.phase == RecorderPhase.paused) {
        EchoLog.debug(EchoTag.recorder, '暂停态下重新开始监听，通知服务重建引擎');
        _sendData(const {'cmd': 'retryListening'});
      }
      return;
    }
    _listenRequested = true;
    // 服务 isolate 内的 record 无法弹系统授权框，先在主 isolate 确保麦克风权限。
    if (!await AudioRecorder().hasPermission(request: true)) {
      EchoLog.warning(EchoTag.recorder, '未授予麦克风权限，Android 监听未启动');
      _listenRequested = false;
      _emit(const RecorderStatus(phase: RecorderPhase.paused, pauseReason: '未授予麦克风权限'));
      return;
    }
    try {
      await _ensureService();
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.recorder, '启动 Android 前台服务失败', error, stackTrace);
      _listenRequested = false;
      _emit(RecorderStatus(phase: RecorderPhase.paused, pauseReason: '无法启动前台服务：$error'));
      return;
    }
    if (_serviceReady) {
      _sendStart();
    } else {
      EchoLog.debug(EchoTag.recorder, '前台服务尚未就绪，等待 ready 握手后启动引擎');
    }
    // 服务尚未 ready 的情况由 _onTaskData 的 ready 握手接手。
  }

  @override
  Future<void> stopListening() async {
    EchoLog.info(EchoTag.recorder, 'Android 停止监听（当前 ${_current.phase.name}）');
    if (!_listenRequested) {
      _emit(RecorderStatus.stopped);
      return;
    }
    _listenRequested = false;
    _serviceReady = false;
    _sendData(const {'cmd': 'stopListening'});
    _emit(RecorderStatus.stopped);
    await _stopService();
  }

  @override
  Future<void> finishSegment() async {
    EchoLog.verbose(EchoTag.recorder, 'Android 请求结束当前片段');
    // 不改 _listenRequested / 服务状态：只收尾当前片段，监听继续。
    // 状态回 listening 由服务 isolate 的状态流回传。
    _sendData(const {'cmd': 'finishSegment'});
  }

  /// 设置变化后重建服务 isolate 内的引擎（监听中会收尾当前片段并重启）。
  void reconfigure() {
    if (!_listenRequested) {
      EchoLog.verbose(EchoTag.recorder, '未在监听，忽略 Android 引擎重配置');
      return;
    }
    EchoLog.info(EchoTag.recorder, 'Android 通知服务 isolate 重建录音引擎');
    unawaited(_sendConfig('reinit'));
  }

  /// 组装配置并发送；配置组装可能要读 SQLite（实时字幕选用型号）。
  Future<void> _sendConfig(String cmd) async {
    final config = await _configProvider();
    EchoLog.debug(
      EchoTag.recorder,
      '向 Android 服务下发配置（$cmd，实时字幕来源 ${config.liveAsrSource}、'
      '日志等级 ${config.logLevel.name}）',
    );
    _sendData(config.buildCommand(cmd));
  }

  Future<void> _ensureService() async {
    if (await FlutterForegroundTask.isRunningService) {
      EchoLog.debug(EchoTag.recorder, 'Android 前台服务已在运行，直接置就绪');
      _serviceReady = true;
      return;
    }
    EchoLog.debug(EchoTag.recorder, '启动 Android 前台服务（microphone 类型）');
    final result = await FlutterForegroundTask.startService(
      serviceId: 100,
      notificationTitle: '今日回响',
      notificationText: '正在启动监听…',
      callback: echoRecorderTaskCallback,
      serviceTypes: [ForegroundServiceTypes.microphone],
    );
    if (result is ServiceRequestFailure) {
      throw result.error;
    }
    EchoLog.debug(EchoTag.recorder, 'Android 前台服务启动请求已受理（${result.runtimeType}）');
  }

  Future<void> _stopService() => _stopServiceImpl();

  static Future<void> _stopServiceIfRunning() async {
    if (await FlutterForegroundTask.isRunningService) {
      EchoLog.debug(EchoTag.recorder, '停止 Android 前台服务');
      await FlutterForegroundTask.stopService();
    } else {
      EchoLog.verbose(EchoTag.recorder, 'Android 前台服务未运行，无需停止');
    }
  }

  void _sendStart() {
    unawaited(_sendConfig('startListening'));
  }

  void _sendData(Object data) {
    try {
      FlutterForegroundTask.sendDataToTask(data);
    } catch (error) {
      // 通道未就绪时忽略（服务重建后会重新握手）。
      EchoLog.warning(EchoTag.recorder, '向 Android 服务发送数据失败（通道可能未就绪）$error');
    }
  }

  /// 运行中把新等级下发给服务 isolate。
  void setLogLevel(EchoLogLevel level) {
    EchoLog.debug(EchoTag.config, '向 Android 服务下发日志等级 ${level.name}');
    try {
      FlutterForegroundTask.sendDataToTask({'cmd': 'setLogLevel', 'level': level.name});
    } catch (_) {
      // 服务未启动：下次 startListening 的配置里会带上新等级。
      EchoLog.verbose(EchoTag.config, 'Android 服务未启动，日志等级将在下次启动时携带');
    }
  }

  /// 测试钩子：直接驱动数据回调（绕过插件通道）。
  @visibleForTesting
  void handleTaskData(Object data) => _onTaskData(data);

  void _onTaskData(Object data) {
    if (data is Map && data['evt'] == 'log') {
      // 服务 isolate 的 Talker 记录：转发进主 Talker（历史/查看器/文件）。
      EchoLog.recordExternalMap(Map<String, Object?>.from(data)..remove('evt'));
      return;
    }
    if (data is Map && data['evt'] == 'ready') {
      EchoLog.info(EchoTag.recorder, 'Android 服务通道就绪（ready）');
      _serviceReady = true;
      if (_listenRequested) {
        _sendStart();
      }
      return;
    }
    if (data is Map && data['evt'] == 'engineError') {
      EchoLog.error(EchoTag.recorder, 'Android 服务引擎错误：${data['message'] ?? '未知错误'}');
      return;
    }
    if (data is Map && data['evt'] == 'live') {
      // 实时转写行：文本变化时才发（频率与电平流同量级），直接解码转发。
      if (!_liveTranscriptController.isClosed) {
        _liveTranscriptController.add(decodeLiveUtterances(data['lines']));
      }
      return;
    }
    if (data is Map && data['level'] is double) {
      // 电平事件高频，直接转发，不进状态编解码。
      _levelController.add(data['level'] as double);
      return;
    }
    if (data is Map && data.containsKey('phase')) {
      final status = decodeRecorderStatus(data);
      _emit(status);
      // 系统中断（麦克风被掐断等）现在由服务侧发 paused 并自行退避重建，
      // 代理不清监听请求、不停前台服务；只有用户 stopListening 才停服务。
      // stopped 仍保留为防御：即使服务回传非用户 stopped，也不在这里停服务。
      // 服务被系统杀死：只收到 paused，主侧仍以为在监听。清掉请求标记，
      // 用户点一次「开始监听」就能真正重启（而不是先停再开两次）。
      if (status.phase == RecorderPhase.paused && (status.pauseReason?.contains('系统终止') ?? false)) {
        _listenRequested = false;
        _serviceReady = false;
      }
    }
  }

  /// 测试钩子：当前是否仍持有「用户想监听」的请求。
  @visibleForTesting
  bool get debugListenRequested => _listenRequested;

  /// 测试钩子：设置监听请求标记（跳过权限 / 服务启动的真实链路）。
  @visibleForTesting
  void debugSetListenRequested(bool value) => _listenRequested = value;

  void _emit(RecorderStatus status) {
    final previous = _current;
    _current = status;
    if (previous.phase != status.phase) {
      final id = status.currentRecordingId;
      EchoLog.debug(
        EchoTag.recorder,
        'Android 录音状态 ${previous.phase.name}→${status.phase.name}'
        '（原因 ${status.pauseReason ?? '无'}${id == null ? '' : '、片段 ${echoShortId(id)}'}）',
      );
    }
    _statusController.add(status);
  }

  /// 释放资源（测试用）。
  void dispose() {
    EchoLog.info(EchoTag.recorder, '释放 Android 录音代理');
    FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    _statusController.close();
    _levelController.close();
    _liveTranscriptController.close();
  }
}
