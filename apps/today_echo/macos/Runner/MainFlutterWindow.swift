import Cocoa
import FlutterMacOS
import desktop_multi_window

class MainFlutterWindow: NSWindow {
  /// 窗口 frame 的 UserDefaults 自动保存名（窗口位置/尺寸记忆）。
  /// xib 中原本没有 frameAutosaveName，这里在代码侧补上，
  /// 使得用户调整过的窗口在下次启动时恢复。
  private static let frameAutosaveName = "MainFlutterWindow"

  /// 首次启动（无记忆 frame）时的默认内容尺寸。
  /// 宽度 1536 ≥ 840 宽屏断点（见 lib/ui/widgets/page_layout.dart
  /// 的 desktopWindowContentWidth / desktopWindowContentHeight，两处需保持一致）。
  private static let defaultContentSize = NSSize(width: 1536, height: 1050)

  /// 上一版默认内容尺寸（1024×700）。仅用于把「从未手动调整过窗口」的老用户
  /// 的记忆 frame 一次性迁到新默认——用户自己调过尺寸的 frame 不动。
  private static let legacyDefaultContentSize = NSSize(width: 1024, height: 700)

  /// 记忆 frame 尺寸与旧默认比对的容差（pt）。
  private static let legacyFrameTolerance: CGFloat = 4

  /// 允许缩小的最小内容尺寸（可缩小到手机版式）。
  private static let minContentSize = NSSize(width: 520, height: 480)

  /// HUD 独立小窗的内容尺寸（用户 2026-11-25 拍板 270×270；转写区随
  /// 窗高收缩，见 live_hud.dart）。
  private static let hudContentSize = NSSize(width: 270, height: 270)

  /// Dart 日志 / 运行标记通道。必须由窗口持有，方法通道注册后若被释放，
  /// Dart 侧的 `write` 会退化成 MissingPluginException。
  private var nativeLogChannel: FlutterMethodChannel?

  override func becomeKey() {
    NativeLogBridge.write(1, "原生", "main window becomeKey")
    super.becomeKey()
  }

  override func resignKey() {
    NativeLogBridge.write(1, "原生", "main window resignKey")
    super.resignKey()
  }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    installNativeLogChannel(for: flutterViewController)
    NativeLogBridge.write(2, "原生", "MainFlutterWindow awakeFromNib")

    // NSWindow.minSize 是「窗口 frame」尺寸，包含标题栏 chrome 高度，
    // 而我们约束的是「内容」最小尺寸，所以要把标题栏高度加回去。
    // 标题栏高度按当前 frame 与其内容区之差计算（标准标题栏约 28pt）。
    let chromeHeight = self.frame.height - self.contentRect(forFrameRect: self.frame).height
    self.minSize = NSSize(
      width: Self.minContentSize.width,
      height: Self.minContentSize.height + chromeHeight)
    NativeLogBridge.write(
      1, "原生",
      "main window minSize=\(Int(self.minSize.width))x\(Int(self.minSize.height)) chrome=\(Int(chromeHeight))")

    // 设置 frameAutosaveName 时，若 UserDefaults 里已有保存过的 frame，
    // AppKit 会自动恢复它。据此判断是否「首次启动」：
    // 有记忆 → 尊重恢复的窗口位置/尺寸；无记忆 → 应用默认 1536×1050。
    self.setFrameAutosaveName(Self.frameAutosaveName)
    let frameKey = "NSWindow Frame \(Self.frameAutosaveName)"
    if let savedFrame = UserDefaults.standard.string(forKey: frameKey) {
      NativeLogBridge.write(1, "原生", "main window restoring saved frame")
      // 一次性迁移：旧默认 1024×700（±4pt 容差，外框口径换算见方法注释）
      // → 新默认 1536×1050。用户自己调整过尺寸的 frame（不在容差内）原样
      // 保留，只迁旧默认；命中后对当前窗口立即生效（无需重启）。
      Self.migrateLegacyFrame(savedFrame, forKey: frameKey, of: self)
    } else {
      NativeLogBridge.write(1, "原生", "main window using default content size")
      self.setContentSize(Self.defaultContentSize)
    }

    RegisterGeneratedPlugins(registry: flutterViewController)
    NativeLogBridge.write(1, "原生", "main engine plugins registered")

