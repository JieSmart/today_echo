import Cocoa
import FlutterMacOS
import desktop_multi_window

class MainFlutterWindow: NSWindow {
  /// 窗口 frame 的 UserDefaults 自动保存名（窗口位置/尺寸记忆）。
  /// xib 中原本没有 frameAutosaveName，这里在代码侧补上，
  /// 使得用户调整过的窗口在下次启动时恢复。
  private static let frameAutosaveName = "MainFlutterWindow"

  /// 首次启动（无记忆 frame）时的默认内容尺寸。
  /// 宽度 1024 ≥ 840 宽屏断点（见 lib/ui/widgets/page_layout.dart
  /// 的 desktopWindowContentWidth / desktopWindowContentHeight，两处需保持一致）。
  private static let defaultContentSize = NSSize(width: 1024, height: 700)

  /// 允许缩小的最小内容尺寸（可缩小到手机版式）。
  private static let minContentSize = NSSize(width: 520, height: 480)

  /// HUD 独立小窗的内容尺寸（主窗收起方案 300×250 的延续；加高到 380
  /// 给滚动实时转写区约 11 行空间，见 live_hud.dart）。
  private static let hudContentSize = NSSize(width: 300, height: 380)

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // NSWindow.minSize 是「窗口 frame」尺寸，包含标题栏 chrome 高度，
    // 而我们约束的是「内容」最小尺寸，所以要把标题栏高度加回去。
    // 标题栏高度按当前 frame 与其内容区之差计算（标准标题栏约 28pt）。
    let chromeHeight = self.frame.height - self.contentRect(forFrameRect: self.frame).height
    self.minSize = NSSize(
      width: Self.minContentSize.width,
      height: Self.minContentSize.height + chromeHeight)

    // 设置 frameAutosaveName 时，若 UserDefaults 里已有保存过的 frame，
    // AppKit 会自动恢复它。据此判断是否「首次启动」：
    // 有记忆 → 尊重恢复的窗口位置/尺寸；无记忆 → 应用默认 1024×700。
    self.setFrameAutosaveName(Self.frameAutosaveName)
    let hasSavedFrame =
      UserDefaults.standard.string(forKey: "NSWindow Frame \(Self.frameAutosaveName)") != nil
    if !hasSavedFrame {
      self.setContentSize(Self.defaultContentSize)
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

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
      RegisterGeneratedPlugins(registry: controller)
      guard let window = controller.view.window else { return }
      window.styleMask = .borderless
      window.isOpaque = false
      window.backgroundColor = .clear
      window.hasShadow = false
      window.level = .floating
      // 视图透明：Flutter 3.7.0 起 FlutterViewController.backgroundColor
      // 默认黑色（macos_window_utils 同款处理），必须清掉——窗口层的
      // clear 压不住它，透明场景像素会被烤成不透明黑。
      controller.backgroundColor = .clear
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
      let channel = FlutterMethodChannel(
        name: "today_echo/hud_window",
        binaryMessenger: controller.engine.binaryMessenger)
      channel.setMethodCallHandler { [weak window] call, result in
        switch call.method {
        case "startDrag":
          if let event = NSApp.currentEvent {
            window?.performDrag(with: event)
          }
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    super.awakeFromNib()
  }
}
