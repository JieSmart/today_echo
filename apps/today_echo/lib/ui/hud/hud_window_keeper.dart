/// HUD 独立小窗的主窗侧守护（desktop_multi_window）。
///
/// 职责：
/// - 随录音状态 show/hide HUD 子窗（状态机复用
///   [hudWindowTransitionFor]；**一次创建、show/hide 复用**——上游反复
///   创建/销毁子窗有句柄泄漏 MixinNetwork/flutter-plugins#484，
///   show/hide 不销毁窗口、不走该路径）；
/// - 把录音状态、输入电平、实时转写、主色调推给 HUD engine——子窗是
///   同进程独立 engine（无共享 Riverpod），主窗 engine 是唯一事实源；
/// - 接 HUD 回传命令（结束本段 / 打开主窗口）。
///
/// 仅 macOS：desktop_multi_window 只有桌面实现，本 app 桌面只有 macOS。
library;

import 'dart:async';
import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:echo_core/echo_core.dart';

import '../../services/crash_report/crash_capture.dart';
import 'hud_window_protocol.dart';
import 'hud_window_transition.dart';

/// 创建 HUD 子窗的工厂（测试注入 fake；生产用 desktop_multi_window）。
typedef HudWindowFactory = Future<WindowController> Function(WindowConfiguration configuration);

/// 取当前主窗 controller 的工厂（测试注入 fake；生产用 fromCurrentEngine）。
typedef HudMainWindowProvider = Future<WindowController> Function();

/// HUD 独立小窗守护：装配层持有，随 app 生命周期存活。
final class HudWindowKeeper {
  HudWindowKeeper({
    required this.recorder,
    required this.onRestoreMain,
    required Stream<AppSettings> settingsStream,
    required AppSettings initialSettings,
    HudWindowFactory? createHudWindow,
    HudMainWindowProvider? mainWindowProvider,
    bool? isMacOS,
  }) : _themeVariant = initialSettings.themeVariant,
       _createHudWindow = createHudWindow ?? WindowController.create,
       _mainWindowProvider = mainWindowProvider ?? WindowController.fromCurrentEngine,
       _isMacOS = isMacOS ?? Platform.isMacOS {
    _settingsSub = settingsStream.listen((next) {
      final changed = next.themeVariant != _themeVariant;
      _themeVariant = next.themeVariant;
      // 主色调变化即时推给存活的 HUD（隐藏中的窗口收了也不亏，show 时
      // 还会再推一次快照兜底）。
      unawaited(_tryPush(HudWindowMethod.theme, _themeVariant.name));
      if (changed) {
        EchoLog.debug(EchoTag.hud, 'HUD 主题变体更新：${_themeVariant.name}');
      }
    });
  }

  /// 录音控制器（状态/电平/转写三条流的来源，命令的落点）。
  final RecorderController recorder;

  /// 「打开主窗口」回调（装配层给 windowManager.show）。
  final Future<void> Function() onRestoreMain;

  AppThemeVariant _themeVariant;
  final HudWindowFactory _createHudWindow;
  final HudMainWindowProvider _mainWindowProvider;
  final bool _isMacOS;

  WindowController? _hud;
  RecorderPhase? _lastPhase;
  StreamSubscription<RecorderStatus>? _statusSub;
  StreamSubscription<double>? _levelSub;
  StreamSubscription<List<LiveUtterance>>? _transcriptSub;
  StreamSubscription<AppSettings>? _settingsSub;

  /// 接线：注册主窗命令 handler + 订阅录音引擎三条流。
  ///
  /// 状态基线取订阅当下的相位（status 流是纯广播、不重放当前值）：
  /// 否则装配后用户「开始监听」的首个事件被「首个事件=启动恢复，不动
  /// 窗口」语义吞掉，HUD 永不出现（windowing 轨道真机踩过的坑）。
  Future<void> init() async {
    if (!_isMacOS) {
      EchoLog.debug(EchoTag.window, '非 macOS，不启动 HUD 守护');
      return;
    }
    EchoLog.info(EchoTag.window, 'HUD 守护初始化（相位基线=${recorder.current.phase.name}）');
    // 命令 handler 只能设在自己的窗口上（主窗 engine = 主窗 controller）。
    final main = await _mainWindowProvider();
    await main.setWindowMethodHandler((call) async {
      switch (call.method) {
        case HudWindowMethod.ready:
          EchoLog.info(EchoTag.hud, 'HUD engine 就绪握手，补推全量快照');
          await _pushSnapshot();
        case HudWindowMethod.finishSegment:
          EchoLog.info(EchoTag.hud, 'HUD 命令：结束本段');
          await recorder.finishSegment();
        case HudWindowMethod.restoreMain:
          EchoLog.info(EchoTag.hud, 'HUD 命令：打开主窗口');
          await onRestoreMain();
        case HudWindowMethod.log:
          if (call.arguments is Map) {
            EchoLog.recordExternalMap(Map<String, Object?>.from(call.arguments as Map));
          }
        case HudWindowMethod.error:
          final data = (call.arguments as Map?)?.cast<String, Object?>() ?? const {};
          final error = data['error']?.toString() ?? 'HUD 未捕获异常';
          EchoLog.error(
            EchoTag.hud,
            'HUD engine 未捕获异常',
            error,
            StackTrace.fromString(data['stack']?.toString() ?? ''),
          );
          unawaited(
            CrashCapture.current?.capture(
                  error,
                  StackTrace.fromString(data['stack']?.toString() ?? ''),
                  errorType: data['type']?.toString() ?? 'HudError',
                ) ??
                Future<void>.value(),
          );
        default:
          EchoLog.warning(EchoTag.hud, 'HUD 未识别命令：${call.method}');
      }
      return null;
    });
    _lastPhase = recorder.current.phase;
    // 启动恢复监听的竞态补口（2026-11-24 真机走查实测）：恢复的
    // startListening 可能早于本 init 生效，基线已是 listening/paused——
    // 之后不会再有 stopped→listening 转移，HUD 永不浮出（用户得手动
    // 停→启一次）。基线非 stopped 时主动补一次 show，让「重启后自动
    // 恢复监听」也直接带上小窗；若恢复失败（相位仍 stopped）不显示。
    if (_lastPhase != RecorderPhase.stopped) {
      await _show(recorder.current);
    }
    _statusSub = recorder.status.listen((status) => unawaited(_onStatus(status)));
    // 电平 / 转写是纯广播流，订阅一次随窗存在；子窗未创建时推送是
    // 空操作（电平约 10 Hz，转写只在录音中产生，开销可忽略）。
    _levelSub = recorder.levels.listen((level) {
      unawaited(_tryPush(HudWindowMethod.level, level));
    });
    _transcriptSub = recorder.liveTranscript.listen((utterances) {
      unawaited(_tryPush(HudWindowMethod.transcript, encodeLiveUtterances(utterances)));
    });
    EchoLog.debug(EchoTag.window, 'HUD 守护接线完成');
  }

