import Cocoa
import FlutterMacOS

/// 原生日志转发桥：不再写文件，也不再使用 os.Logger / NSLog / unified logging。
///
/// 原生事件在 Dart 引擎就绪前进入内存队列；Dart 通过 `today_echo/native_log`
/// 的 `attach` 通知就绪后，逐条 `invokeMethod("log")` 转发给 Dart EchoLog，
/// 由 Talker 统一落 `logs/app.log` 与控制台。等级由 `setLogLevel` 下发：
/// 0 verbose / 1 debug / 2 info / 3 warning / 4 error / 5 critical。
enum NativeLogBridge {
  private static let lock = NSLock()
  private static var minLevel = 2
  private static var channel: FlutterMethodChannel?
  private static var pending: [(level: Int, tag: String, message: String)] = []
  private static let maxPending = 500

  static func attach(_ channel: FlutterMethodChannel) {
    lock.lock()
    self.channel = channel
    lock.unlock()
    // 不能在 attach 的通道回调里同步回推 log：Dart→原生的 attach 尚未
    // result，此时 native→Dart 的首次 invokeMethod 会丢（真机实证：早期
    // 缓冲与环境快照全部丢失）。下一拍主线程再 flush。
    DispatchQueue.main.async {
      flushPending()
      writeEnvironmentSnapshot()
      write(1, "原生", "native_log attached")
    }
  }

  private static func flushPending() {
    lock.lock()
    let queued = pending
    pending.removeAll()
    lock.unlock()
    for item in queued {
      send(item.level, item.tag, item.message)
    }
  }

  static func setMinLevel(_ level: Int) {
    lock.lock()
    minLevel = level
    lock.unlock()
  }

  static func write(_ level: Int, _ tag: String, _ message: String) {
    lock.lock()
    guard level >= minLevel else {
      lock.unlock()
      return
    }
    let current = channel
    if current == nil {
      if pending.count >= maxPending { pending.removeFirst() }
      pending.append((level, tag, message))
    }
    lock.unlock()
    if current != nil {
      send(level, tag, message)
    }
  }

  private static func send(_ level: Int, _ tag: String, _ message: String) {
    guard Thread.isMainThread else {
      DispatchQueue.main.async { send(level, tag, message) }
      return
    }
    channel?.invokeMethod(
      "log", arguments: ["level": level, "tag": tag, "message": message])
  }

  /// 一行环境快照（Dart 侧另有数据根/日志路径信息）。
  private static func writeEnvironmentSnapshot() {
    let info = ProcessInfo.processInfo
    let version =
      Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "未知"
    let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "未知"
    let sandbox =
      info.environment["APP_SANDBOX_CONTAINER_ID"] != nil
      || NSHomeDirectory().contains("/Library/Containers/")
    let physical = ByteCountFormatter.string(
      fromByteCount: Int64(info.physicalMemory), countStyle: .memory)
    #if arch(arm64)
      let arch = "arm64"
    #elseif arch(x86_64)
      let arch = "x86_64"
    #else
      let arch = "unknown"
    #endif
    write(
      2, "原生",
      "环境快照 app=\(version) build=\(build) macOS=\(info.operatingSystemVersionString) "
        + "arch=\(arch) pid=\(getpid()) process=\(info.processName) sandbox=\(sandbox) "
        + "physicalMemory=\(physical)")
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
      NativeLogBridge.write(1, "原生", "run marker clear: no registered path")
      return
    }
    markerPath = nil
    do {
      try FileManager.default.removeItem(atPath: path)
      NativeLogBridge.write(
        1, "原生", "run marker removed: \((path as NSString).lastPathComponent)")
    } catch {
      NativeLogBridge.write(
        3, "原生",
        "run marker removal failed: \((path as NSString).lastPathComponent): \(error)")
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
  NativeLogBridge.write(1, "原生", "atexit")
  RunMarkerBridge.clear()
}

@main
class AppDelegate: FlutterAppDelegate {
  /// 阻止 macOS 在无窗口/空闲时把常驻录音进程当“可回收”进程收走。
  /// 这是系统层面的静默终止，Dart 和信号处理器都收不到，外部表现就是
  /// “过一会儿自己退出”，也不会留下 .ips。
  private var activityToken: NSObjectProtocol?
  private var heartbeatTimer: DispatchSourceTimer?

