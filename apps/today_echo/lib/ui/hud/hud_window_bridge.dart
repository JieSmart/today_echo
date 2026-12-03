/// HUD 子窗 engine 侧的桥：接收主窗推送（状态/电平/转写/主色调）喂本地
/// 流，并把 HUD 命令回传主窗。
///
/// 子 engine 没有主 app 的装配（无数据库、无录音引擎）；[remoteController]
/// 以 [RecorderController] 契约形态暴露桥接数据，供 ProviderScope
/// overrides 替换 ui/providers 的接口面——LiveHud / LiveWaveform 等组件
/// 只依赖契约 provider，零改动复用（见 hud_sub_app.dart）。
library;

import 'dart:async';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart' show MethodChannel;

import 'hud_window_protocol.dart';

/// HUD 子窗桥：装配在 runHudSubApp 里，随子窗进程存活。
final class HudWindowBridge {
  HudWindowBridge(this._controller) : _variant = themeVariantFromArgument(_controller.arguments);

  final WindowController _controller;
  AppThemeVariant _variant;

  final _status = StreamController<RecorderStatus>.broadcast();
  final _levels = StreamController<double>.broadcast();
  final _transcript = StreamController<List<LiveUtterance>>.broadcast();
  final _variants = StreamController<AppThemeVariant>.broadcast();
  RecorderStatus _current = RecorderStatus.stopped;

  RecorderController? _remoteController;
  WindowController? _cachedMain;

  /// 契约形态的桥接录音控制器（喂 recorderControllerProvider）。
  RecorderController get remoteController =>
      _remoteController ??= _HudRemoteRecorderController(this);

  /// 初始主色调（来自创建参数，首帧即正确，不等主题推送）。
  AppThemeVariant get initialThemeVariant => _variant;

  /// 主色调变化流（设置变化时主窗推送）。
  Stream<AppThemeVariant> get themeVariant => _variants.stream;

  /// 注册本窗 handler + 向主窗发起就绪握手。
  Future<void> start() async {
    await _controller.setWindowMethodHandler((call) async {
      switch (call.method) {
        case HudWindowMethod.status:
          _current = decodeRecorderStatus(call.arguments);
          _status.add(_current);
        case HudWindowMethod.level:
          _levels.add((call.arguments as num?)?.toDouble() ?? 0);
        case HudWindowMethod.transcript:
          _transcript.add(decodeLiveUtterances(call.arguments));
        case HudWindowMethod.theme:
          _variant = AppThemeVariant.fromName(call.arguments as String?);
          _variants.add(_variant);
          EchoLog.info(EchoTag.hud, 'HUD 收到主题变体：${_variant.name}');
        default:
          EchoLog.warning(EchoTag.hud, 'HUD 收到未知推送：${call.method}');
      }
      return null;
    });
    // 就绪握手：主窗收到 ready 后推一次全量快照（状态 + 主色调）。
    // create 返回后主窗立刻推的那次快照可能赶在本 handler 建立之前
    // 被丢，握手兜底保证 HUD 不空等。
    final main = await _findMainWindow();
    if (main == null) {
      EchoLog.warning(EchoTag.hud, 'HUD 就绪握手失败：找不到主窗');
      return;
    }
    await main.invokeMethod<dynamic>(HudWindowMethod.ready);
    EchoLog.info(EchoTag.hud, 'HUD 已发起就绪握手');
  }

  /// 拖动起手：HUD 窗私有原生通道（MainFlutterWindow.swift 的 startDrag
  /// handler，主线程取 currentEvent 执行 performWindowDrag——window_manager
  /// startDragging 同款手法）。
  Future<void> startDrag() {
    EchoLog.debug(EchoTag.hud, 'HUD 请求拖动窗口');
    return _dragChannel.invokeMethod<void>('startDrag');
  }

  /// 置顶开关：走同一私有原生通道（MainFlutterWindow.swift 的
  /// setAlwaysOnTop handler 改 NSWindow.level），默认 true = 浮在普通窗
  /// 之上（现状行为）；false = 普通层。
  Future<void> setAlwaysOnTop(bool pinned) {
    EchoLog.info(EchoTag.hud, 'HUD 置顶切换：${pinned ? '置顶' : '普通层'}');
    return _dragChannel.invokeMethod<void>(HudWindowMethod.setAlwaysOnTop, pinned);
  }

  static const MethodChannel _dragChannel = MethodChannel('today_echo/hud_window');

  /// 主窗 controller：窗口参数非 hud 前缀的那一个（主窗参数为空）。
  Future<WindowController?> _findMainWindow() async {
    final cached = _cachedMain;
    if (cached != null) return cached;
    for (final window in await WindowController.getAll()) {
      if (!isHudWindowArgument(window.arguments)) {
        _cachedMain = window;
        return window;
      }
    }
    return null;
  }

  /// 把 HUD engine 的日志记录转给主窗 Talker（HUD 自己不写文件）。
  Future<void> forwardLog(Map<String, Object?> record) async {
    final main = await _findMainWindow();
    if (main == null) return;
    try {
      await main.invokeMethod<dynamic>(HudWindowMethod.log, record);
    } catch (_) {
      // 主窗未就绪：日志尽力而为，不拖累 HUD。
    }
  }

  /// 把 HUD engine 的未捕获异常转给主窗 CrashCapture。
  Future<void> forwardError(Object error, StackTrace stack) async {
    final main = await _findMainWindow();
    if (main == null) return;
    try {
      await main.invokeMethod<dynamic>(HudWindowMethod.error, {
        'error': '$error',
        'stack': '$stack',
        'type': error.runtimeType.toString(),
      });
    } catch (_) {}
  }

  Future<void> _finishSegment() async {
    EchoLog.info(EchoTag.hud, 'HUD 请求结束本段');
    final main = await _findMainWindow();
    await main?.invokeMethod<dynamic>(HudWindowMethod.finishSegment);
  }

  /// 「打开主窗口」：HUD 命令回传主窗（主窗侧走 windowManager.show）。
  Future<void> restoreMainCommand() async {
    EchoLog.info(EchoTag.hud, 'HUD 请求打开主窗口');
    final main = await _findMainWindow();
    await main?.invokeMethod<dynamic>(HudWindowMethod.restoreMain);
  }
}

/// 桥接版 [RecorderController]：数据全部来自主窗推送，命令回传主窗。
///
/// HUD 不发起/停止监听：「停止监听」刻意不放 HUD（一次误触 = 之后所有
/// 天静默无录音，代价过高，与主窗版 HUD 同一取舍），监听开关走托盘
/// 与主窗。
final class _HudRemoteRecorderController implements RecorderController {
  _HudRemoteRecorderController(this._bridge);

  final HudWindowBridge _bridge;

  @override
  RecorderStatus get current => _bridge._current;

  @override
  Stream<RecorderStatus> get status => _bridge._status.stream;

  @override
  Stream<double> get levels => _bridge._levels.stream;

  @override
  Stream<List<LiveUtterance>> get liveTranscript => _bridge._transcript.stream;

  @override
  Future<void> startListening() async {}

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> finishSegment() => _bridge._finishSegment();
}
