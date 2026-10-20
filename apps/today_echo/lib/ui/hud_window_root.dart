/// windowing 模式的窗口树根：主窗 + HUD 独立小窗。
///
/// 官方实验性 windowing API（flutter/flutter#30701，main channel +
/// `flutter config --enable-windowing`）下，主窗与 HUD 都是
/// `WindowController`（regular 独立窗口），挂在 `WindowManager` 的
/// `WindowRegistry` 里共享 Riverpod 状态。
///
/// **本文件只在 main SDK（windowing 特性开启）下可编译**——stable 3.47 的
/// `_window.dart` 类名不同（RegularWindowController）且特性关闭。stable
/// 路径不加载本文件（见 run_app.dart 的 windowing_gate 分流与
/// hud_window_transition.dart 的纯函数拆分）。
///
/// ## 结构（真机踩坑后的正确形态，勿改回）
/// - 多窗口必须经 `WindowManager` + `WindowRegistry`（Stack 混多 View 的
///   RenderObject 会断言「找不到渲染树根」）；主窗走 initialWindows，
///   HUD 动态 register/unregister。
/// - **注册 HUD 的 context 必须在某个窗口内容之内**（registry scope 在
///   WindowManager 内部）：从窗口树根的 context 调
///   `WindowRegistry.maybeOf` 会静默得到 null——HUD 原生窗已建（有标题）
///   但 Flutter 内容从不挂载，呈现纯黑窗。这就是 [_HudCoordinator] 存在
///   的原因：它包在主窗 builder 里，负责订阅录音状态并注册/注销 HUD。
///
/// ## 已知限制（用户拍板接受，务必保留备注）
/// - **不能置顶**：windowing API 无 alwaysOnTop，HUD 会被其他应用盖住；
///   也不支持透明 / 精确 setPosition（regular 窗位置由系统摆放）。
/// - **satellite 未实现**：macOS 上 `SatelliteWindowController` 抛
///   UnimplementedError，HUD 用 regular 窗口替代（丢失「跟随主窗」语义）。
/// - **HUD 去系统边框后的取舍**（2026-10-16，FFI 改 styleMask，见
///   [_stripHudSystemChrome]）：无系统红叉（关闭走「停止监听」，状态回
///   stopped 自动销毁窗）、不可拖边缩放（固定 300×250）。Borderless 本
///   无标题栏可拖，2026-10-16 用户要求整窗可拖（推翻早先「不可拖动」
///   的取舍），已经 FFI `performWindowDragWithEvent:`（派发 AppKit 主
///   线程，见 [_HudChrome.startWindowDrag]）实现。
/// - **API 实验性**：`_window.dart` 官方声明 patch 版本级破坏变更，升级
///   main SDK 后此文件可能需要适配（类名已从 RegularWindowController →
///   WindowController 改过一次）。
// ignore_for_file: invalid_use_of_internal_member, implementation_imports
library;

import 'dart:async';
import 'dart:ffi' as ffi;

import 'package:echo_core/echo_core.dart';
import 'package:echo_platform/echo_platform.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:flutter/src/widgets/_window.dart';
import 'package:flutter/src/widgets/_window_macos.dart'
    show BaseWindowControllerMacOS;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'theme/theme.dart';
import 'hud/hud_window_transition.dart';
import 'hud/live_hud.dart';
import 'providers/providers.dart';

/// 主窗内容尺寸：对齐旧 MainFlutterWindow 的 1024×700（≥840 双栏断点）。
const _mainWindowSize = Size(1024, 700);

/// 主窗最小内容尺寸（可缩到手机版式；对齐旧 minContentSize）。
const _mainWindowConstraints = BoxConstraints(minWidth: 520, minHeight: 480);

/// HUD 窗口内容尺寸（原主窗收起方案 300×250 的延续）。
const _hudWindowSize = Size(300, 250);

