# 应用层与 UI 层测试补齐报告（分支 `test/coverage-dsh`）

基线：`2b372f1`。本文件只记录 `apps/today_echo` 的测试补齐结果；`packages/*` 未改动。
新增用例 **51 个**，全量 `flutter test` 从 523 增至 **574 个，全部通过**。

## 运行环境说明

本次会话的文件沙箱不允许写 Flutter SDK 的 `bin/cache`，直接跑 `flutter` 会在
`update_engine_version.sh` 写 `engine.stamp.tmp` 时被拒绝。为真实执行而不是跳过，
使用同一 Flutter 3.50.1 SDK 的只读 overlay（`/tmp/echo_flutter_sdk`，仅 cache 元数据
可写），并把 `PUB_CACHE` 指向可写 overlay（`/tmp/echo_pub_cache`）。除 SDK/缓存路径外，
执行的就是验收里的 `dart format` / `dart analyze` / `flutter test`。

## 清单逐条状态

### P0-1 原生崩溃生产者契约 —— 做了；XCTest 运行受环境阻断
- [x] 真实产物 fixture：`test/fixtures/native/native-1796121808168-20066.json`，由本机
  编译 `NativeCrashReporter.c` 后 `raise(SIGSEGV)` 生成，只把 `executable` 脱敏。
- [x] `native_crash_scanner_test.dart` 新增用例：导入 fixture、断言 `NativeCrash` 字段、
  文件名 `^native-\d+-\d+\.json$`（无尾部 `-`）、成功导入后删除原文件。
- [x] 修复 `NativeCrashReporter.c` 文件名尾部多余 `-`（`native-<ms>-<pid>-.json` →
  `native-<ms>-<pid>.json`）。
- [x] `macos/RunnerTests/RunnerTests.swift` 新增 helper 子进程测试：运行时用 clang 编译
  `NativeCrashReporter.c` + 一次性 main，临时 `HOME` 下启动 helper `raise(SIGSEGV)`，
  断言 JSON 字段（source/timestamp/signal/signalName/pid/executable/backtrace）、信号名、
  pid、文件名格式。
- [x] 独立 C handler 验证（不依赖 XCTest）：clang 编译 → helper `raise(SIGABRT)` →
  Python 校验。输出：
  ```text
  helper_exit=134
  OK native-1796123862071-41682.json ['backtrace', 'executable', 'pid', 'signal', 'signalName', 'source', 'timestamp']
  ```
- [!] XCTest 未能在 DSH 沙箱内执行：`xcodebuild` 解析 Swift Package 时被嵌套沙箱拒绝
  `sandbox-exec: sandbox_apply: Operation not permitted`。这不是测试代码失败，也不是
  标记通过；请在普通终端执行：
  ```bash
  cd apps/today_echo
  xcodebuild test -workspace macos/Runner.xcworkspace -scheme Runner -destination 'platform=macOS'
  ```

### P0-2 Android 服务 isolate —— 做了
- [x] `android_task_handler.dart` 抽出 `EchoRecorderTaskConfig.fromCommand` 与可注入
  `TaskEngineBuilder` / `sendToMain` / `updateService`；生产默认路径不变。
- [x] `test/services/android_task_handler_test.dart`：start → reinit（改麦克风 / 术语表 /
  静音 / 磁盘阈值）→ finishSegment → stop → engineError → onDestroy；断言新配置进入
  真 `AutoRecorder.config` 与 `minFreeBytes`，reinit 释放旧 source/VAD，dispose 取消三条
  订阅，装配抛错回 `engineError + paused` 且不留半成品。

### P0-3 HUD 窗口生命周期 —— 做了
- [x] `HudWindowKeeper` 增加 create/main-window 工厂注入（默认仍是 desktop_multi_window）。
- [x] `test/hud/hud_window_lifecycle_test.dart`：首次 listening 只 create 一次、hide 不
  destroy、再次 show 复用；ready 补状态 + 主色调；finishSegment/restoreMain 落到 recorder /
  restore 回调；启动恢复基线非 stopped 主动 show；电平/转写/设置变化推送；dispose 后三条
  录音订阅静默。
- [x] 同文件覆盖 `hud_window_protocol.dart` 参数识别、主色调回落、状态与实时转写编解码。

### P0-4 启动装配失败矩阵 —— 做了
- [x] `AppBootstrap` 增加数据根指针、PackageInfo、通知初始化、旧迁移、bookmark 解析注入；
  版本与通知初始化前移到常驻服务启动之前。生产默认行为不变。
- [x] `test/bootstrap/app_bootstrap_failure_test.dart`：
  - 数据根只读 → `FileSystemException`
  - db 文件损坏 → 装配抛错
  - 迁移抛错 → `StateError('migration boom')`
  - PackageInfo 抛错 → 装配抛错
  - 通知初始化失败 → 装配抛错
  - 指针指向已删除目录 → `read()` 返回 null，回落 override
  - bookmark 解析失败 → 降级路径直读；解析成功 → 用恢复路径
  - `runTodayEchoApp` 装配失败 → 返回 null 且交给 `StartupFailureApp`，不静默退出
  - `StartupFailureApp` 渲染「启动失败 / 数据未删除」与可点退出按钮
