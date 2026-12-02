#ifndef NativeCrashReporter_h
#define NativeCrashReporter_h

#ifdef __cplusplus
extern "C" {
#endif

/// 指定原生崩溃落盘目录（不存在则逐级创建）。
///
/// 由 Swift 在启动时传入 `NSHomeDirectory() + "/.today_echo/crashes/native"`；
/// Dart 解析出实际数据根后还会再对齐一次，保证与
/// `EchoPaths.nativeCrashes` 是同一目录。传空 / 超长路径时忽略。
void echo_set_native_crash_dir(const char *dir);

/// 安装 macOS 原生崩溃信号处理器（SIGABRT/SIGSEGV/SIGBUS/SIGILL/SIGFPE/SIGTRAP）。
///
/// 启动时调用一次：目录尚未指定时回退到 `$HOME/.today_echo/crashes/native`，
/// 然后注册处理器。处理器内只做 open/write/close、backtrace 与信号重抛，
/// 不碰 Flutter/Dart/Objective-C 运行时。目录创建或安装失败不影响应用启动。
void echo_install_native_crash_handlers(void);

#ifdef __cplusplus
}
#endif

#endif /* NativeCrashReporter_h */
