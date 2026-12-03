package cn.jiedev.today_echo

import android.app.Application

/**
 * 应用入口：在 Flutter 引擎启动前安装原生崩溃捕获。
 *
 * - Java/Kotlin 未捕获异常：`Thread.setDefaultUncaughtExceptionHandler`，
 *   写 `filesDir/TodayEcho/crashes/native/native-*.json` 后交回原 handler；
 * - NDK 信号（SIGABRT/SIGSEGV/...）：JNI 注册的 sigaction 写同结构 JSON，
 *   保留原处理器并 re-raise。
 *
 * 启动日志先进入 NativeLogBridge 的内存队列，Dart attach 后统一转给 Talker。
 */
class TodayEchoApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        NativeLogBridge.write(
            2,
            "原生",
            "Application.onCreate pid=${android.os.Process.myPid()} sdk=${android.os.Build.VERSION.SDK_INT}",
        )
        NativeCrashHandler.install(this)
        NativeLogBridge.write(2, "原生", "crash handler installed")
    }

    override fun onTerminate() {
        NativeLogBridge.write(2, "原生", "Application.onTerminate")
        super.onTerminate()
    }

    override fun onLowMemory() {
        NativeLogBridge.write(3, "原生", "Application.onLowMemory")
        super.onLowMemory()
    }
}