  /// 原生崩溃信号处理器要尽早安装：之后任何 SIGABRT/SIGSEGV 等都会先落
  /// 崩溃 JSON 再 re-raise（不改变系统默认退出行为）。
  override func applicationWillFinishLaunching(_ notification: Notification) {
    NativeLogBridge.write(2, "原生", "applicationWillFinishLaunching")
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
    NativeLogBridge.write(1, "原生", "process activity token started")
    RunMarkerBridge.installAtExitHandler()
    let crashDirectory = URL(fileURLWithPath: NSHomeDirectory())
      .appendingPathComponent(".today_echo")
      .appendingPathComponent("crashes")
      .appendingPathComponent("native")
      .path
    echo_set_native_crash_dir(crashDirectory)
    echo_install_native_crash_handlers()
    NativeLogBridge.write(
      2, "原生",
      "crash handlers installed (dir=\((crashDirectory as NSString).lastPathComponent))")
    super.applicationWillFinishLaunching(notification)
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    NativeLogBridge.write(2, "原生", "applicationDidFinishLaunching")
    startHeartbeat()
    super.applicationDidFinishLaunching(notification)
  }

  override func applicationDidBecomeActive(_ notification: Notification) {
    NativeLogBridge.write(1, "原生", "applicationDidBecomeActive")
    super.applicationDidBecomeActive(notification)
  }

  override func applicationWillResignActive(_ notification: Notification) {
    NativeLogBridge.write(1, "原生", "applicationWillResignActive")
    super.applicationWillResignActive(notification)
  }

  /// 每 60 秒一条心跳（debug 级）：进程如果被系统静默收走，日志会停在
  /// 最后一次心跳，能直接区分“Dart/原生崩溃”和“系统终止”。
  private func startHeartbeat() {
    guard heartbeatTimer == nil else { return }
    NativeLogBridge.write(1, "原生", "heartbeat timer started")
    let timer = DispatchSource.makeTimerSource(queue: .main)
    timer.schedule(deadline: .now() + 60, repeating: 60)
    timer.setEventHandler {
      let rss = ProcessInfo.processInfo.physicalMemory
      NativeLogBridge.write(1, "原生", "heartbeat pid=\(getpid()) physicalMemory=\(rss)")
    }
    timer.resume()
    heartbeatTimer = timer
  }

  override func applicationWillTerminate(_ notification: Notification) {
    NativeLogBridge.write(2, "原生", "applicationWillTerminate")
    heartbeatTimer?.cancel()
    heartbeatTimer = nil
    if let token = activityToken {
      ProcessInfo.processInfo.endActivity(token)
      activityToken = nil
      NativeLogBridge.write(1, "原生", "process activity token ended")
    }
    RunMarkerBridge.clear()
    super.applicationWillTerminate(notification)
  }

  /// 系统/其他 app 请求退出时先留一行，区分正常退出和进程被直接收走。
  override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    NativeLogBridge.write(1, "原生", "applicationShouldTerminate requested")
    return .terminateNow
  }

  // 关窗不退程序：主窗关闭由 Flutter 侧拦截为「隐藏 + 藏 Dock 图标」
  // 驻留菜单栏（HideOnCloseWindowKeeper）。此兜底保证即使拦截链路
  // 失效、窗口被真关闭，进程也不随末窗终止——常驻录音 app 退出必须
  // 只走托盘菜单「退出」。
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    NativeLogBridge.write(1, "原生", "last window closed, keep process alive")
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    NativeLogBridge.write(1, "原生", "applicationSupportsSecureRestorableState queried")
    return true
  }
}