/// 把 HUD 的 NSWindow 去掉系统装饰（标题栏 + 边框）：windowing API 未暴露
/// 窗口样式，engine 原生侧给 regular 窗硬编码 Titled|Closable|Miniaturizable；
/// 官方 escape hatch 是 [BaseWindowControllerMacOS.windowHandle]——直接给出
/// NSWindow 指针（注释允许使用者自改、自担副作用）。必须在第一帧显示前
/// 调用（构造即建窗、onFirstFrame 才显示），无闪烁。
///
/// 返回去边框后的 NSWindow 指针，供整窗拖动闭包使用；非 macOS 平台返回
/// 空指针（[ffi.nullptr]），拖动调用会静默兜底。
///
/// 取舍：Borderless 后无系统红叉、不可拖边缩放——HUD 固定 300×250，关闭
/// 走「停止监听」（状态回 stopped 自动销毁窗口）；移动靠整窗拖动（见
/// [_HudChrome.startWindowDrag]）。
ffi.Pointer<ffi.Void> _stripHudSystemChrome(WindowController hud) {
  if (hud is! BaseWindowControllerMacOS) {
    return ffi.nullptr; // windowing 目前仅 macOS；防御性兜底。
  }
  // BaseWindowControllerMacOS 与 WindowController 是平行接口（macOS 实现
  // 类同时实现两者），is! 不会触发类型提升，需显式 cast。
  final handle = (hud as BaseWindowControllerMacOS).windowHandle;
  _HudChrome.setStyleMaskBorderless(handle);
  _HudChrome.setContentSize(handle, _hudWindowSize);
  return handle;
}

/// macOS objc 运行时的最小 FFI 绑定（HUD 去边框 + 整窗拖动 + 主窗
/// 隐藏/恢复用，懒初始化）。
///
/// 选择子（selector）与类名字符串常驻不释放：选择子在进程内本身是缓存
/// 的，类名几十字节的有意驻留，同 [toNativeUtf8] 的既有取舍。
final class _HudChrome {
  _HudChrome._();

  static final ffi.DynamicLibrary _libobjc = ffi.DynamicLibrary.process();

  static final void Function(ffi.Pointer<ffi.Void>, ffi.Pointer<ffi.Void>, int)
  _setStyleMask = _libobjc
      .lookupFunction<
        ffi.Void Function(
          ffi.Pointer<ffi.Void>,
          ffi.Pointer<ffi.Void>,
          ffi.Uint64,
        ),
        void Function(ffi.Pointer<ffi.Void>, ffi.Pointer<ffi.Void>, int)
      >('objc_msgSend');

  /// 返回指针的 objc_msgSend：取 NSApp（[NSApplication sharedApplication]）
  /// 与其 currentEvent 用。
  static final ffi.Pointer<ffi.Void> Function(
    ffi.Pointer<ffi.Void>,
    ffi.Pointer<ffi.Void>,
  )
  _msgSendReturningPointer = _libobjc
      .lookupFunction<
        ffi.Pointer<ffi.Void> Function(
          ffi.Pointer<ffi.Void>,
          ffi.Pointer<ffi.Void>,
        ),
        ffi.Pointer<ffi.Void> Function(
          ffi.Pointer<ffi.Void>,
          ffi.Pointer<ffi.Void>,
        )
      >('objc_msgSend');

  /// performSelectorOnMainThread:withObject:waitUntilDone:——把选择子连同
  /// 实参派发到 AppKit 主线程执行。BOOL 形参按 Uint8 映射（arm64/x86_64
  /// 都走寄存器低位字节）。
  static final void Function(
    ffi.Pointer<ffi.Void>,
    ffi.Pointer<ffi.Void>,
    ffi.Pointer<ffi.Void>,
    ffi.Pointer<ffi.Void>,
    int,
  )
  _performOnMainThread = _libobjc
      .lookupFunction<
        ffi.Void Function(
          ffi.Pointer<ffi.Void>,
          ffi.Pointer<ffi.Void>,
          ffi.Pointer<ffi.Void>,
          ffi.Pointer<ffi.Void>,
          ffi.Uint8,
        ),
        void Function(
          ffi.Pointer<ffi.Void>,
          ffi.Pointer<ffi.Void>,
          ffi.Pointer<ffi.Void>,
          ffi.Pointer<ffi.Void>,
          int,
        )
      >('objc_msgSend');

