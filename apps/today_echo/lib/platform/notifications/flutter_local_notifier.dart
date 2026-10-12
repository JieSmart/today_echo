/// 系统通知的 flutter_local_notifications 实现（Android + macOS）。
///
/// 同时提供通知权限的申请入口（Android 13+ POST_NOTIFICATIONS 运行时权限、
/// macOS 的 alert/sound/badge 授权），供 PermissionGateway 复用。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// 通用通知通道（录音状态、总结完成等）。
const generalChannelId = 'today_echo_general';
const generalChannelName = '今日回响';
const generalChannelDescription = '录音状态与每日总结通知';

/// [Notifier] 的 flutter_local_notifications 实现。
final class FlutterLocalNotifier implements Notifier {
  FlutterLocalNotifier._(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  /// 初始化插件并返回实现（Android + macOS；其他平台返回 null）。
  static Future<FlutterLocalNotifier?> create() async {
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.macOS) {
      return null;
    }
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        macOS: DarwinInitializationSettings(),
      ),
    );
    return FlutterLocalNotifier._(plugin);
  }

  @override
  Future<void> show({required String title, required String body, String? payload}) {
    // show 的 id 要求 int32：用秒级时间戳取模即可区分近期的通知。
    final id = DateTime.now().millisecondsSinceEpoch ~/ 1000 % 0x7fffffff;
    return _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          generalChannelId,
          generalChannelName,
          channelDescription: generalChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        macOS: DarwinNotificationDetails(),
      ),
      payload: payload,
    );
  }
}

/// 请求通知权限（Android 13+ / macOS）。不支持的平台返回 false。
Future<bool> requestNotificationPermission() async {
  final plugin = FlutterLocalNotificationsPlugin();
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      final android = plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? false;
    case TargetPlatform.macOS:
      final mac = plugin
          .resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
      final granted = await mac?.requestPermissions(alert: true, sound: true, badge: true);
      return granted ?? false;
    default:
      return false;
  }
}
