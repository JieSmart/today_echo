/// 真实权限网关：麦克风用 record 的 hasPermission（会触发系统授权对话框，
/// Android 上覆盖 RECORD_AUDIO、macOS 上触发 TCC 麦克风授权）；通知权限用
/// flutter_local_notifications 的请求 API。
library;

import 'package:record/record.dart';

import '../../ui/providers/providers.dart';
import '../notifications/flutter_local_notifier.dart';

/// [PermissionGateway] 的真实实现。
final class RealPermissionGateway implements PermissionGateway {
  const RealPermissionGateway();

  /// record 的 hasPermission(request: true)：未授权时弹出系统对话框。
  @override
  Future<bool> requestMicrophone() => AudioRecorder().hasPermission(request: true);

  @override
  Future<bool> requestNotifications() => requestNotificationPermission();
}