  /// setContentSize:(NSSize{width,height})——arm64 的结构体按值传参走两个
  /// 浮点寄存器，可安全映射为两个 Double；x86_64 按值传参走栈，该映射不
  /// 成立，跳过（Intel 机上 HUD 比设计值高一个标题栏，可接受）。
  static final void Function(
    ffi.Pointer<ffi.Void>,
    ffi.Pointer<ffi.Void>,
    double,
    double,
  )?
  _setContentSize = ffi.Abi.current() == ffi.Abi.macosArm64
      ? _libobjc.lookupFunction<
          ffi.Void Function(
            ffi.Pointer<ffi.Void>,
            ffi.Pointer<ffi.Void>,
            ffi.Double,
            ffi.Double,
          ),
          void Function(
            ffi.Pointer<ffi.Void>,
            ffi.Pointer<ffi.Void>,
            double,
            double,
          )
        >('objc_msgSend')
      : null;

  static final ffi.Pointer<ffi.Void> Function(ffi.Pointer<Utf8>) _objcGetClass =
      _libobjc.lookupFunction<
        ffi.Pointer<ffi.Void> Function(ffi.Pointer<Utf8>),
        ffi.Pointer<ffi.Void> Function(ffi.Pointer<Utf8>)
      >('objc_getClass');

  /// 类名字符串常驻不释放，同选择子的取舍。
  static final ffi.Pointer<ffi.Void> _nsApplicationClass = _objcGetClass(
    'NSApplication'.toNativeUtf8(),
  );

  static final ffi.Pointer<ffi.Void> _setStyleMaskSel = _sel('setStyleMask:');
  static final ffi.Pointer<ffi.Void> _setContentSizeSel = _sel(
    'setContentSize:',
  );
  static final ffi.Pointer<ffi.Void> _sharedApplicationSel = _sel(
    'sharedApplication',
  );
  static final ffi.Pointer<ffi.Void> _currentEventSel = _sel('currentEvent');
  static final ffi.Pointer<ffi.Void> _performWindowDragSel = _sel(
    'performWindowDragWithEvent:',
  );
  static final ffi.Pointer<ffi.Void> _orderOutSel = _sel('orderOut:');
  static final ffi.Pointer<ffi.Void> _makeKeyAndOrderFrontSel = _sel(
    'makeKeyAndOrderFront:',
  );
  static final ffi.Pointer<ffi.Void> _performSelectorOnMainThreadSel = _sel(
    'performSelectorOnMainThread:withObject:waitUntilDone:',
  );

  static ffi.Pointer<ffi.Void> _sel(String name) =>
      _libobjc.lookupFunction<
        ffi.Pointer<ffi.Void> Function(ffi.Pointer<Utf8>),
        ffi.Pointer<ffi.Void> Function(ffi.Pointer<Utf8>)
      >('sel_registerName')(name.toNativeUtf8());

  /// styleMask 改为 NSWindowStyleMaskBorderless(0)：去标题栏与系统边框。
  static void setStyleMaskBorderless(ffi.Pointer<ffi.Void> window) =>
      _setStyleMask(window, _setStyleMaskSel, 0);

  /// 内容尺寸拨回设计值：去标题栏后 frame 不变、内容区变高一个标题栏，
  /// 用 setContentSize: 把可视区域恢复成 [size]。
  static void setContentSize(ffi.Pointer<ffi.Void> window, Size size) =>
      _setContentSize?.call(
        window,
        _setContentSizeSel,
        size.width,
        size.height,
      );

