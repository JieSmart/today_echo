#ifndef NativeCrashReporter_h
#define NativeCrashReporter_h

#ifdef __cplusplus
extern "C" {
#endif

/// 安装 macOS 原生崩溃信号处理器（SIGABRT/SIGSEGV/SIGBUS/SIGILL/SIGFPE/SIGTRAP）。
///
/// 启动时调用一次：创建 `~/.today_echo/crashes/native` 目录并注册处理器。
/// 处理器内只做 open/write/close、backtrace 与信号重抛，不碰
/// Flutter/Dart/Objective-C 运行时。目录创建或安装失败不影响应用启动。
void echo_install_native_crash_handlers(void);

#ifdef __cplusplus
}
#endif

#endif /* NativeCrashReporter_h */
