package cn.jiedev.today_echo

import android.content.Context
import android.os.Process
import android.util.Log
import org.json.JSONObject
import java.io.File

/**
 * Android 原生崩溃落盘。
 *
 * 目录与 Dart 侧 `EchoPaths.nativeCrashes` 一致：
 * `filesDir/TodayEcho/crashes/native/native-<毫秒时间戳>-<pid>.json`。
 * 处理器只写信号/异常、线程、pid、可执行路径与回溯；不写录音、数据库
 * 或正文。Java 异常写完后继续调用原 handler，保留系统默认行为。
 */
object NativeCrashHandler {
    private const val TAG = "NativeCrashHandler"
    private const val DIR_SUFFIX = "TodayEcho/crashes/native"

    @Volatile
    private var installed = false

    private external fun nativeInstall(dir: String)

    fun install(context: Context) {
        if (installed) return
        installed = true

        val dir = File(context.filesDir, DIR_SUFFIX)
        val executable = context.applicationInfo.sourceDir
        try {
            dir.mkdirs()
        } catch (error: Throwable) {
            Log.w(TAG, "无法创建原生崩溃目录：$dir", error)
            // 目录建不出来也继续装 handler：写入失败由写文件一侧吞掉，
            // 但不能因此让 Java 异常绕过默认行为。
        }

        installJavaHandler(context, dir)
        installNativeHandler(dir)
    }

    private fun installJavaHandler(context: Context, dir: File) {
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            try {
                writeJavaCrash(dir, context.applicationInfo.sourceDir, thread, throwable)
            } catch (error: Throwable) {
                Log.w(TAG, "Java 崩溃落盘失败", error)
            }
            // 不覆盖系统默认行为：交回原 handler（通常是系统崩溃对话框）。
            previous?.uncaughtException(thread, throwable)
        }
    }

    private fun installNativeHandler(dir: File) {
        try {
            System.loadLibrary("native_crash_handler")
            nativeInstall(dir.absolutePath)
        } catch (error: Throwable) {
            // 没有 NDK / ABI 不支持 / .so 加载失败：Java 层捕获仍然有效，
            // 不影响应用启动，留一条日志便于排查。
            Log.w(TAG, "NDK 信号处理器安装失败，仅保留 Java 未捕获异常捕获", error)
        }
    }

    private fun writeJavaCrash(
        dir: File,
        executable: String,
        thread: Thread,
        throwable: Throwable,
    ) {
        val now = System.currentTimeMillis()
        val file = File(dir, "native-$now-${Process.myPid()}.json")
        val json = JSONObject()
            .put("source", "android-java")
            .put("timestamp", now)
            .put("thread", thread.name)
            .put("exception", throwable.javaClass.name)
            .put("message", throwable.message ?: "")
            .put("pid", Process.myPid())
            .put("executable", executable)
            .put("backtrace", throwable.stackTraceToString())
        file.writeText(json.toString(), Charsets.UTF_8)
    }
}
