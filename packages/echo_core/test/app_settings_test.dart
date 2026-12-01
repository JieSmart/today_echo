/// AppSettings 的设备字段：JSON roundtrip、旧数据兼容与 copyWith 清空。
library;

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

void main() {
  test('inputDeviceId / inputDeviceLabel 能 JSON roundtrip', () {
    const settings = AppSettings(inputDeviceId: 'usb-mic-1', inputDeviceLabel: 'USB 麦克风');
    final restored = AppSettings.fromJson(settings.toJson());

    expect(restored, settings);
    expect(restored.inputDeviceId, 'usb-mic-1');
    expect(restored.inputDeviceLabel, 'USB 麦克风');
  });

  test('旧数据缺设备字段时回落空串（系统默认）', () {
    final restored = AppSettings.fromJson({'silenceTimeoutMinutes': 5});

    expect(restored.inputDeviceId, '');
    expect(restored.inputDeviceLabel, '');
    expect(restored.silenceTimeoutMinutes, 5);
  });

  test('copyWith 可改设备，也可用空串清回系统默认', () {
    const base = AppSettings(inputDeviceId: 'a', inputDeviceLabel: 'A');
    final changed = base.copyWith(inputDeviceId: 'b', inputDeviceLabel: 'B');
    expect((changed.inputDeviceId, changed.inputDeviceLabel), ('b', 'B'));

    final reset = changed.copyWith(inputDeviceId: '', inputDeviceLabel: '');
    expect((reset.inputDeviceId, reset.inputDeviceLabel), ('', ''));
  });
}
