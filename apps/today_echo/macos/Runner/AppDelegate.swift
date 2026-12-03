import Cocoa
import FlutterMacOS
import os

/// Dart 日志与原生事件共用的统一日志出口。
///
/// 走 macOS 的 unified logging（Console.app / `log show` 可查），同时把
/// **全部** Flutter 行与原生生命周期事件追加到 `logs/native.log`：文件
/// 日志供崩溃报告读取现场，系统日志供用户在「控制台」里看到启动与退出
/// 链路。隐私级别固定 `.public`——调用方沿用 `echoLog` 的脱敏约定，日志
/// 内容不含密钥、token 与转写正文。
enum NativeLog {
  static let logger = Logger(subsystem: "cn.jiedev.todayEcho", category: "app")

  /// 单文件上限 4MB，超过后轮转到 `native.log.1`（覆盖旧文件）。
  private static let maxBytes: UInt64 = 4 * 1024 * 1024

  /// 文件句柄与写入锁：persistent handle，避免每行 open/close。
  /// Dart 日志与原生生命周期日志可能并发，时间戳/轮转/追加都在锁内。
  private static let lock = NSLock()
  private static var logFile: String?
  private static var handle: FileHandle?
  private static let timestampFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
    return formatter
  }()

  /// 注册 `logs/native.log`；父目录不存在时先创建，并写一行环境快照。
  /// 失败静默，不影响 App（日志是尽力而为）。
  static func setLogFile(_ path: String) {
    let url = URL(fileURLWithPath: path)
    try? FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)

    lock.lock()
    handle?.closeFile()
    handle = nil
    logFile = path
    handle = openLocked(path)
    lock.unlock()

    writeEnvironmentSnapshot()
  }

  static func write(_ line: String) {
    logger.log("\(line, privacy: .public)")

    lock.lock()
    defer { lock.unlock() }
    guard let path = logFile else { return }
    rotateIfNeededLocked(path)
    if handle == nil {
      handle = openLocked(path)
    }
    guard let handle else { return }

    // 一行文件格式：本地时间戳 + pid + 线程名/编号 + 原始行。原始行自带
    // `HH:mm:ss.SSS`，保留即可，不再叠加第二层时间戳。
    let prefix = "\(timestampFormatter.string(from: Date())) [pid \(getpid()) \(threadLabel())] "
    let payload =
      line
      .split(separator: "\n", omittingEmptySubsequences: false)
      .map { prefix + $0 }
      .joined(separator: "\n") + "\n"
    guard let data = payload.data(using: .utf8) else { return }
    do {
      try handle.write(contentsOf: data)
    } catch {
      // 磁盘满 / 权限 / 文件被占用：关闭句柄，下一行再尝试重新打开。
      try? handle.close()
      self.handle = nil
    }
  }

  /// 打开（必要时创建）并定位到文件尾；失败返回 nil。
  private static func openLocked(_ path: String) -> FileHandle? {
    let fm = FileManager.default
    if !fm.fileExists(atPath: path) {
      guard fm.createFile(atPath: path, contents: nil) else { return nil }
    }
    do {
      let opened = try FileHandle(forWritingTo: URL(fileURLWithPath: path))
      try opened.seekToEnd()
      return opened
    } catch {
      return nil
    }
  }

  /// 文件超过 4MB：关句柄 → 旧文件覆盖成 `.1` → 重新打开新文件。
  private static func rotateIfNeededLocked(_ path: String) {
    guard
      let attrs = try? FileManager.default.attributesOfItem(atPath: path),
      let size = attrs[.size] as? NSNumber,
      size.uint64Value > maxBytes
    else { return }

    handle?.closeFile()
    handle = nil
    let old = path + ".1"
    try? FileManager.default.removeItem(atPath: old)
    try? FileManager.default.moveItem(atPath: path, toPath: old)
    handle = openLocked(path)
  }

  /// 当前可用内存（free + inactive + speculative 页）；取不到返回 nil。
  ///
  /// macOS 没有 iOS 的 `os_proc_available_memory()`，改用 Mach VM 统计。
  private static func availableMemoryBytes() -> UInt64? {
    var stats = vm_statistics64_data_t()
    var count = mach_msg_type_number_t(
      MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &stats) { pointer in
      pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
      }
    }
    guard result == KERN_SUCCESS else { return nil }
    let pageSize = UInt64(sysconf(_SC_PAGESIZE))
    let pages =
      UInt64(stats.free_count) + UInt64(stats.inactive_count) + UInt64(stats.speculative_count)
    return pages * pageSize
  }

  /// 线程标签：`tid 0x… main` / `tid 0x… worker`。
  private static func threadLabel() -> String {
    var tid: UInt64 = 0
    var name = Thread.current.name ?? ""
    if name.isEmpty {
      name = Thread.isMainThread ? "main" : "worker"
    }
    guard pthread_threadid_np(nil, &tid) == 0 else { return "tid - \(name)" }
    return "tid 0x\(String(tid, radix: 16)) \(name)"
  }

  /// 一行完整环境快照：版本、系统、架构、进程、沙盒、路径与内存。
  private static func writeEnvironmentSnapshot() {
    let bundle = Bundle.main
    let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "未知"
    let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "未知"
    let info = ProcessInfo.processInfo
    let path = logFile ?? "-"
    let dataRoot =
      logFile.map {
        URL(fileURLWithPath: $0).deletingLastPathComponent().deletingLastPathComponent().path
      } ?? "-"
    let sandbox =
      info.environment["APP_SANDBOX_CONTAINER_ID"] != nil
      || NSHomeDirectory().contains("/Library/Containers/")
    let physical = ByteCountFormatter.string(
      fromByteCount: Int64(info.physicalMemory), countStyle: .memory)
    let available =
      availableMemoryBytes().map {
        ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .memory)
      } ?? "未知"

    #if arch(arm64)
      let arch = "arm64"
    #elseif arch(x86_64)
      let arch = "x86_64"
    #else
      let arch = "unknown"
    #endif

    write(
      "[native] 环境快照 app=\(version) build=\(build) macOS=\(info.operatingSystemVersionString) "
        + "arch=\(arch) pid=\(getpid()) process=\(info.processName) sandbox=\(sandbox) "
        + "dataRoot=\(dataRoot) logFile=\(path) physicalMemory=\(physical) "
        + "availableMemory=\(available)")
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
  NativeLog.write("[native] atexit")
  RunMarkerBridge.clear()
}

