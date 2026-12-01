/// 设置 → record InputDevice 的装配映射。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/bootstrap/app_bootstrap.dart';

void main() {
  test('空 id = 系统默认（null）', () {
    expect(inputDeviceOf(const AppSettings()), isNull);
    expect(inputDeviceOf(const AppSettings(inputDeviceId: '   ')), isNull);
  });

  test('有 id 时构造 InputDevice，label 缺失回落 id', () {
    final withLabel = inputDeviceOf(
      const AppSettings(inputDeviceId: 'usb-1', inputDeviceLabel: 'USB 麦克风'),
    );
    expect(withLabel?.id, 'usb-1');
    expect(withLabel?.label, 'USB 麦克风');

    final withoutLabel = inputDeviceOf(const AppSettings(inputDeviceId: 'builtin'));
    expect(withoutLabel?.id, 'builtin');
    expect(withoutLabel?.label, 'builtin');
  });
}
