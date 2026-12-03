package cn.jiedev.today_echo

import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.StatFs
import android.provider.Settings
import androidx.core.content.FileProvider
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
 * - `installApk(path)`：应用内更新用。把应用缓存目录里的 APK 经
 *   FileProvider 转成 content:// 交给系统安装器；7.0+ 直接 file:// 会抛
 *   FileUriExposedException。
 * - `canInstallPackages`：是否已允许「安装未知来源应用」（API 26+ 按应用
 *   查询；24-25 无法按应用查询，交给安装器提示）。
 * - `openUnknownSourcesSettings`：跳到本应用的「安装未知应用」系统设置。
 * - `openUrl(url)`：用系统浏览器打开 http(s) 链接（关于页 GitHub、崩溃手动提交页）。
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        NativeLogBridge.write(2, "原生", "MainActivity.configureFlutterEngine")
        val nativeLogChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NATIVE_LOG_CHANNEL)
        nativeLogChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "attach" -> {
                    val level = call.argument<Int>("level") ?: 2
                    NativeLogBridge.setMinLevel(level)
                    NativeLogBridge.attach(nativeLogChannel)
                    NativeLogBridge.write(1, "原生", "native_log attach (level=$level)")
                    result.success(null)
                }
                "setLogLevel" -> {
                    val level = call.argument<Int>("level") ?: 2
                    NativeLogBridge.setMinLevel(level)
                    NativeLogBridge.write(1, "原生", "native_log level=$level")
                    result.success(null)
                }
                else -> {
                    NativeLogBridge.write(3, "原生", "native_log unimplemented: ${call.method}")
                    result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    METHOD_FREE_DISK_SPACE -> {
                        val path = call.arguments as? String
                        if (path.isNullOrBlank()) {
                            NativeLogBridge.write(3, "原生", "freeDiskSpace rejected: empty path")
                            result.error("bad_args", "缺少路径参数", null)
                        } else {
                            try {
                                val stat = StatFs(File(path).absolutePath)
                                NativeLogBridge.write(1, "原生", "freeDiskSpace=${stat.availableBytes}")
                                result.success(stat.availableBytes)
                            } catch (e: Exception) {
                                NativeLogBridge.write(
                                    4,
                                    "原生",
                                    "freeDiskSpace failed: ${e.javaClass.simpleName}",
                                )
                                result.error("statfs_failed", e.message, null)
                            }
                        }
                    }
                    METHOD_INSTALL_APK -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            NativeLogBridge.write(3, "原生", "installApk rejected: empty path")
                            result.error("bad_args", "缺少安装包路径", null)
                        } else {
                            installApk(path, result)
                        }
                    }
                    METHOD_CAN_INSTALL_PACKAGES -> {
                        val allowed = canInstallPackages()
                        NativeLogBridge.write(1, "原生", "canInstallPackages=$allowed")
                        result.success(allowed)
                    }
                    METHOD_OPEN_UNKNOWN_SOURCES_SETTINGS -> openUnknownSourcesSettings(result)
                    METHOD_OPEN_URL -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            NativeLogBridge.write(3, "原生", "openUrl rejected: empty url")
                            result.error("bad_args", "缺少链接参数", null)
                        } else {
                            openUrl(url, result)
                        }
                    }
                    else -> {
                        NativeLogBridge.write(3, "原生", "platform channel unimplemented: ${call.method}")
                        result.notImplemented()
                    }
                }
            }
    }

    private fun installApk(path: String, result: MethodChannel.Result) {
        val apk = File(path)
        NativeLogBridge.write(2, "原生", "installApk start (file=${apk.name})")
        try {
            if (!apk.exists()) {
                NativeLogBridge.write(3, "原生", "installApk missing file: ${apk.name}")
                result.error("file_not_found", "安装包不存在：$path", null)
                return
            }
            val uri: Uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", apk)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                // 部分 OEM 只认 ClipData 里的授权。
                clipData = ClipData.newRawUri("", uri)
            }
            startActivity(intent)
            NativeLogBridge.write(1, "原生", "installApk intent launched")
            result.success(null)
        } catch (e: Exception) {
            NativeLogBridge.write(
                4,
                "原生",
                "installApk failed: ${e.javaClass.simpleName}",
            )
            result.error("install_failed", e.message, null)
        }
    }

    private fun canInstallPackages(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            // API 24-25 只有全局「未知来源」开关，无法按应用查询；交给安装器提示。
            true
        }
    }

    private fun openUnknownSourcesSettings(result: MethodChannel.Result) {
        NativeLogBridge.write(2, "原生", "openUnknownSourcesSettings")
        try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                    data = Uri.parse("package:$packageName")
                }
            } else {
                Intent(Settings.ACTION_SECURITY_SETTINGS)
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            NativeLogBridge.write(1, "原生", "unknown sources settings opened")
            result.success(null)
        } catch (e: Exception) {
            NativeLogBridge.write(
                4,
                "原生",
                "openUnknownSourcesSettings failed: ${e.javaClass.simpleName}",
            )
            result.error("settings_failed", e.message, null)
        }
    }

    private fun openUrl(url: String, result: MethodChannel.Result) {
        // 隐私：只记 host，不打印完整链接（可能是带 token 的地址）。
        val host = Uri.parse(url).host ?: "unknown"
        NativeLogBridge.write(2, "原生", "openUrl host=$host")
        try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            NativeLogBridge.write(1, "原生", "openUrl launched host=$host")
            result.success(null)
        } catch (e: Exception) {
            NativeLogBridge.write(
                4,
                "原生",
                "openUrl failed host=$host: ${e.javaClass.simpleName}",
            )
            result.error("open_url_failed", e.message, null)
        }
    }

    private companion object {
        const val CHANNEL_NAME = "cn.jiedev.today_echo/platform"
        const val NATIVE_LOG_CHANNEL = "today_echo/native_log"
        const val METHOD_FREE_DISK_SPACE = "freeDiskSpace"
        const val METHOD_INSTALL_APK = "installApk"
        const val METHOD_CAN_INSTALL_PACKAGES = "canInstallPackages"
        const val METHOD_OPEN_UNKNOWN_SOURCES_SETTINGS = "openUnknownSourcesSettings"
        const val METHOD_OPEN_URL = "openUrl"
    }
}