@main
class AppDelegate: FlutterAppDelegate {
  /// 阻止 macOS 在无窗口/空闲时把常驻录音进程当“可回收”进程收走。
  /// 这是系统层面的静默终止，Dart 和信号处理器都收不到，外部表现就是
  /// “过一会儿自己退出”，也不会留下 .ips。
  private var activityToken: NSObjectProtocol?
  private var heartbeatTimer: DispatchSourceTimer?

  /// 原生崩溃信号处理器要尽早安装：目录只在启动时创建一次，之后任何
  /// SIGABRT/SIGSEGV 等都会先落盘再 re-raise（不改变系统默认退出行为）。
  ///
  /// 目录显式用 `NSHomeDirectory()` 拼，而不是依赖 C handler 里的
  /// `getenv("HOME")`：沙盒容器下两者通常一致，但 Swift 侧拿到的是
  /// AppKit 口径的家目录，也与 Dart `EchoPaths.resolve()` 的 `$HOME`
  /// 一致。装完立即记录实际路径，用户在 `log show` 里能直接核对。
  override func applicationWillFinishLaunching(_ notification: Notification) {
    // Dart 的第一行日志（`应用启动`）要赶在数据根解析完成前落盘，
    // 先按默认数据根开文件；Dart 装配完成后会用真实路径再 set 一次。
    let defaultLog = URL(fileURLWithPath: NSHomeDirectory())
      .appendingPathComponent(".today_echo")
      .appendingPathComponent("logs")
      .appendingPathComponent("native.log")
      .path
    NativeLog.setLogFile(defaultLog)
    NativeLog.write("[native] applicationWillFinishLaunching")
    // 常驻菜单栏 app 不能被 macOS 当作“无窗口空闲进程”静默终止。
    ProcessInfo.processInfo.disableSuddenTermination()
    activityToken = ProcessInfo.processInfo.beginActivity(
      options: [
        .userInitiatedAllowingIdleSystemSleep,
        .suddenTerminationDisabled,
        .automaticTerminationDisabled,
      ],
      reason: "今日回响常驻监听，退出必须走托盘菜单"
    )
    NativeLog.write(
      "[native] process activity token started (sudden/automatic termination disabled)")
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

  override func applicationDidFinishLaunching(_ notification: Notification) {
    NativeLog.write("[native] applicationDidFinishLaunching")
    startHeartbeat()
    super.applicationDidFinishLaunching(notification)
  }

  /// 每 60 秒落一行心跳：进程如果被系统静默收走，日志会停在最后一次
  /// 心跳，能直接区分“Dart/原生崩溃”和“系统终止”。
  private func startHeartbeat() {
    guard heartbeatTimer == nil else { return }
    NativeLog.write("[native] heartbeat timer started")
    let timer = DispatchSource.makeTimerSource(queue: .main)
    timer.schedule(deadline: .now() + 60, repeating: 60)
    timer.setEventHandler {
      let rss = ProcessInfo.processInfo.physicalMemory
      NativeLog.write("[native] heartbeat pid=\(getpid()) physicalMemory=\(rss)")
    }
    timer.resume()
    heartbeatTimer = timer
  }

  override func applicationWillTerminate(_ notification: Notification) {
    NativeLog.write("[native] applicationWillTerminate")
    heartbeatTimer?.cancel()
    heartbeatTimer = nil
    if let token = activityToken {
      ProcessInfo.processInfo.endActivity(token)
      activityToken = nil
      NativeLog.write("[native] process activity token ended")
    }
    RunMarkerBridge.clear()
    super.applicationWillTerminate(notification)
  }

  /// 系统/其他 app 请求退出时先留一行，区分正常退出和进程被直接收走。
  override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    NativeLog.write("[native] applicationShouldTerminate requested")
    return .terminateNow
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
