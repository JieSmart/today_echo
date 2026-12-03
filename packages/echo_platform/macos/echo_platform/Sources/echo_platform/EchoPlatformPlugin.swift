/// echo_platform 原生插件（macOS）：MethodChannel 桥接层。
///
/// 能力：
/// - 阻止系统空闲休眠：`IOPMAssertionCreateWithName(
///   kIOPMAssertionTypePreventUserIdleSystemSleep)`，允许屏幕熄灭；
///   引擎 detach（应用退出）时自动释放；
/// - 开机自启动：`SMAppService.mainApp`（macOS 13+，低于 13 返回 unsupported）；
/// - Dock 图标可见性：`NSApp.setActivationPolicy`（accessory ↔ regular，
///   关窗驻留托盘用；恢复可见时附带 activate）。
///
/// channel 名：`cn.jiedev.echo_platform`。
import Cocoa
import FlutterMacOS
import IOKit
import IOKit.pwr_mgt
import ServiceManagement

public class EchoPlatformPlugin: NSObject, FlutterPlugin {
  /// 当前持有的休眠断言 id；nil 表示未持有。
  private var assertionID: IOPMAssertionID?

  /// 平台通道：原生事件经它转发给 Dart EchoLog（不再用 NSLog）。
  private var channel: FlutterMethodChannel?

