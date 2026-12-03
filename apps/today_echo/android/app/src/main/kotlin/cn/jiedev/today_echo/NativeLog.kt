package cn.jiedev.today_echo

import android.os.Build
import android.util.Log
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Android 侧的原生日志出口：Flutter 的 `echoLog` 统一经
 * `today_echo/native_log` 通道送到这里，同时写 logcat 与
 * `<dataRoot>/logs/native.log`。
 *
 * 与 macOS 的 NativeLog 保持一致：4MB 轮转、保留一份 `.1`、
 * 写失败静默（日志不能影响业务）。Dart 在数据根解析完成后会
 * 再调用一次 setLogFile 切到最终路径。
 */
object NativeLog {
    private const val TAG = "TodayEcho"
    private const val MAX_BYTES = 4L * 1024 * 1024
    private val lock = Any()
    private val timestamp = SimpleDateFormat("yyyy-MM-dd HH:mm:ss.SSS", Locale.US)

    @Volatile private var logFile: File? = null

    /** 注册日志文件；父目录不存在时创建，并写一行环境快照。 */
    fun setLogFile(path: String) {
        val file = File(path)
        file.parentFile?.mkdirs()
        synchronized(lock) {
            logFile = file
        }
        write(
            "[native] 环境快照 app=${versionName()} Android=${Build.VERSION.RELEASE} " +
                "sdk=${Build.VERSION.SDK_INT} abi=${Build.SUPPORTED_ABIS.firstOrNull() ?: "unknown"} " +
                "pid=${android.os.Process.myPid()} model=${Build.MODEL} logFile=$path"
        )
    }

    /** 写一行；线程安全，超过 4MB 时轮转。 */
    fun write(line: String) {
        Log.i(TAG, line)
        val file = logFile ?: return
        val payload = buildString {
            append(timestamp.format(Date()))
            append(" [pid ").append(android.os.Process.myPid())
            append(" tid ").append(android.os.Process.myTid())
            append(" ").append(Thread.currentThread().name).append("] ")
            append(line.replace("\n", "\n  "))
            append('\n')
        }
        synchronized(lock) {
            try {
                if (file.length() > MAX_BYTES) rotate(file)
                FileOutputStream(file, true).use { it.write(payload.toByteArray(Charsets.UTF_8)) }
            } catch (_: Throwable) {
                // 磁盘满 / 权限 / 文件被占用：下一行再试。
            }
        }
    }

    private fun rotate(file: File) {
        val old = File(file.path + ".1")
        if (old.exists()) old.delete()
        file.renameTo(old)
    }

    private fun versionName(): String = try {
        val context = appContext ?: return "unknown"
        context.packageManager.getPackageInfo(context.packageName, 0).versionName ?: "unknown"
    } catch (_: Throwable) {
        "unknown"
    }

    /** 由 TodayEchoApplication 注入，只用于读版本号。 */
    @Volatile private var appContext: android.content.Context? = null

    fun attach(context: android.content.Context) {
        appContext = context.applicationContext
    }
}
