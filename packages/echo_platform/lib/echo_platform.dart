/// echo_platform 包入口：平台能力插件（macOS 阻止系统空闲休眠、开机自启动）。
///
/// 提供：
/// - [EchoPlatform]：平台通道静态封装（开机自启动等能力）；
/// - [createSleepGuard]：按平台创建 `SleepGuard`（echo_core 契约）；
/// - [MacSleepGuard]：macOS IOPMAssertion 实现；
/// - [NoopSleepGuard]：非 macOS 平台的空实现。
library;

export 'src/channel.dart' show EchoPlatformMethods, echoPlatformMethodChannel;
export 'src/launch_at_login.dart' show EchoPlatform;
export 'src/security_bookmark.dart' show SecurityBookmarks;
export 'src/sleep_guard.dart' show MacSleepGuard, NoopSleepGuard, createSleepGuard;
