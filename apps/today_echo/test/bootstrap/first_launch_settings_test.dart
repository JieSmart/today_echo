/// 装配层纯函数测试：首次启动的平台默认设置。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/bootstrap/app_bootstrap.dart';

void main() {
  test('Android 首次启动默认「仅充电时处理」= true', () {
    const base = AppSettings();
    final android = firstLaunchSettings(isAndroid: true, base: base);
    expect(android.processOnlyWhenCharging, isTrue);
    // 其余字段保持默认。
    expect(android.silenceTimeoutMinutes, base.silenceTimeoutMinutes);
    expect(android.rawRetentionDays, base.rawRetentionDays);
  });

  test('macOS 首次启动保持默认 false', () {
    const base = AppSettings();
    final mac = firstLaunchSettings(isAndroid: false, base: base);
    expect(mac.processOnlyWhenCharging, isFalse);
  });

  test('以已有设置为基底只覆盖目标字段', () {
    const base = AppSettings(processOnlyWhenCharging: false, rawRetentionDays: 14);
    final android = firstLaunchSettings(isAndroid: true, base: base);
    expect(android.processOnlyWhenCharging, isTrue);
    expect(android.rawRetentionDays, 14);
  });
}
