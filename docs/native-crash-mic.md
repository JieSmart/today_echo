# 原生崩溃上报 + 麦克风选择

分支：`feat/native-crash-mic`（基线 `7346ebe`，worktree
`.worktrees/native-crash-mic`）。本文记录两项改动的落地范围、验证结果、
手工验收步骤与未完成项。

## 一、原生崩溃上报

### 改了什么

**macOS（Swift/C）**

- 新增 `macos/Runner/NativeCrashReporter.{h,c}`：纯 C 信号处理器，安装
  `SIGABRT / SIGSEGV / SIGBUS / SIGILL / SIGFPE / SIGTRAP`。
- `AppDelegate.applicationWillFinishLaunching` 调用
  `echo_install_native_crash_handlers()`（通过
  `Runner-Bridging-Header.h`），启动时创建
  `~/.today_echo/crashes/native/`；创建失败只返回，不影响启动。
- 崩溃时写
  `~/.today_echo/crashes/native/native-<毫秒时间戳>-<pid>.json`：
  信号编号/名字、时间、pid、可执行路径、`backtrace()` 地址列表。
- handler 内只使用 `open/write/close`、`clock_gettime`、`backtrace`、
  `signal/raise` 等系统调用；不调用 Flutter/Dart/Objective-C 运行时。
  写完恢复 `SIG_DFL` 并 re-raise，不吞崩溃。
- Xcode 工程新增 C 源文件编译项与 Swift 桥接头（Debug/Release/Profile
  三个 Runner 配置都设了 `SWIFT_OBJC_BRIDGING_HEADER`）。

**Android（Kotlin/C++）**

- 新增 `TodayEchoApplication`，在 `Application.onCreate` 最早安装捕获。
- 新增 `NativeCrashHandler`：
  - `Thread.setDefaultUncaughtExceptionHandler` 捕获 Java/Kotlin 未捕获
    异常，写同结构 JSON 到 `filesDir/TodayEcho/crashes/native/`，然后
    调用原 handler（不覆盖系统默认行为）；
  - 通过 JNI 加载 `libnative_crash_handler.so` 并安装
    `SIGABRT/SIGSEGV/SIGBUS/SIGILL/SIGFPE` 的 `sigaction`；
  - 新增 `android/app/src/main/cpp/NativeCrashHandler.cpp` 与
    `CMakeLists.txt`，NDK 侧用 `_Unwind_Backtrace` 收集指令地址，写完
    恢复原 `sigaction` 并 re-raise；
  - `.so` 加载/安装失败只记日志，Java 层捕获仍然有效。
- `AndroidManifest.xml` 的 `android:name` 指向 `.TodayEchoApplication`；
  `build.gradle.kts` 增加 `externalNativeBuild.cmake`。

**Dart 侧**

- 新增 `lib/services/crash_report/native_crash_scanner.dart`：
  - 扫描 `crashes/native/native-*.json`；
  - 解析 `source/timestamp/signal/signalName/exception/message/thread/pid/
    executable/backtrace`，转成现有 `CrashReport`
    （`errorType: NativeCrash`，`message` 含信号或异常，`stack` 含原生
    回溯与进程现场）；
  - 用 `CrashReportStore.save` 落库，**成功才删除**原文件；解析/落库
    失败保留，下次启动重试；删除失败只记日志；
  - 报告 id 取原文件名主干，删除失败重试时覆盖同一条，不产生重复导入。
- `run_app.dart` 在 `bootstrap.assemble()` 之后、安装 Dart 捕获与首帧之前
  调用扫描；因此启动崩溃提示读到的已经是导入后的报告。
- `EchoPaths` 新增 `nativeCrashes` 并加入 `ensure()`。
- `CrashArchive` 把 `crashes/native/` 下尚未导入的 `native-*.json` 放进
  zip 的 `native/` 目录（单文件截断 256KB），notes 同步说明。
- `CrashReport.nativeCrashErrorType = 'NativeCrash'`，`CrashReport` 文档从
  「只描述 Dart 错误」更新为覆盖原生层。

### 原生 JSON 契约

