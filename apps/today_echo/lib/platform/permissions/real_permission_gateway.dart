/// 真实权限网关：麦克风用 record 的 hasPermission（会触发系统授权对话框，
/// Android 上覆盖 RECORD_AUDIO、macOS 上触发 TCC 麦克风授权）；通知权限用
/// flutter_local_notifications 的请求 API。
library;

import 'package:echo_core/echo_core.dart';
import 'package:record/record.dart';

import '../../ui/providers/providers.dart';
import '../notifications/flutter_local_notifier.dart';

/// [PermissionGateway] 的真实实现。
final class RealPermissionGateway implements PermissionGateway {
  const RealPermissionGateway();

  /// record 的 hasPermission(request: true)：未授权时弹出系统对话框。
  @override
  Future<bool> requestMicrophone() async {
    echoLog('平台', '请求麦克风权限');
    final granted = await AudioRecorder().hasPermission(request: true);
    echoLog('平台', '麦克风权限${granted ? '已授权' : '被拒绝'}');
    return granted;
  }

  @override
  Future<bool> requestNotifications() async {
    echoLog('平台', '请求通知权限');
    final granted = await requestNotificationPermission();
    echoLog('平台', '通知权限${granted ? '已授权' : '被拒绝'}');
    return granted;
  }
}