  /// 整窗开始拖动（window_manager 插件 startDragging 的同款手法）：
  /// event = [NSApp currentEvent]——必须在拖动手势回调期间取，此刻即
  /// 鼠标按下序列的事件；再让 window 执行
  /// performWindowDragWithEvent:（进入系统模态跟踪循环，直到松手）。
  ///
  /// 为何必须派发主线程：Dart FFI 在 UI isolate 线程执行，不是 AppKit
  /// 主线程，而 performWindowDragWithEvent: 的模态跟踪循环只能在主线程
  /// 跑——直接 objc_msgSend 会卡死/崩溃。故经
  /// performSelectorOnMainThread:withObject:waitUntilDone: 把
  /// 「window 执行 performWindowDragWithEvent: 连同 event」派发到主线程
  /// （waitUntilDone:NO，不阻塞 UI isolate）。[window] 为空指针时静默
  /// 返回（非 macOS 平台的兜底路径）。
  static void startWindowDrag(ffi.Pointer<ffi.Void> window) {
    if (window == ffi.nullptr) {
      return; // windowing 目前仅 macOS；防御性兜底。
    }
    final app = _msgSendReturningPointer(
      _nsApplicationClass,
      _sharedApplicationSel,
    );
    final event = _msgSendReturningPointer(app, _currentEventSel);
    if (event == ffi.nullptr) {
      return; // 无进行中的鼠标事件：理论上拖动手势回调里不会发生，兜底。
    }
    _performOnMainThread(
      window,
      _performSelectorOnMainThreadSel,
      _performWindowDragSel,
      event,
      0,
    );
  }

  /// 隐藏窗口（orderOut:）：不销毁、不最小化——windowing API 无 hide，
  /// 这是「关窗驻留托盘」的隐藏半边。sender 形参传 nil，经主线程派发
  /// （同 [startWindowDrag] 的线程约束）。[window] 为空指针时静默兜底。
  static void orderOut(ffi.Pointer<ffi.Void> window) {
    if (window == ffi.nullptr) {
      return; // windowing 目前仅 macOS；防御性兜底。
    }
    _performOnMainThread(
      window,
      _performSelectorOnMainThreadSel,
      _orderOutSel,
      ffi.nullptr,
      0,
    );
  }

  /// 显示并聚焦窗口（makeKeyAndOrderFront:）：[orderOut] 后的恢复半边。
  /// 线程与空指针语义同 [orderOut]。
  static void makeKeyAndOrderFront(ffi.Pointer<ffi.Void> window) {
    if (window == ffi.nullptr) {
      return; // windowing 目前仅 macOS；防御性兜底。
    }
    _performOnMainThread(
      window,
      _performSelectorOnMainThreadSel,
      _makeKeyAndOrderFrontSel,
      ffi.nullptr,
      0,
    );
  }
}

/// windowing 模式根组件：创建主窗并交给 [WindowManager] 挂载；
/// `child` 是原 app 树（ProviderScope 内的 TodayEchoApp），
/// 被 [_HudCoordinator] 包住（见文件头的结构说明）。
final class EchoWindowingRoot extends StatefulWidget {
  const EchoWindowingRoot({super.key, required this.child});

  final Widget child;

  @override
  State<EchoWindowingRoot> createState() => _EchoWindowingRootState();
}

final class _EchoWindowingRootState extends State<EchoWindowingRoot> {
  late final WindowController _mainWindow;

  /// 当前主窗控制器的全局引用：托盘「打开主窗口」与 HUD 恢复按钮共用
  /// （windowing 无 windowManager.show，激活 = activate）。
  static WindowController? activeMainWindow;

  @override
  void initState() {
    super.initState();
    _mainWindow = WindowController(
      size: _mainWindowSize,
      constraints: _mainWindowConstraints,
      title: '今日回响',
      delegate: EchoMainWindowDelegate(onCloseRequested: _closeToMenuBar),
    );
    activeMainWindow = _mainWindow;
  }

  /// 用户点主窗红色关闭：隐藏窗口 + 从 Dock 撤出（accessory），进程、
  /// 录音引擎与菜单栏托盘照常运行——「关窗驻留托盘」形态。恢复走
  /// [activateMainWindow]（托盘「打开主窗口」/ HUD 恢复按钮）。
  Future<void> _closeToMenuBar() async {
    _HudChrome.orderOut(_mainWindowHandle);
    await EchoPlatform.setDockVisible(false);
    echoLog('窗口', '主窗已关闭，驻留菜单栏（录音与托盘继续）');
  }