```json
{
  "source": "macos-signal | android-java | android-native",
  "timestamp": 1764576000123,
  "signal": 11,
  "signalName": "SIGSEGV",
  "exception": "java.lang.IllegalStateException",
  "message": "boom",
  "thread": "main",
  "pid": 4242,
  "executable": "/path/to/executable",
  "backtrace": "0x100 0x200 ..."
}
```

字段按来源可缺省；Dart 解析对缺字段/坏日期容错。

### 隐私与安全

- JSON 只包含信号/异常、时间、线程、pid、可执行路径、指令地址回溯；
  不写录音、数据库、转写或总结正文。
- 原生文件读取/删除/落库失败只经 `echoLogError` 记日志。
- 导入后的报告仍走现有 `CrashReport.sanitized()`（日志与文本字段脱敏）。
- 原生 handler 不调用 Flutter/Java/Objective-C 运行时；macOS 回溯只写
  地址，避免在 handler 内 `backtrace_symbols`（会分配内存）。

## 二、麦克风选择

### 改了什么

- `AppSettings` 新增 `inputDeviceId`（空串 = 系统默认）与
  `inputDeviceLabel`（展示名）；`fromJson/toJson/copyWith/==/hashCode`
  全部兼容旧数据。
- `MicFrameSource`：
  - 构造参数 `InputDevice? device`；
  - `buildConfig({int sampleRate, InputDevice? device})` 把 `device` 传给
    `RecordConfig(device: ...)`；
  - 新增 `listInputDevices()` 包装 `AudioRecorder.listInputDevices()`，
    并提供 `dispose()` 供 UI 临时枚举后释放；
  - 选定设备启动失败（id 失效/设备被拔掉）时记日志并回退系统默认重试
    一次，默认也失败才把错误抛给上层——不会卡住「开始监听」。
- 装配链：
  - `buildRecordingEngine` 新增 `InputDevice? inputDevice`；
  - 桌面 `DesktopRecorderController` 的 engineFactory 从当前
    `AppSettings` 构造设备；
  - Android `AndroidRecorderConfig` 增加 `inputDeviceId/inputDeviceLabel`，
    命令 map → `android_task_handler` → `buildRecordingEngine` 全链路传递。
- 设置 UI：
  - 录音分组新增「麦克风」行（`_MicDeviceRow`），选项为「系统默认」+
    枚举设备（名称 + ID），带刷新按钮；
  - 选择写 `AppSettings`，行说明固定提示「下次开始监听生效」；
  - 枚举失败显示提示并保留系统默认，不阻塞设置页；
  - 设置页与桌面设置弹窗都走 `buildSettingsSection`，没有各改一处。
- l10n：`app_zh.arb` / `app_en.arb` 新增 `inputDevice`、
  `inputDeviceDesc`、`inputDeviceSystemDefault`、`inputDeviceRefresh`、
  `inputDeviceLoadFailed`、`inputDeviceEmpty`，并跑 `flutter gen-l10n`。
- 视觉只复用现有 Prism token / `EchoColors` 体系，没有新增绿色。

## 三、验证结果

### 格式化与分析

- `dart format .`：`Formatted 423 files (0 changed)`，无 diff。
- `cd apps/today_echo && dart analyze`：只剩 2 条原有
  `GlobalMaterialLocalizations` / `GlobalCupertinoLocalizations`
  deprecated info，无新增告警。
- `packages/echo_audio`、`packages/echo_data`：`flutter analyze` 零问题。
- `packages/echo_core`：`dart analyze` 仅 1 条原有测试文件
  `prefer_single_quotes` info（未改动该文件）。

### 测试

- `packages/echo_core`：`dart test` → `+230 All tests passed!`
  （新增 `test/app_settings_test.dart`：设备字段 roundtrip、旧数据回落、
  copyWith 清空）。
- `packages/echo_audio`：`flutter test` → `+56 All tests passed!`
  （新增 `buildConfig(device:)` 透传、设备失效回退、listInputDevices
  包装）。
- `packages/echo_data`：`flutter test` → `+114 All tests passed!`。
- `apps/today_echo`：`flutter test` → `+524 All tests passed!`
  （新增 NativeCrashScanner 导入/删除/失败保留/坏文件保留、zip 含
  `native/`、Android 配置携带设备、设置 → InputDevice 映射、设置页
  麦克风行选择与保存）。
