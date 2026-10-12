/// `SleepGuard` 契约（echo_core）的平台实现。
///
/// - macOS：[MacSleepGuard]，通过原生 `IOPMAssertionCreateWithName(
///   kIOPMAssertionTypePreventUserIdleSystemSleep)` 阻止系统空闲休眠，
///   但允许屏幕熄灭（区别于 wakelock_plus 的屏幕常亮方案）；
/// - 其他平台：[NoopSleepGuard]，Android 侧由 app 层的前台服务 +
///   PARTIAL_WAKE_LOCK 处理，不经过本插件。
library;

// 直接导入契约文件而非 echo_core 的 barrel 导出：当前 worktree 上 echo_core
// 的 models 尚未提交，barrel 导入会连累本包编译；契约本身无任何依赖。
// echo_core 模型补齐后可换回 `package:echo_core/echo_core.dart`。
// ignore: implementation_imports
import 'package:echo_core/src/contracts/platform.dart' show SleepGuard;
import 'package:flutter/foundation.dart';

import 'channel.dart';

/// macOS 实现：休眠断言的生命周期由 Dart 侧持有。
class MacSleepGuard implements SleepGuard {
  /// 本地持有的标记：用于防止重复 acquire / 无持有 release。
  bool _acquired = false;

  /// 创建“阻止系统空闲休眠”断言；已持有时为无操作，不会重复创建。
  ///
  /// [reason] 会出现在 `pmset -g assertions` 的 named 字段中，便于排查。
  @override
  Future<void> acquire(String reason) async {
    if (_acquired) return;
    await echoPlatformMethodChannel.invokeMethod<void>(
      EchoPlatformMethods.acquireSleepAssertion,
      <String, Object?>{'reason': reason},
    );
    _acquired = true;
  }

  /// 释放断言；未持有时为无操作。
  @override
  Future<void> release() async {
    if (!_acquired) return;
    await echoPlatformMethodChannel.invokeMethod<void>(EchoPlatformMethods.releaseSleepAssertion);
    _acquired = false;
  }

  /// 查询原生侧是否仍持有断言。
  ///
  /// 与本地 [_acquired] 标记独立，用于调试与测试
  /// （例如原生侧在引擎 detach 时已自动释放的情况）。
  Future<bool> isSleepAssertionActive() async {
    return await echoPlatformMethodChannel.invokeMethod<bool>(
          EchoPlatformMethods.isSleepAssertionActive,
        ) ??
        false;
  }
}

/// 非 macOS 平台的空实现：所有调用均为无操作。
class NoopSleepGuard implements SleepGuard {
  /// 常量构造，多个实例等价。
  const NoopSleepGuard();

  @override
  Future<void> acquire(String reason) async {}

  @override
  Future<void> release() async {}

  /// 始终返回 false。
  Future<bool> isSleepAssertionActive() async => false;
}

/// 按当前平台创建 `SleepGuard`。
///
/// macOS 返回 [MacSleepGuard]；其余平台（含 web）返回 [NoopSleepGuard]。
SleepGuard createSleepGuard() {
  switch (defaultTargetPlatform) {
    case TargetPlatform.macOS:
      return MacSleepGuard();
    case TargetPlatform.android:
    case TargetPlatform.fuchsia:
    case TargetPlatform.iOS:
    case TargetPlatform.linux:
    case TargetPlatform.windows:
      return const NoopSleepGuard();
  }
}