  /// 主窗的 NSWindow 指针；非 macOS 平台（windowing 目前不存在）返回
  /// 空指针，FFI 调用会静默兜底。
  ffi.Pointer<ffi.Void> get _mainWindowHandle => switch (_mainWindow) {
    BaseWindowControllerMacOS mac => mac.windowHandle,
    _ => ffi.nullptr,
  };

  @override
  void dispose() {
    activeMainWindow = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WindowManager(
      initialWindows: [
        WindowEntry(
          controller: _mainWindow,
          builder: (_) => _HudCoordinator(child: widget.child),
        ),
      ],
    );
  }
}

/// HUD 协调器：包在主窗内容里（registry scope 之内），订阅录音状态，
/// stopped ↔ 非 stopped 时注册/注销 HUD 窗口（状态机见
/// hud_window_transition.dart）。
final class _HudCoordinator extends ConsumerStatefulWidget {
  const _HudCoordinator({required this.child});

  final Widget child;

  @override
  ConsumerState<_HudCoordinator> createState() => _HudCoordinatorState();
}

final class _HudCoordinatorState extends ConsumerState<_HudCoordinator> {
  WindowController? _hudWindow;
  WindowEntry? _hudEntry;
  WindowRegistry? _registry;
  StreamSubscription<RecorderStatus>? _statusSubscription;
  RecorderPhase? _lastPhase;