    // ------------------------------------------------------------------
    // HUD 独立小窗（desktop_multi_window）。
    //
    // 每个子窗是同进程里的独立 Flutter engine，必须在这里为它注册插件，
    // 否则子窗内所有插件通道抛 MissingPluginException。回调时机在窗口
    // orderFront 之后（hiddenAtLaunch=true 时随即 setIsVisible(false)，
    // 不会真的绘制），样式在此一次配齐：
    //
    // - borderless + isOpaque=NO + backgroundColor=clear：去系统边框且
    //   窗口透明（desktop_multi_window 的 Dart 侧 setTransparentColor
    //   到不了子窗 NSWindow，上游 issue #458——在原生回调里直接改 NSWindow
    //   绕过；引擎自身 popup/tooltip 窗同配方，embedder 视图层透明成立）。
    // - level=floating：HUD 置顶（windowing 轨道给不了的能力）。
    // - canJoinAllSpaces + fullScreenAuxiliary：全屏应用之上仍可见。
    // - 整窗拖动：Flutter 手势（pan 起手）经 startDrag 通道驱动
    //   performDrag（见下）——不用 isMovableByWindowBackground，见下文
    //   的手势竞技场说明。
    //
    // 本 app 只会创建一种子窗（HUD），故不按参数分流、一律按 HUD 配置。
    // ------------------------------------------------------------------
    FlutterMultiWindowPlugin.setOnWindowCreatedCallback { controller in
      NativeLogBridge.write(1, "原生", "HUD window create callback")
      RegisterGeneratedPlugins(registry: controller)
      guard let window = controller.view.window else {
        NativeLogBridge.write(3, "原生", "HUD window create failed: controller has no NSWindow")
        return
      }
      NativeLogBridge.write(1, "原生", "HUD window created")
      // 子窗的显示/隐藏由 Dart 侧 show/hide 驱动；AppKit 没有公开的
      // order-on/off 通知，用遮挡状态变化旁听可见性（show 后 .visible
      // 置位，hide/orderOut 后清位），只记日志、不改变窗口行为。
      NotificationCenter.default.addObserver(
        forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main
      ) { _ in
        let visible = window.occlusionState.contains(.visible)
        NativeLogBridge.write(1, "原生", "HUD window \(visible ? "shown" : "hidden")")
      }
      window.styleMask = .borderless
      window.isOpaque = false
      window.backgroundColor = .clear
      window.hasShadow = false
      window.level = .floating
      // 视图透明：Flutter 3.7.0 起 FlutterViewController.backgroundColor
      // 默认黑色（macos_window_utils 同款处理），必须清掉——窗口层的
      // clear 压不住它，透明场景像素会被烤成不透明黑。
      controller.backgroundColor = .clear
      // 额外保险（2026-11-24 排查「矩形背景」时补，macos_window_utils
      // 同款）：FlutterView 是 layer-backed，layer 背景默认黑
      // （FlutterView.mm init 里 setBackgroundColor:blackColor），再显式
      // 清一遍，防引擎版本行为差异；窗口层 + controller 两处 clear 已是
      // 官方头文件给出的透明配方，此处不改变语义。
      controller.view.wantsLayer = true
      controller.view.layer?.backgroundColor = NSColor.clear.cgColor
      // 真玻璃试点（2026-11-25 用户拍板）：Flutter 自绘 Metal 纹理没有
      // backdrop 采样通道（LiquidGlassHost 只能采 Flutter 场景内的内容，
      // 透明窗采不到桌面壁纸——M3 结论），而 Electron vibrancy 的真玻璃
      // 是系统合成器做的。HUD 子窗原生完全可控，故在 Flutter view 底下垫
      // 一层 NSVisualEffectView：behindWindow 材质由系统实时采样窗口背后
      // 的桌面/其它窗口并模糊调色，Flutter 只画内容 + 轻纱 + 描边。圆角与
      // Dart 侧 AppCorner.md（16）对齐，材质自身裁圆角；HUD 永远暗色，
      // 窗口 appearance 锁 darkAqua 防材质跟系统亮色走。
      window.appearance = NSAppearance(named: .darkAqua)
      let glass = NSVisualEffectView(
        frame: NSRect(origin: .zero, size: Self.hudContentSize))
      glass.autoresizingMask = [.width, .height]
      glass.blendingMode = .behindWindow
      glass.material = .hudWindow
      glass.state = .active
      glass.wantsLayer = true
      glass.layer?.cornerRadius = 16
      glass.layer?.masksToBounds = true
      window.contentView?.addSubview(glass, positioned: .below, relativeTo: controller.view)
      window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
      window.setContentSize(Self.hudContentSize)
      // 注意：不开 isMovableByWindowBackground——AppKit 原生拖动会在
      // Flutter pan 达到 touch slop 前接管鼠标事件，松手时 tap 胜出会
      // 误触「恢复主窗」。整窗拖动只走手势 → startDrag 通道（见下），
      // 语义与手势竞技场的 tap/pan 裁决配套（LiveHud.onPanStart）。
      window.identifier = NSUserInterfaceItemIdentifier("today_echo_hud")
      // 默认摆到主屏右上角（录音指示的常见位置）；整窗可拖，用户自行归位。
      if let screen = window.screen ?? NSScreen.main {
        let visible = screen.visibleFrame
        window.setFrameOrigin(
          NSPoint(
            x: visible.maxX - Self.hudContentSize.width - 24,
            y: visible.maxY - Self.hudContentSize.height - 24))
      }

      // 拖动通道：HUD 的 Flutter pan 手势起手时调 startDrag，此处已在
      // 主线程（platform channel handler 跑在主线程），NSApp.currentEvent
      // 即进行中的鼠标事件——performWindowDrag 与 window_manager 的
      // startDragging 同款手法（模态跟踪循环只能在主线程跑）。
      NativeLogBridge.write(
        1, "原生", "HUD window configured (borderless/transparent/floating/glass 270x270)")
      let channel = FlutterMethodChannel(
        name: "today_echo/hud_window",
        binaryMessenger: controller.engine.binaryMessenger)
      channel.setMethodCallHandler { [weak window] call, result in
        switch call.method {
        case "startDrag":
          NativeLogBridge.write(1, "原生", "hud channel startDrag")
          if let event = NSApp.currentEvent {
            window?.performDrag(with: event)
          } else {
            NativeLogBridge.write(3, "原生", "hud startDrag skipped: no current event")
          }
          result(nil)
        case "setAlwaysOnTop":
          // HUD 右上角 pin 开关（DESIGN §4.10 HUD）：true = 浮在普通窗
          // 之上（floating，默认）/ false = 普通层，其余窗口配置不动。
          let pinned = call.arguments as? Bool ?? true
          window?.level = pinned ? .floating : .normal
          NativeLogBridge.write(1, "原生", "hud setAlwaysOnTop=\(pinned)")
          result(nil)
        default:
          NativeLogBridge.write(3, "原生", "hud channel unimplemented: \(call.method)")
          result(FlutterMethodNotImplemented)
        }
      }
    }

