import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  /// 原生崩溃信号处理器要尽早安装：目录只在启动时创建一次，之后任何
  /// SIGABRT/SIGSEGV 等都会先落盘再 re-raise（不改变系统默认退出行为）。
  override func applicationWillFinishLaunching(_ notification: Notification) {
    echo_install_native_crash_handlers()
    super.applicationWillFinishLaunching(notification)
  }

  // 关窗不退程序：主窗关闭由 Flutter 侧拦截为「隐藏 + 藏 Dock 图标」
  // 驻留菜单栏（HideOnCloseWindowKeeper）。此兜底保证即使拦截链路
  // 失效、窗口被真关闭，进程也不随末窗终止——常驻录音 app 退出必须
  // 只走托盘菜单「退出」。
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