  @override
  void initState() {
    super.initState();
    // 基线取订阅当下的相位（status 流是纯广播、不重放当前值）：否则用户
    // 主动「开始监听」时收到的第一个事件就是 listening，会被
    // hudWindowTransitionFor 的「首个事件=启动恢复，不动窗口」语义吞掉，
    // HUD 永不出现。真机踩过（2026-10-15）。
    _lastPhase = ref.read(recorderControllerProvider).current.phase;
    _statusSubscription = ref.read(recorderControllerProvider).status.listen((
      status,
    ) {
      final transition = hudWindowTransitionFor(_lastPhase, status.phase);
      _lastPhase = status.phase;
      switch (transition) {
        case HudWindowTransition.show:
          _showHud();
        case HudWindowTransition.hide:
          _hideHud();
        case HudWindowTransition.none:
          break;
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 在 build 外（状态流回调）注册也要拿 registry：在此缓存。
    // 本组件的 context 在主窗内容内，scope 一定找得到。
    _registry = WindowRegistry.maybeOf(context);
    assert(_registry != null, 'HUD 协调器必须在 WindowManager 之下');
  }

  void _showHud() {
    if (_hudWindow != null) {
      return;
    }
    final hud = WindowController(
      size: _hudWindowSize,
      // 标题不带状态：windowing API 无运行时改题能力，写死「录制」会在收段
      // 回到监听后一直误导（Mission Control / 窗口菜单里可见）。
      title: '今日回响',
      delegate: _HudWindowDelegate(
        // 用户点 HUD 红色关闭：窗口已销毁，同步注销 + 清状态（停止录音
        // 路径的 _hideHud 先清了 _hudWindow，这里天然去重）。
        onDestroyed: () {
          if (!mounted || _hudWindow == null) {
            return;
          }
          final entry = _hudEntry;
          _hudEntry = null;
          if (entry != null) {
            _registry?.unregister(entry);
          }
          setState(() => _hudWindow = null);
        },
      ),
    );
    // 去系统装饰：必须在 activate / 第一帧之前（构造即建窗、尚未显示）。
    // 返回的 handle 供整窗拖动闭包用（Borderless 无标题栏，拖动靠手势 +
    // FFI performWindowDragWithEvent:）。
    final hudHandle = _stripHudSystemChrome(hud);
    hud.activate();
    final entry = WindowEntry(
      controller: hud,
      builder: (_) => HudWindowContent(
        onStartDrag: () => _HudChrome.startWindowDrag(hudHandle),
      ),
    );
    _hudEntry = entry;
    _registry?.register(entry);
    setState(() => _hudWindow = hud);
    echoLog('窗口', 'HUD 小窗已打开');
  }

  void _hideHud() {
    final hud = _hudWindow;
    if (hud == null) {
      return;
    }
    final entry = _hudEntry;
    _hudEntry = null;
    _hudWindow = null;
    if (entry != null) {
      _registry?.unregister(entry);
    }
    // 先清状态再 destroy：onWindowDestroyed 回调据此去重。
    if (mounted) {
      setState(() {});
    }
    hud.destroy();
    echoLog('窗口', 'HUD 小窗已关闭');
  }

  @override
  void dispose() {
    _statusSubscription?.cancel();
    final entry = _hudEntry;
    _hudEntry = null;
    if (entry != null) {
      _registry?.unregister(entry);
    }
    _hudWindow?.destroy();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 激活（并恢复隐藏/最小化的）主窗：托盘与 HUD 的「打开主窗口」共用。
/// 公开给 main.dart 注入 bootstrap（windowing 模式下替代 windowManager.show）。
///
/// 恢复半边：先把 Dock 图标切回常规形态（accessory → regular，附带激活
/// 应用），再 makeKeyAndOrderFront 把 [EchoMainWindowDelegate] 隐藏掉的
/// 窗口显示出来。
Future<void> activateMainWindow() async {
  final window = _EchoWindowingRootState.activeMainWindow;
  if (window == null) {
    return;
  }
  await EchoPlatform.setDockVisible(true);
  if (window case BaseWindowControllerMacOS mac) {
    _HudChrome.makeKeyAndOrderFront(mac.windowHandle);
  }
  window
    ..setMinimized(false)
    ..activate();
}

/// 主窗生命周期代理：拦截「点关闭」——不销毁窗口（录音、托盘还在），
/// 交给 [onCloseRequested] 隐藏驻留菜单栏（orderOut + 撤出 Dock，
/// 2026-10-20 推翻早先「最小化到 Dock」的 v1 取舍，见
/// docs/CONTRIBUTING.md「多窗口备注」）。
final class EchoMainWindowDelegate extends WindowControllerDelegate {
  EchoMainWindowDelegate({required this.onCloseRequested});

  final Future<void> Function() onCloseRequested;

  @override
  void onWindowCloseRequested(WindowController controller) {
    onCloseRequested();
  }
}

/// HUD 窗生命周期代理：销毁后回调（用户红叉 / 主动 destroy 共用）。
final class _HudWindowDelegate extends WindowControllerDelegate {
  _HudWindowDelegate({required this.onDestroyed});

  final void Function() onDestroyed;

  @override
  void onWindowDestroyed() => onDestroyed();
}

/// HUD 窗内容：兄弟窗口不继承主窗 context，自带最小 MaterialApp 壳
/// （暗色「灯下誊写」纸面；ProviderScope 在 runWidget 根之上，仍然共享）。
final class HudWindowContent extends ConsumerWidget {
  const HudWindowContent({super.key, required this.onStartDrag});

  /// 整窗拖动起手回调：Borderless 后无标题栏可拖，LiveHud 的 pan 手势
  /// 触发 FFI performWindowDragWithEvent:（见 [_HudChrome.startWindowDrag]）。
  final VoidCallback onStartDrag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // HUD 与主窗共享同一份设置 → 主色调变体保持一致；仍是永远暗色。
    final variant =
        ref.watch(settingsProvider).value?.themeVariant ?? AppThemeVariant.lamp;
    return MaterialApp(
      // HUD 永远暗色（DESIGN §4.2.1）：光给 themeMode 不够——MaterialApp 在
      // 没提供 dark 主题时会回落到亮色默认，必须显式给 EchoTheme.dark。
      theme: EchoTheme.dark(variant: variant),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: LiveHud(
          onRestoreMain: activateMainWindow,
          onStartDrag: onStartDrag,
        ),
      ),
    );
  }
}