  /// 已调用过 startAccessingSecurityScopedResource 的路径（进程存活期内不
  /// stop，也绝不重复 start——同一 URL 二次 start 会失败）。
  private var accessedScopePaths = Set<String>()

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "cn.jiedev.echo_platform",
      binaryMessenger: registrar.messenger
    )
    let instance = EchoPlatformPlugin()
    instance.channel = channel
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  /// 平台事件转发给 Dart（等级 0 verbose … 5 critical）。
  private func log(_ level: Int, _ message: String) {
    channel?.invokeMethod("log", arguments: ["level": level, "tag": "平台", "message": message])
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "acquireSleepAssertion":
      acquireSleepAssertion(call, result)
    case "releaseSleepAssertion":
      releaseAssertion()
      result(nil)
    case "isSleepAssertionActive":
      result(assertionID != nil)
    case "setLaunchAtLogin":
      setLaunchAtLogin(call, result)
    case "isLaunchAtLogin":
      isLaunchAtLogin(result)
    case "setDockVisible":
      setDockVisible(call, result)
    case "saveSecurityBookmark":
      saveSecurityBookmark(call, result)
    case "resolveSecurityBookmark":
      resolveSecurityBookmark(call, result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// 引擎销毁（应用退出）时释放断言，避免残留到进程之外。
  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    releaseAssertion()
  }

  // MARK: - 休眠断言

  private func acquireSleepAssertion(
    _ call: FlutterMethodCall, _ result: @escaping FlutterResult
  ) {
    guard let args = call.arguments as? [String: Any],
      let reason = args["reason"] as? String,
      !reason.isEmpty
    else {
      result(
        FlutterError(
          code: "invalid_arguments",
          message: "acquireSleepAssertion 需要非空 String 参数 reason",
          details: call.arguments as? String
        ))
      return
    }
    // 已持有时不重复创建，保持幂等。
    if assertionID != nil {
      result(nil)
      return
    }
    var newID: IOPMAssertionID = 0
    let status = IOPMAssertionCreateWithName(
      kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
      IOPMAssertionLevel(kIOPMAssertionLevelOn),
      reason as CFString,
      &newID
    )
    guard status == kIOReturnSuccess else {
      result(
        FlutterError(
          code: "power_assertion_failed",
          message: "IOPMAssertionCreateWithName 创建失败",
          details: "IOReturn: \(status)"
        ))
      return
    }
    assertionID = newID
    result(nil)
  }

  private func releaseAssertion() {
    guard let id = assertionID else { return }
    IOPMAssertionRelease(id)
    assertionID = nil
  }

  // MARK: - 开机自启动（SMAppService，macOS 13+）

  private func setLaunchAtLogin(
    _ call: FlutterMethodCall, _ result: @escaping FlutterResult
  ) {
    guard #available(macOS 13.0, *) else {
      result(
        FlutterError(
          code: "unsupported",
          message: "setLaunchAtLogin 需要 macOS 13 及以上",
          details: nil
        ))
      return
    }
    guard let args = call.arguments as? [String: Any],
      let enable = args["enable"] as? Bool
    else {
      result(
        FlutterError(
          code: "invalid_arguments",
          message: "setLaunchAtLogin 需要 Bool 参数 enable",
          details: call.arguments as? String
        ))
      return
    }
    do {
      if enable {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      result(nil)
    } catch {
      result(
        FlutterError(
          code: "launch_at_login_failed",
          message: error.localizedDescription,
          details: "\(error)"
        ))
    }
  }

  private func isLaunchAtLogin(_ result: @escaping FlutterResult) {
    guard #available(macOS 13.0, *) else {
      result(
        FlutterError(
          code: "unsupported",
          message: "isLaunchAtLogin 需要 macOS 13 及以上",
          details: nil
        ))
      return
    }
    result(SMAppService.mainApp.status == .enabled)
  }

  // MARK: - Dock 图标可见性（关窗驻留托盘用）

  private func setDockVisible(
    _ call: FlutterMethodCall, _ result: @escaping FlutterResult
  ) {
    guard let args = call.arguments as? [String: Any],
      let visible = args["visible"] as? Bool
    else {
      result(
        FlutterError(
          code: "invalid_arguments",
          message: "setDockVisible 需要 Bool 参数 visible",
          details: call.arguments as? String
        ))
      return
    }
    // channel 回调在主线程执行，可安全操作 NSApp。
    NSApp.setActivationPolicy(visible ? .regular : .accessory)
    if visible {
      // 从 accessory 切回 regular 后系统不会自动聚焦本应用，
      // 需显式激活（托盘「打开主窗口」路径依赖此行为）。
      NSApp.activate(ignoringOtherApps: true)
    }
    result(nil)
  }

  // MARK: - 安全作用域 bookmark（沙盒下访问用户自选目录）

  /// 为路径创建 bookmarkData 并以 base64 返回；失败返回 nil（非沙盒 /
  /// 权限不足等都不致命，Dart 侧按无 bookmark 降级）。
  private func saveSecurityBookmark(
    _ call: FlutterMethodCall, _ result: @escaping FlutterResult
  ) {
    guard let args = call.arguments as? [String: Any],
      let path = args["path"] as? String
    else {
      result(
        FlutterError(
          code: "invalid_arguments",
          message: "saveSecurityBookmark 需要 String 参数 path",
          details: call.arguments as? String
        ))
      return
    }
    let url = URL(fileURLWithPath: path, isDirectory: true)
    do {
      let data = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
      result(data.base64EncodedString())
    } catch {
      // 非沙盒下偶发不支持 withSecurityScope：退一步试普通 bookmark（无沙盒
      // 本就不需要 scope 授权，解析端 startAccessing 也允许失败）。
      do {
        let data = try url.bookmarkData()
        result(data.base64EncodedString())
      } catch {
        log(3, "saveSecurityBookmark 失败（非致命）: \(error)")
        result(nil)
      }
    }
  }

  /// 解析 bookmark 并 startAccessingSecurityScopedResource（进程存活期内
  /// 不 stop）；成功返回解析出的路径，失败返回 nil。
  private func resolveSecurityBookmark(
    _ call: FlutterMethodCall, _ result: @escaping FlutterResult
  ) {
    guard let args = call.arguments as? [String: Any],
      let base64 = args["bookmark"] as? String,
      let data = Data(base64Encoded: base64)
    else {
      result(
        FlutterError(
          code: "invalid_arguments",
          message: "resolveSecurityBookmark 需要 String(base64) 参数 bookmark",
          details: call.arguments as? String
        ))
      return
    }
    var isStale = false
    guard let url = try? URL(
      resolvingBookmarkData: data,
      options: .withSecurityScope,
      relativeTo: nil,
      bookmarkDataIsStale: &isStale
    ) else {
      log(3, "resolveSecurityBookmark 解析失败（非致命）")
      result(nil)
      return
    }
    let path = url.path
    // 同一路径只 start 一次；失败也放行（非沙盒下 start 返回 false 属正常，
    // 目录本就可访问）。
    if !accessedScopePaths.contains(path) {
      if url.startAccessingSecurityScopedResource() {
        accessedScopePaths.insert(path)
      }
    }
    result(path)
  }
}
