/// 真实权限网关：麦克风用 record 的 hasPermission（会触发系统授权对话框，
/// Android 上覆盖 RECORD_AUDIO、macOS 上触发 TCC 麦克风授权）；通知权限用
/// flutter_local_notifications 的请求 API。
library;

import 'package:echo_core/echo_core.dart';
import 'package:record/record.dart';

import '../../ui/providers/providers.dart';
import '../notifications/flutter_local_notifier.dart';

/// 权限探测函数（测试注入 fake；生产为 record / 通知插件）。
typedef PermissionProbe = Future<bool> Function();

/// [PermissionGateway] 的真实实现。
///
/// 只暴露 bool：false 既可能是本次拒绝，也可能是系统不再弹窗的永久拒绝
/// （macOS TCC / Android「不再询问」），UI 统一按「未授权 + 去系统设置」
/// 引导；异常（插件不可用 / 通道错误）原样抛给调用方，由 UI 显示手动
/// 授权提示，不能吞成 false 假装用户拒绝。
final class RealPermissionGateway implements PermissionGateway {
  const RealPermissionGateway({this.microphoneProbe, this.notificationProbe});

  final PermissionProbe? microphoneProbe;
  final PermissionProbe? notificationProbe;

  /// record 的 hasPermission(request: true)：未授权时弹出系统对话框。
  @override
  Future<bool> requestMicrophone() async {
    final watch = Stopwatch()..start();
    EchoLog.info(EchoTag.platform, '请求麦克风权限');
    final probe = microphoneProbe ?? _defaultMicrophoneProbe;
    try {
      final granted = await probe();
      EchoLog.info(
        EchoTag.platform,
        '麦克风权限${granted ? '已授权' : '被拒绝'}（${watch.elapsedMilliseconds}ms）',
      );
      return granted;
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.platform, '请求麦克风权限异常', error, stackTrace);
      rethrow;
    }
  }

  @override
  Future<bool> requestNotifications() async {
    final watch = Stopwatch()..start();
    EchoLog.info(EchoTag.platform, '请求通知权限');
    final probe = notificationProbe ?? requestNotificationPermission;
    try {
      final granted = await probe();
      EchoLog.info(
        EchoTag.platform,
        '通知权限${granted ? '已授权' : '被拒绝'}（${watch.elapsedMilliseconds}ms）',
      );
      return granted;
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.platform, '请求通知权限异常', error, stackTrace);
      rethrow;
    }
  }

  static Future<bool> _defaultMicrophoneProbe() => AudioRecorder().hasPermission(request: true);
}
