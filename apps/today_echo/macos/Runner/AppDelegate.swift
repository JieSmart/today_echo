import Cocoa
import FlutterMacOS
import os

/// Dart 日志与原生事件共用的统一日志出口。
///
/// 走 macOS 的 unified logging（Console.app / `log show` 可查），与
/// `logs/app.log` 并行：文件日志供崩溃报告读取现场，系统日志供用户在
/// 「控制台」里看到启动与退出链路。隐私级别固定 `.public`——调用方沿用
/// `echoLog` 的脱敏约定，日志内容不含密钥、token 与转写正文。
enum NativeLog {
  static let logger = Logger(subsystem: "cn.jiedev.todayEcho", category: "app")

  /// 文件 sink 的路径与写入锁。Dart 日志与原生生命周期日志可能并发，
  /// `write` 的时间戳格式化与追加写都在锁内完成。
  private static let lock = NSLock()
  private static var logFile: String?
  private static let timestampFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
    return formatter
  }()

  /// 注册 `logs/native.log`；父目录不存在时先创建。失败静默，不影响 App。
  static func setLogFile(_ path: String) {
    let url = URL(fileURLWithPath: path)
    try? FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    lock.lock()
    logFile = path
    lock.unlock()
  }

  static func write(_ line: String) {
    logger.log("\(line, privacy: .public)")

    // `native.log` 只收原生事件，避免把高频 Dart 日志在主线程同步落盘；
    // Dart 日志仍由 `logs/app.log` 负责，崩溃包两者都会带。
    guard line.hasPrefix("[native]") else { return }

    lock.lock()
    defer { lock.unlock() }
    guard let path = logFile else { return }
    let timestamp = timestampFormatter.string(from: Date())
    guard let data = "\(timestamp) \(line)\n".data(using: .utf8) else { return }
    do {
      if FileManager.default.fileExists(atPath: path) {
        let handle = try FileHandle(forWritingTo: URL(fileURLWithPath: path))
        defer { try? handle.close() }
        _ = try handle.seekToEnd()
        try handle.write(contentsOf: data)
      } else {
        try data.write(to: URL(fileURLWithPath: path), options: .atomic)
      }
    } catch {
      // 原生日志落盘是尽力而为：磁盘满 / 权限问题都不能影响 App。
    }
  }
}

/// 由 Dart 通过 `today_echo/native_log` 的 `setRunMarker` 传入的
/// `<dataRoot>/logs/run.json`。正常退出（含 Dart `exit(0)`）时删除，
/// 崩溃 / SIGKILL 时保留，下次启动据此提示「上次没有正常退出」。
enum RunMarkerBridge {
  private static var markerPath: String?
  private static var atExitInstalled = false

  static func setPath(_ path: String) {
    markerPath = path
  }

  /// 幂等：文件已经不存在时忽略。
  static func clear() {
    guard let path = markerPath else {
      NativeLog.write("[native] run marker clear: no registered path")
      return
    }
    markerPath = nil
    do {
      try FileManager.default.removeItem(atPath: path)
      NativeLog.write("[native] run marker removed at \(path)")
    } catch {
      NativeLog.write("[native] run marker removal failed at \(path): \(error)")
    }
  }

  /// `exit(0)` 不会走 `applicationWillTerminate`，用 atexit 兜底删除。
  static func installAtExitHandler() {
    guard !atExitInstalled else { return }
    atExitInstalled = true
    atexit(clearRunMarkerAtExit)
  }
}

private func clearRunMarkerAtExit() {
  RunMarkerBridge.clear()
}

@main
class AppDelegate: FlutterAppDelegate {
  /// 原生崩溃信号处理器要尽早安装：目录只在启动时创建一次，之后任何
  /// SIGABRT/SIGSEGV 等都会先落盘再 re-raise（不改变系统默认退出行为）。
  ///
  /// 目录显式用 `NSHomeDirectory()` 拼，而不是依赖 C handler 里的
  /// `getenv("HOME")`：沙盒容器下两者通常一致，但 Swift 侧拿到的是
  /// AppKit 口径的家目录，也与 Dart `EchoPaths.resolve()` 的 `$HOME`
  /// 一致。装完立即记录实际路径，用户在 `log show` 里能直接核对。
  override func applicationWillFinishLaunching(_ notification: Notification) {
    NativeLog.write("[native] applicationWillFinishLaunching")
    RunMarkerBridge.installAtExitHandler()
    let crashDirectory = URL(fileURLWithPath: NSHomeDirectory())
      .appendingPathComponent(".today_echo")
      .appendingPathComponent("crashes")
      .appendingPathComponent("native")
      .path
    echo_set_native_crash_dir(crashDirectory)
    echo_install_native_crash_handlers()
    NativeLog.write("[native] crash handlers installed at \(crashDirectory)")
    super.applicationWillFinishLaunching(notification)
  }

  override func applicationWillTerminate(_ notification: Notification) {
    NativeLog.write("[native] applicationWillTerminate")
    RunMarkerBridge.clear()
    super.applicationWillTerminate(notification)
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
