package cn.jiedev.today_echo

import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

/**
 * 原生日志转发桥：不再使用 android.util.Log，也不再写日志文件。
 *
 * 原生事件在 Dart 引擎就绪前进入内存队列（上限 500 条）；Dart 通过
 * `today_echo/native_log` 的 `attach` 通知就绪后，逐条 `invokeMethod("log")`
 * 转发给 Dart EchoLog，由 Talker 统一落 `logs/app.log` 与 logcat 控制台。
 * 等级由 `setLogLevel` 下发：0 verbose / 1 debug / 2 info / 3 warning /
 * 4 error / 5 critical。
 */
object NativeLogBridge {
    private const val MAX_PENDING = 500
    private val lock = Any()
    private val pending = ArrayDeque<Triple<Int, String, String>>()

    @Volatile private var minLevel = 2
    @Volatile private var channel: MethodChannel? = null

    fun setMinLevel(level: Int) {
        minLevel = level
    }

    /** Dart 就绪：保存通道；下一拍主线程再刷缓冲与环境快照。 */
    fun attach(channel: MethodChannel) {
        this.channel = channel
        // 同 macOS：attach 回调里同步回推 log 会与尚未 result 的 Dart→原生
        // 调用打架，首条 native→Dart 消息会丢。post 到主线程下一拍再刷。
        Handler(Looper.getMainLooper()).post {
            flushPending()
            write(2, "原生", environmentSnapshot())
        }
    }

    private fun flushPending() {
        val current = channel ?: return
        synchronized(lock) {
            while (pending.isNotEmpty()) {
                val (level, tag, message) = pending.removeFirst()
                send(current, level, tag, message)
            }
        }
    }

    fun write(level: Int, tag: String, message: String) {
        if (level < minLevel) return
        val current = channel
        if (current != null) {
            send(current, level, tag, message)
            return
        }
        synchronized(lock) {
            val attached = channel
            if (attached != null) {
                send(attached, level, tag, message)
                return
            }
            if (pending.size >= MAX_PENDING) pending.removeFirst()
            pending.addLast(Triple(level, tag, message))
        }
    }

    private fun send(channel: MethodChannel, level: Int, tag: String, message: String) {
        try {
            channel.invokeMethod(
                "log",
                mapOf("level" to level, "tag" to tag, "message" to message),
            )
        } catch (_: Throwable) {
            // 通道不可用：日志不能影响业务。
        }
    }

    private fun environmentSnapshot(): String {
        val abi = Build.SUPPORTED_ABIS.firstOrNull() ?: "unknown"
        return "环境快照 Android=${Build.VERSION.RELEASE} sdk=${Build.VERSION.SDK_INT} " +
            "abi=$abi pid=${android.os.Process.myPid()} model=${Build.MODEL}"
    }
}
