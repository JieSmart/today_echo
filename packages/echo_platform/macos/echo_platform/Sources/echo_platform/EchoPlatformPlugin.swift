/// echo_platform 原生插件（macOS）：MethodChannel 桥接层。
///
/// 能力：
/// - 阻止系统空闲休眠：`IOPMAssertionCreateWithName(
///   kIOPMAssertionTypePreventUserIdleSystemSleep)`，允许屏幕熄灭；
///   引擎 detach（应用退出）时自动释放；
/// - 开机自启动：`SMAppService.mainApp`（macOS 13+，低于 13 返回 unsupported）。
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

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "cn.jiedev.echo_platform",
      binaryMessenger: registrar.messenger
    )
    let instance = EchoPlatformPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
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
}