    NativeLogBridge.write(1, "原生", "MainFlutterWindow setup complete")
    super.awakeFromNib()
  }

  /// 主引擎的日志桥 / 运行标记通道。
  ///
  /// - `attach`：Dart 就绪，原生把启动早期缓冲的日志刷给 Dart；
  /// - `setLogLevel`：下发等级（0 verbose … 5 critical）；
  /// - `setRunMarker` / `clearRunMarker`：记录异常退出 marker 路径，供
  ///   `applicationWillTerminate` 与 `atexit` 正常退出时删除；
  /// - `setCrashDirectory`：把 C 信号处理器的落盘目录对齐到 Dart
  ///   `EchoPaths.nativeCrashes`（自定义数据根时也能被扫描器导入）。
  private func installNativeLogChannel(for controller: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "today_echo/native_log",
      binaryMessenger: controller.engine.binaryMessenger)
    channel.setMethodCallHandler { call, result in
      let arguments = call.arguments as? [String: Any]
      switch call.method {
      case "attach":
        NativeLogBridge.setMinLevel(arguments?["level"] as? Int ?? 2)
        NativeLogBridge.attach(channel)
        result(nil)
      case "setLogLevel":
        let level = arguments?["level"] as? Int ?? 2
        NativeLogBridge.setMinLevel(level)
        NativeLogBridge.write(1, "原生", "native_log level=\(level)")
        result(nil)
      case "setRunMarker":
        if let path = arguments?["path"] as? String, !path.isEmpty {
          RunMarkerBridge.setPath(path)
          NativeLogBridge.write(
            1, "原生", "run marker registered: \((path as NSString).lastPathComponent)")
        }
        result(nil)
      case "clearRunMarker":
        NativeLogBridge.write(1, "原生", "clearRunMarker requested")
        RunMarkerBridge.clear()
        result(nil)
      case "setCrashDirectory":
        if let path = arguments?["path"] as? String, !path.isEmpty {
          echo_set_native_crash_dir(path)
          NativeLogBridge.write(
            1, "原生", "crash directory updated: \((path as NSString).lastPathComponent)")
        }
        result(nil)
      default:
        NativeLogBridge.write(3, "原生", "native_log unimplemented: \(call.method)")
        result(FlutterMethodNotImplemented)
      }
    }
    self.nativeLogChannel = channel
  }

  /// 把记忆 frame 从旧默认尺寸一次性迁到新默认尺寸。
  ///
  /// **尺寸口径**：UserDefaults 里 "NSWindow Frame <name>" 的格式是
  /// "x y width height"（四个空格分隔的数字，AppKit 自动保存），存的是
  /// **外框 frame**（含标题栏 chrome 高度，标准标题栏约 28pt）；而
  /// legacyDefaultContentSize / defaultContentSize 是**内容尺寸**。所以：
  /// - 比对只看宽度（宽度不受 chrome 影响）+ 外框高度 ≈ 内容高 + chrome；
  /// - 命中后回写外框尺寸（高度要加回 chrome），并对当前窗口立即
  ///   setContentSize，让本次启动就生效（只改 UserDefaults 要重启才可见）。
  /// 解析失败（格式意外）不动，绝不因迁移逻辑把用户的窗口记忆弄丢。
  private static func migrateLegacyFrame(_ frame: String, forKey key: String, of window: NSWindow) {
    // AppKit 的 frame 字符串是 8 段："x y w h sx sy sw sh"（后 4 段是所在
    // 屏幕的 frame，真机实测 "612 214 1024 732 0 0 1920 1050"）。只取前 4
    // 段解析；回写时保留原字符串后 4 段，不丢屏幕信息。
    let parts = frame.split(separator: " ")
    guard parts.count == 8,
      let x = Double(parts[0]),
      let y = Double(parts[1]),
      let width = Double(parts[2]),
      let height = Double(parts[3])
    else {
      return
    }
    // chrome 高度用当前窗口现算（frame - 内容区），不写死 28。
    let chromeHeight = window.frame.height - window.contentRect(forFrameRect: window.frame).height
    // 宽度不受标题栏影响，直接比内容口径；外框高度 = 内容高 + chrome。
    let matchesLegacy =
      abs(width - legacyDefaultContentSize.width) <= legacyFrameTolerance
      && abs(height - (legacyDefaultContentSize.height + chromeHeight)) <= legacyFrameTolerance
    guard matchesLegacy else {
      return
    }
    NativeLogBridge.write(1, "原生", "main window legacy frame migration scheduled")
    // 不手动写 UserDefaults：awakeFromNib 时 setFrameAutosaveName 的恢复
    // 尚未完成、autosave 通道未激活，手动写入会被 AppKit 随后的恢复/回写
    // 覆盖（真机实证：写 1536 1082 后 1 秒内被旧值 1024 732 覆盖）。改为
    // 延迟到 runloop 下一拍再 setContentSize——此时恢复已完成，AppKit 的
    // frame autosave 会自动把新外框落盘，无需手写。
    // 目标内容尺寸按屏幕可见区钳制：外框高超过屏幕时 AppKit 的
    // constrainFrameRect 会把窗口压回屏幕高并贴底（真机实证：1920×1050
    // 外接屏上外框 1082 被钳到 1050、y 归 0），故先按 workArea 算出放得下
    // 的内容尺寸再设。
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
      let screen = window.screen ?? NSScreen.main
      let workHeight = screen?.visibleFrame.height ?? Self.defaultContentSize.height
      let fitHeight = max(
        Self.minContentSize.height,
        min(Self.defaultContentSize.height, workHeight - chromeHeight))
      let fitWidth = max(
        Self.minContentSize.width,
        min(Self.defaultContentSize.width, (screen?.visibleFrame.width ?? Self.defaultContentSize.width)))
      window.setContentSize(NSSize(width: fitWidth, height: fitHeight))
    }
  }
}