- [x] `run_app.dart` 新增 `runGuardedApp`：同步与 async 启动异常都汇入
  `CrashCapture.reportZoneError`，并测试落盘；`main.dart` 已改为只走该入口。

### P0-5 崩溃捕获安装 —— 做了
- [x] `crash_capture_test.dart` 新增：install 替换 `FlutterError.onError` /
  `PlatformDispatcher.onError` 后主动触发，旧 handler 被调用、store 收到两条报告、
  `uninstall()` 复原；zone 静态入口落盘；未安装时只记日志不崩。

### P1-6 崩溃 HTTP 客户端 —— 做了
- [x] `GitHubCrashIssueClient` 增加 `apiBase` / `uploadBase` 注入，默认仍为 GitHub。
- [x] `test/services/github_crash_issue_client_test.dart` 用本地 `HttpServer` 覆盖：
  创建 issue 的 JSON/token、401/403/422、201 缺 `html_url`、超时、release 已存在时上传
  zip 原始字节、release 不存在时先创建再上传。

### P1-7 UI 状态矩阵 —— 做了
- [x] 今日页 loading / error：`today_page_test.dart` 新增两条。
- [x] 总结页未配置模型引导：`llm-key-hint` + 「去配置」；生成失败后按钮保留、第二次点击
  真正重试。
- [x] 根 App `_ErrorPage`：设置仓储 load 抛错时显示原因，不白屏。
- [x] 崩溃上报失败降级：提交器意外抛错仍弹「没能完成上报」，不静默。
- [x] onboarding 模型下载失败：显示 `model-error` + `model-retry`，不出现「开始使用」。

### P1-8 设置弹窗保存 —— 做了
- [x] `settings_dialog_test.dart`：点 `+` 改静音时长后从 `SettingsRepository` 读回新值；
  点麦克风锚点选设备后 `inputDeviceId/Label` 写回，再选系统默认写空串。
- [x] 顺带修复麦克风列表加载时机：首帧后预加载，避免 `PopupAnchor` 在 pointer down 打开时
  列表还是空、之后 setState 不刷新菜单。

### P1-9 权限网关 —— 做了
- [x] `RealPermissionGateway` 增加麦克风/通知 probe 注入，异常原样上抛（不吞成 false）。
- [x] `test/platform/real_permission_gateway_test.dart`：麦克风授权/拒绝/异常；macOS
  `requestPermissions` 的 true/false/null 与通道异常；Android
  `requestNotificationsPermission` 的 true/false/null 与异常；不支持平台返回 false。
- 说明：现有 `PermissionGateway` 契约只有 `bool`，没有「永久拒绝」独立枚举；permanent
  denial 在本项目映射为 `false`，由 onboarding 文案引导去系统设置。该映射已在 UI 测试覆盖。

### P1-10 全流程点击测试 —— 做了
- [x] `test/ui/full_journey_test.dart`：`WidgetTester.tap` 真点：
  引导隐私 → 授权 → 模型下载 → 开始使用 → 主页面 → 监听/录制状态 → 结束本段 →
  设置弹窗选麦克风并写回 → 返回 → 重启后崩溃提示 → 上报 → 已提交。
- 录音用可控 fake controller，但只经点击驱动，不直接调 controller 绕过 UI；状态断言使用
  可见文本与按钮。

### P1-11 录音引擎装配 —— 做了
- [x] `buildRecordingEngine` 增加 `sourceFactory` / `vadOverride` / `writerOverride` 注入。
- [x] `test/services/recording_engine_assembly_test.dart`：临时目录 + fake source/VAD，
  喂 1 秒连续人声 → 触发片段 → 断言 `raw/` 真落盘 RIFF/WAVE 且 >44 字节；静音超时与
  minFreeBytes 进入 `AutoRecorder`；InputDevice 原样交给音源工厂，空 id 为 null。

## 验收输出

### `dart format . && dart analyze`
```text
Formatted 160 files (2 changed) in 0.32 seconds.
Analyzing today_echo...
   info - lib/l10n/app_localizations.dart:88:9 - 'GlobalMaterialLocalizations' is deprecated ...
   info - lib/l10n/app_localizations.dart:89:9 - 'GlobalCupertinoLocalizations' is deprecated ...
2 issues found.
```
两条 info 是 `flutter gen-l10n` 生成文件里既有的 SDK 弃用提示，本次未手改生成物；改动文件无告警。

### `flutter test`
```text
00:28 +574: All tests passed!
```
（新增 51 个；全量 574）

### `flutter test test/ui/full_journey_test.dart`
```text
00:00 +0: loading .../test/ui/full_journey_test.dart
00:00 +0: 引导 → 监听/录制/结束 → 设置选麦 → 崩溃上报
00:01 +1: All tests passed!
```

