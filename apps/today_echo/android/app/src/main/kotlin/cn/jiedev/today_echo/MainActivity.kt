package cn.jiedev.today_echo

import android.os.StatFs
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * 主 Activity：注册 App 自有平台通道。
 *
 * - `freeDiskSpace(path)`：用 StatFs 返回该路径所在卷的剩余可用字节。
 *   echo_data 的 DfDiskSpace（df 命令）在 Android 不可用，因此磁盘空间
 *   由 Dart 侧的 MethodChannelDiskSpace 走本通道查询。
 *   注意：前台服务是独立 FlutterEngine，本通道只在主 isolate 可达；
 *   服务 isolate 的引擎不做磁盘检查（主 isolate 的 DiskWatchdog 兜底）。
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    METHOD_FREE_DISK_SPACE -> {
                        val path = call.arguments as? String
                        if (path.isNullOrBlank()) {
                            result.error("bad_args", "缺少路径参数", null)
                        } else {
                            try {
                                val stat = StatFs(File(path).absolutePath)
                                result.success(stat.availableBytes)
                            } catch (e: Exception) {
                                result.error("statfs_failed", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private companion object {
        const val CHANNEL_NAME = "cn.jiedev.today_echo/platform"
        const val METHOD_FREE_DISK_SPACE = "freeDiskSpace"
    }
}
