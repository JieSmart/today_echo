/// 用系统浏览器打开外部链接（关于页 GitHub / 崩溃手动提交页）。
///
/// 不引入 url_launcher：macOS 走现有的 `/usr/bin/open` 方式（与更新安装器
/// 一致），Android 走 App 自有平台通道 `openUrl`（Intent.ACTION_VIEW）。
/// 测试注入 fake，避免真去拉起浏览器。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart';

abstract interface class ExternalUrlOpener {
  Future<void> open(String url);
}

final class PlatformExternalUrlOpener implements ExternalUrlOpener {
  const PlatformExternalUrlOpener([
    this._channel = const MethodChannel('cn.jiedev.today_echo/platform'),
  ]);

  final MethodChannel _channel;

  @override
  Future<void> open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      EchoLog.error(EchoTag.platform, '拒绝打开非 http(s) 链接（${uri?.scheme ?? '无法解析'}）');
      throw ArgumentError.value(url, 'url', '只允许打开 http(s) 链接');
    }
    EchoLog.verbose(EchoTag.platform, '用系统浏览器打开 ${echoLogOrigin(url)}');
    if (Platform.isAndroid) {
      await _channel.invokeMethod<void>('openUrl', <String, Object?>{'url': uri.toString()});
      EchoLog.debug(EchoTag.platform, '已通过平台通道打开链接');
      return;
    }
    if (Platform.isMacOS) {
      try {
        final result = await Process.run('/usr/bin/open', <String>[uri.toString()]);
        if (result.exitCode != 0) {
          EchoLog.error(EchoTag.platform, '打开链接失败（open exit ${result.exitCode}）');
          throw StateError('无法打开链接（open exit ${result.exitCode}）');
        }
        EchoLog.debug(EchoTag.platform, '已通过 open 打开链接');
        return;
      } catch (error, stackTrace) {
        if (error is StateError) rethrow;
        EchoLog.error(EchoTag.platform, '启动 open 打开链接失败', error, stackTrace);
        rethrow;
      }
    }
    EchoLog.warning(EchoTag.platform, '当前平台不支持打开外部链接：${Platform.operatingSystem}');
    throw UnsupportedError('当前平台不支持打开外部链接：${Platform.operatingSystem}');
  }
}
