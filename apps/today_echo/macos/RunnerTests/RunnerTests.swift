import Cocoa
import FlutterMacOS
import XCTest

/// 原生崩溃落盘的端到端测试。
///
/// 信号 handler 会终止进程，不能在 XCTest 进程里直接 raise；这里在测试
/// 运行时用 clang 把 `NativeCrashReporter.c` + 一个一次性 main 编成独立
/// helper，用临时 HOME 启动 helper 并让它 `raise(SIGSEGV)`，再检查 helper
/// 写出的 JSON。这样跑的是生产 C 代码，不是复刻的假处理器。
final class RunnerTests: XCTestCase {

  func testNativeCrashReporterWritesContractJSON() throws {
    let fm = FileManager.default
    let temp = fm.temporaryDirectory.appendingPathComponent("today_echo_native_crash_\(UUID().uuidString)")
    try fm.createDirectory(at: temp, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: temp) }

    // `#filePath` = <repo>/macos/RunnerTests/RunnerTests.swift
    let testDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    let runnerDir = testDir.deletingLastPathComponent().appendingPathComponent("Runner")
    let reporter = runnerDir.appendingPathComponent("NativeCrashReporter.c")
    let headerDir = runnerDir.path
    XCTAssertTrue(fm.fileExists(atPath: reporter.path), "缺少生产源文件 \(reporter.path)")

    let mainSource = temp.appendingPathComponent("crash_helper_main.c")
    try """
    #include "NativeCrashReporter.h"
    #include <signal.h>
    int main(void) {
      echo_install_native_crash_handlers();
      raise(SIGSEGV);
      return 0;
    }
    """.write(to: mainSource, atomically: true, encoding: .utf8)

    let helper = temp.appendingPathComponent("crash_helper")
    let compile = Process()
    compile.executableURL = URL(fileURLWithPath: "/usr/bin/clang")
    compile.arguments = [
      "-I", headerDir,
      reporter.path,
      mainSource.path,
      "-o", helper.path,
    ]
    let compileError = Pipe()
    compile.standardError = compileError
    try compile.run()
    compile.waitUntilExit()
    if compile.terminationStatus != 0 {
      let message = String(data: compileError.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
      XCTFail("clang 编译崩溃 helper 失败：\(message)")
      return
    }

    let run = Process()
    run.executableURL = helper
    run.environment = ["HOME": temp.path, "PATH": "/usr/bin:/bin"]
    try run.run()
    run.waitUntilExit()
    XCTAssertEqual(run.terminationReason, .uncaughtSignal, "helper 应被 SIGSEGV 终止，而不是正常退出")
    XCTAssertEqual(run.terminationStatus, SIGSEGV, "helper 应以 SIGSEGV 退出")

    let crashDir = temp.appendingPathComponent(".today_echo/crashes/native")
    let files = try fm.contentsOfDirectory(atPath: crashDir.path)
      .filter { $0.hasPrefix("native-") && $0.hasSuffix(".json") }
    XCTAssertEqual(files.count, 1, "handler 应写出恰好一份崩溃 JSON")
    guard let name = files.first else { return }

    let namePattern = try NSRegularExpression(pattern: "^native-\\d+-\\d+\\.json$")
    let fullRange = NSRange(location: 0, length: (name as NSString).length)
    XCTAssertNotNil(namePattern.firstMatch(in: name, range: fullRange),
                    "文件名必须是 native-<毫秒>-<pid>.json，实际 \(name)")

    let data = try Data(contentsOf: crashDir.appendingPathComponent(name))
    let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    XCTAssertEqual(json["source"] as? String, "macos-signal")
    XCTAssertEqual(json["signalName"] as? String, "SIGSEGV")
    XCTAssertEqual((json["signal"] as? NSNumber)?.intValue, Int(SIGSEGV))
    XCTAssertEqual((json["pid"] as? NSNumber)?.intValue, Int(run.processIdentifier))
    XCTAssertNotNil(json["timestamp"] as? NSNumber)
    XCTAssertFalse((json["executable"] as? String ?? "").isEmpty)
    let backtrace = try XCTUnwrap(json["backtrace"] as? String)
    XCTAssertFalse(backtrace.isEmpty, "backtrace 不能为空")
    XCTAssertTrue(backtrace.contains("0x"), "backtrace 应包含栈地址")
  }
}
