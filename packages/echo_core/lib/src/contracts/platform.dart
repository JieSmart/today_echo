/// 平台能力的契约：阻止休眠、后台常驻、系统通知、电源状态。
/// 实现在 echo_platform（macOS 原生）与 app 层（Android 前台服务等）。
library;

/// 录音期间阻止系统空闲休眠（不强制屏幕常亮）。
abstract interface class SleepGuard {
  Future<void> acquire(String reason);
  Future<void> release();
}

/// 系统通知。
abstract interface class Notifier {
  Future<void> show({required String title, required String body, String? payload});
}

/// 电源状态，用于决定是否开始耗电的后处理（安卓仅在充电时处理）。
abstract interface class PowerState {
  Future<bool> isCharging();
  Stream<bool> watchCharging();
}
