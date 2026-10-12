/// echo_platform 的 macOS 原生集成测试。
///
/// 在真实 macOS 应用进程中验证：
/// - acquire 后 `pmset -g assertions` 可见 PreventUserIdleSystemSleep，
///   且 named 字段包含 reason；重复 acquire 不产生第二个同名断言；
/// - release 后断言消失；重复 release 无副作用；
/// - isSleepAssertionActive 与原生状态一致；
/// - 开机自启动（SMAppService）的启用/查询往返。
library;

import 'dart:io';

import 'package:echo_platform/echo_platform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// 执行 `pmset -g assertions` 并返回输出。
Future<String> _pmset() async {
  final result = await Process.run('pmset', <String>['-g', 'assertions']);
  return result.stdout as String;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.defaultTestTimeout = const Timeout(Duration(minutes: 5));

  group('SleepGuard（macOS IOPMAssertion）', () {
    const reason = 'today_echo_integration_test';
    // 运行时校验：macOS 上工厂必须返回 MacSleepGuard。
    final guard = createSleepGuard() as MacSleepGuard;

    testWidgets('acquire 后 pmset 可见断言；release 后消失', (tester) async {
      await guard.acquire(reason);

      // 与原生状态查询一致。
      expect(await guard.isSleepAssertionActive(), isTrue);

      final pmset = await _pmset();
      expect(pmset, contains('PreventUserIdleSystemSleep'));
      expect(pmset, contains(reason));

      await guard.release();
      // 给内核一点时间更新断言列表。
      await Future<void>.delayed(const Duration(milliseconds: 500));

      final afterRelease = await _pmset();
      expect(afterRelease.contains(reason), isFalse);
      expect(await guard.isSleepAssertionActive(), isFalse);
    });

    testWidgets('重复 acquire 只创建一个同名断言', (tester) async {
      await guard.acquire(reason);
      await guard.acquire(reason);

      final pmset = await _pmset();
      expect(reason.allMatches(pmset).length, 1);

      await guard.release();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect((await _pmset()).contains(reason), isFalse);
    });

    testWidgets('未持有时 release 为无操作', (tester) async {
      await guard.release();

      final pmset = await _pmset();
      expect(pmset.contains(reason), isFalse);
    });
  });

  group('EchoPlatform（开机自启动）', () {
    testWidgets('查询并往返切换（结束时恢复原状）', (tester) async {
      final initial = await EchoPlatform.isLaunchAtLogin();

      await EchoPlatform.setLaunchAtLogin(!initial);
      expect(await EchoPlatform.isLaunchAtLogin(), !initial);

      await EchoPlatform.setLaunchAtLogin(initial);
      expect(await EchoPlatform.isLaunchAtLogin(), initial);
    });
  });
}
