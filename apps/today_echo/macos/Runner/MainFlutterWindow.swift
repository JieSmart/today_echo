import Cocoa
import FlutterMacOS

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

    super.awakeFromNib()
  }
}