  /// 尽力而为推送：create 返回 ≠ 子窗 engine 通道就绪（早期推送会抛
  /// CHANNEL_UNREGISTERED），推送失败不致命——HUD 就绪握手（ready）后
  /// 主窗会补推全量快照。
  Future<void> _tryPush(String method, Object? payload) async {
    final hud = _hud;
    if (hud == null) {
      return;
    }
    try {
      await hud.invokeMethod<dynamic>(method, payload);
    } on Exception catch (error) {
      // 电平（约 10Hz）/ 字幕推送失败不逐次打日志，避免刷屏；
      // 其余低频推送失败留一条（握手后会补推全量快照）。
      if (method != HudWindowMethod.level && method != HudWindowMethod.transcript) {
        EchoLog.warning(EchoTag.window, 'HUD 推送 $method 失败（子窗未就绪，握手后补推）：$error');
      }
    }
  }

  Future<void> _onStatus(RecorderStatus status) async {
    final transition = hudWindowTransitionFor(_lastPhase, status.phase);
    EchoLog.debug(
      EchoTag.hud,
      '录音相位 ${_lastPhase?.name ?? '未知'} → ${status.phase.name}（$transition）',
    );
    _lastPhase = status.phase;
    switch (transition) {
      case HudWindowTransition.show:
        await _show(status);
      case HudWindowTransition.hide:
        await _hide();
      case HudWindowTransition.none:
        await _tryPush(HudWindowMethod.status, encodeRecorderStatus(status));
    }
  }

  /// 首次进入监听：创建 HUD 子窗（hiddenAtLaunch=true——原生回调在
  /// orderFront 后才配透明样式，先隐藏杜绝一帧带标题栏的闪烁）→ 推
  /// 快照 → show。此后不再创建，只复用（见类注释 #484）。
  Future<void> _show(RecorderStatus status) async {
    if (_hud != null) {
      EchoLog.debug(EchoTag.window, 'HUD 小窗复用显示');
      await _hud!.show();
      await _tryPush(HudWindowMethod.status, encodeRecorderStatus(status));
      return;
    }
    EchoLog.info(EchoTag.window, '创建 HUD 小窗（相位=${status.phase.name}）');
    final hud = await _createHudWindow(
      WindowConfiguration(
        arguments: '$kHudWindowArgumentPrefix${_themeVariant.name}',
        hiddenAtLaunch: true,
      ),
    );
    _hud = hud;
    await hud.show();
    // 快照可能赶在 HUD handler 建立前被丢——HUD 就绪握手（ready）后
    // 会再要一次全量，这里先尽力推。
    await _tryPush(HudWindowMethod.status, encodeRecorderStatus(status));
    EchoLog.info(EchoTag.window, 'HUD 小窗已打开');
  }

  Future<void> _hide() async {
    final hud = _hud;
    if (hud == null) {
      return;
    }
    await hud.hide();
    EchoLog.info(EchoTag.window, 'HUD 小窗已隐藏');
  }

  /// HUD engine 就绪握手后的全量快照：状态 + 主色调。
  Future<void> _pushSnapshot() async {
    if (_hud == null) {
      EchoLog.debug(EchoTag.hud, 'HUD 握手补推跳过：子窗尚未创建');
      return;
    }
    EchoLog.debug(EchoTag.hud, 'HUD 握手补推快照（${recorder.current.phase.name}）');
    await _tryPush(HudWindowMethod.status, encodeRecorderStatus(recorder.current));
    await _tryPush(HudWindowMethod.theme, _themeVariant.name);
  }

  /// 释放订阅（子窗不销毁：随进程退出由系统回收）。
  Future<void> dispose() async {
    EchoLog.debug(EchoTag.window, 'HUD 守护释放');
    await _statusSub?.cancel();
    await _levelSub?.cancel();
    await _transcriptSub?.cancel();
    await _settingsSub?.cancel();
  }
}
