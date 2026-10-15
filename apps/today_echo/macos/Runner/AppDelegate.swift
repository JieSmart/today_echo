/// macOS 壳：windowing 模式改造。
///
/// 官方实验性多窗口 API（flutter/flutter#30701）要求：
/// - 模板主窗（MainFlutterWindow + xib window 声明）必须移除，否则
///   `-[FlutterEngine enableMultiView]` 崩溃：
///   NSInternalInconsistencyException "Multiview can only be enabled before
///   adding any view controllers."
/// - 引擎改在 applicationDidFinishLaunching 手动启动（同官方
///   examples/multiple_windows 示例），主窗口由 Dart 侧 WindowController
///   自建（见 lib/run_app.dart）。
///
/// 注意：原 MainFlutterWindow 的窗口记忆（frameAutosaveName）与
/// 1024×700 默认 / 520×480 最小尺寸，改由 Dart 侧 WindowController 的
/// size/constraints 承担（该 API 无 frameAutosave 等价物，每次启动用
/// 固定初始尺寸——已知取舍）。
import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  var engine: FlutterEngine?

  override func applicationDidFinishLaunching(_ notification: Notification) {
    engine = FlutterEngine(name: "project", project: nil)
    // 旧 MainFlutterWindow.awakeFromNib 里的 RegisterGeneratedPlugins 随壳改造
    // 一并移除，这里必须补回：不注册则所有插件 MethodChannel 抛
    // MissingPluginException（通知/secure_storage/音频全废）。
    RegisterGeneratedPlugins(registry: engine!)
    engine?.run(withEntrypoint: nil)
  }
}