### `flutter build macos --debug`
```text
EXIT=1
An error occurred when adding Swift Package Manager integration:
  Error: Xcode failed to resolve Swift Package Manager dependencies:
xcodebuild: error: Could not resolve package dependencies:
  sandbox-exec: sandbox_apply: Operation not permitted
```
环境限制：DSH 会话本身在文件沙箱内，Xcode 的 SwiftPM 再套一层 sandbox 被拒绝。
这不是编译错误；在普通终端执行 `flutter build macos --debug` 验证。

### 覆盖率（`flutter test --coverage`）
- app 层全部 `lib/`：**8171 / 9707 行 = 84.2%**
- 排除生成物 `lib/l10n/`、`lib/ui/l10n/`：**7466 / 8622 行 = 86.6%**

本次重点文件：

| 文件 | 行覆盖 |
|---|---|
| `lib/ui/app.dart` | 42/42 = 100% |
| `lib/ui/pages/onboarding/onboarding_page.dart` | 213/215 = 99.1% |
| `lib/ui/pages/summary/summary_page.dart` | 499/511 = 97.7% |
| `lib/ui/hud/hud_window_protocol.dart` | 35/36 = 97.2% |
| `lib/ui/widgets/crash_report_prompt.dart` | 105/109 = 96.3% |
| `lib/ui/hud/hud_window_keeper.dart` | 60/63 = 95.2% |
| `lib/ui/pages/settings/settings_sections.dart` | 412/437 = 94.3% |
| `lib/services/crash_report/crash_capture.dart` | 57/61 = 93.4% |
| `lib/platform/permissions/real_permission_gateway.dart` | 11/12 = 91.7% |
| `lib/ui/pages/today/today_page.dart` | 307/335 = 91.6% |
| `lib/services/crash_report/github_crash_issue_client.dart` | 71/78 = 91.0% |
| `lib/run_app.dart` | 37/46 = 80.4% |
| `lib/services/android/android_task_handler.dart` | 87/115 = 75.7% |
| `lib/services/recording_engine.dart` | 35/54 = 64.8% |
| `lib/bootstrap/app_bootstrap.dart` | 85/354 = 24.0% |

`app_bootstrap` 低是因为本次专测失败路径，未跑完整成功装配（真实托盘/模型/HUD 全部启动）；
它覆盖了全部失败入口与数据根降级。`recording_engine` 的剩余行主要是实时 ASR / 原生 VAD
装配分支，已有 `recording_engine_test.dart` 的 resolve 分派用例覆盖，但未计入本次新增行。

## 未验证项 / 原因

1. **macOS XCTest 实跑**：`xcodebuild` 被 DSH 嵌套沙箱拒绝；C handler 已用独立 clang helper
   实跑并校验 JSON。命令见上。
2. **`flutter build macos --debug`**：同一 SwiftPM 沙箱限制，未完成；非代码错误，需普通终端复跑。
3. **真实 Android 前台服务 isolate**：本机无 Android 设备；用注入 fake engine/channel 驱动
   `EchoRecorderTaskHandler` 生命周期，未启动真实 `flutter_foreground_task` 服务。
4. **真实 HUD 多窗口**：用 fake `WindowController` 验证 create/show/hide/命令路由；未启动真实
   desktop_multi_window 子窗（上游句柄泄漏路径只在真机验证）。
5. **AppBootstrap 成功全装配**：失败矩阵覆盖 7 个故障点与错误页；未在测试里启动真实托盘、
   模型、后台调度（避免测试进程挂起），成功路径由真机启动覆盖。
6. **真实权限系统**：权限网关用 method channel mock 与 probe 注入验证返回/异常；未触发系统
   TCC / Android 运行时授权弹窗。

## 变更文件

生产最小可测性注入：
`lib/bootstrap/app_bootstrap.dart`、`lib/run_app.dart`、`lib/main.dart`、
`lib/services/android/android_task_handler.dart`、`lib/services/recording_engine.dart`、
`lib/ui/hud/hud_window_keeper.dart`、`lib/platform/permissions/real_permission_gateway.dart`、
`lib/services/crash_report/github_crash_issue_client.dart`、
`lib/ui/widgets/crash_report_prompt.dart`、`lib/ui/pages/settings/settings_sections.dart`、
`macos/Runner/NativeCrashReporter.c`、`macos/RunnerTests/RunnerTests.swift`。

新增测试：
`test/fixtures/native/`、`test/bootstrap/app_bootstrap_failure_test.dart`、
`test/hud/hud_window_lifecycle_test.dart`、`test/platform/real_permission_gateway_test.dart`、
`test/services/android_task_handler_test.dart`、`test/services/github_crash_issue_client_test.dart`、
`test/services/recording_engine_assembly_test.dart`、`test/ui/full_journey_test.dart`，
以及 8 个既有测试文件的增量用例。

APP_TESTS_DONE