- 崩溃相关聚焦测试：`+9 All tests passed!`。

### macOS 构建

- `flutter build macos --debug` 在本机沙盒环境**未能完成**：Xcode 的
  Swift Package Manager 解析需要写用户目录下的
  `~/Library/Caches/org.swift.swiftpm` 并调用 `sandbox-exec`，被外层
  workspace 沙盒拒绝（`sandbox_apply: Operation not permitted`）。
  不是代码编译错误，日志同时显示 SPM 之前已能进入包图解析。
- 可独立完成的原生编译检查已通过：
  - `clang -fsyntax-only -Wall -Wextra NativeCrashReporter.c` 通过；
  - `swiftc -typecheck -parse-as-library -import-objc-header
    Runner-Bridging-Header.h AppDelegate.swift` 通过（含桥接头里的
    `echo_install_native_crash_handlers` 声明）。
- 未验证：完整 `flutter build macos --debug` 链接与运行。需要在有正常
  Xcode 缓存权限的机器上重跑。

### Android 构建

- `flutter doctor -v` 明确报 **Unable to locate Android SDK**，本机没有
  Android SDK/NDK，因此无法执行 `flutter build apk --debug`，也无法
  本地编译 `NativeCrashHandler.cpp`。
- 已在仓库内完成 Kotlin/C++ 源码与 Gradle/Manifest 接线，但**未做真机
  或 APK 构建验证**；不假装通过。

## 四、手工验证步骤（需要在可用真机/构建机执行）

### macOS

1. `cd apps/today_echo && flutter run -d macos` 或 `flutter build macos
   --debug` 后启动 App。
2. 确认目录存在：`ls ~/.today_echo/crashes/native`。
3. 通过「活动监视器」或 `kill -SEGV <TodayEcho 进程 pid>` 触发信号。
   预期：进程退出（re-raise，不被吞），目录出现
   `native-<ms>-<pid>.json`，内容含 `signalName: SIGSEGV` 与 `backtrace`。
4. 重启 App：应弹出原有崩溃提示，错误类型为 `NativeCrash`，详情含
   `原生崩溃：信号 SIGSEGV (11)` 与地址回溯；导入成功后原文件被删除。
5. 在崩溃提示里生成诊断包：zip 内应有 `report.json`，若此时还有未导入
   的原生文件，还应包含 `native/native-*.json`。
6. 符号化回溯：用 `atos -o TodayEcho.app/Contents/MacOS/today_echo -arch
   arm64 <地址>` 把 JSON 里的地址转成函数名。

### Android

1. 构建并安装 debug APK，确认应用能正常启动（Application 安装捕获不
   影响启动）。
2. Java/Kotlin 异常：可在 debug 构建里临时抛一个未捕获异常，或使用
   `adb shell am crash cn.jiedev.today_echo`；预期系统崩溃行为保留，且
   `run-as cn.jiedev.today_echo ls files/TodayEcho/crashes/native` 出现
   `native-*.json`。
3. NDK 信号：找到进程 pid 后 `adb shell kill -SEGV <pid>`；预期进程退出，
   目录出现含 `signalName: SIGSEGV` 的 JSON。
4. 重启 App，崩溃提示应出现 `NativeCrash` 报告；导入后原生文件删除。
5. 符号化回溯：用 `ndk-stack -sym <包含 symbols 的 lib 目录>` 处理
   JSON 里的地址。

## 五、未完成 / 未验证项

- macOS 完整 `flutter build macos --debug` 因本机沙盒无法写 Xcode/SPM
  用户缓存未完成；只做了 C 语法检查与 Swift 类型检查。
- Android 因本机无 Android SDK/NDK，未构建 APK，未编译 NDK 处理器，
  未真机验证。
- 原生 handler 的真实崩溃现场（尤其 Android `_Unwind_Backtrace` 在
  release/优化构建下的帧质量）未验证。
- Android Java 异常 JSON 的 `executable` 使用 APK 路径（`sourceDir`），
  不是进程可执行文件路径；Dart 侧按展示字符串处理，不影响导入。
- 设备选择只在启动监听时生效；当前正在录音时改设置不会立即切换设备
  （与行说明「下次开始监听生效」一致）。
