package cn.jiedev.today_echo

import android.app.Application
import java.io.File

/**
 * 应用入口：在 Flutter 引擎启动前安装原生崩溃捕获。
 *
 * - Java/Kotlin 未捕获异常：`Thread.setDefaultUncaughtExceptionHandler`，
 *   写 `filesDir/TodayEcho/crashes/native/native-*.json` 后交回原 handler；
 * - NDK 信号（SIGABRT/SIGSEGV/...）：JNI 注册的 sigaction 写同结构 JSON，
 *   保留原处理器并 re-raise。
 *
 * 安装失败只记日志，绝不影响应用启动。
 */
class TodayEchoApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        // 主 Activity 尚未创建前，Flutter 的第一行日志已经可能到达；
        // 先按默认数据目录开文件，Dart 解析出真实路径后会再切一次。
        NativeLog.attach(this)
        NativeLog.setLogFile(File(filesDir, "logs/native.log").path)
        NativeCrashHandler.install(this)
    }
}
