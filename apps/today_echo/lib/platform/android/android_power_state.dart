/// 电源状态：battery_plus 实现（Android 与 macOS 均可用）。
///
/// 用于「仅充电时处理」与「插上电源即处理积压」的触发。
library;

import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:echo_core/echo_core.dart';

/// [PowerState] 的 battery_plus 实现。
final class BatteryPowerState implements PowerState {
  BatteryPowerState({Battery? battery}) : _battery = battery ?? Battery();

  final Battery _battery;

  /// 充电中或已充满都视为「在充电」。
  static bool isChargingState(BatteryState state) =>
      state == BatteryState.charging || state == BatteryState.full;

  @override
  Future<bool> isCharging() async {
    final state = await _battery.batteryState;
    return isChargingState(state);
  }

  @override
  Stream<bool> watchCharging() async* {
    // battery_plus 的事件流不重放当前值，先补一次当前状态。
    yield await isCharging();
    await for (final state in _battery.onBatteryStateChanged) {
      yield isChargingState(state);
    }
  }
}

/// 桌面（macOS）等无电池概念的兜底实现：始终视为「在充电」。
final class AlwaysChargingPowerState implements PowerState {
  const AlwaysChargingPowerState();

  @override
  Future<bool> isCharging() async => true;

  @override
  Stream<bool> watchCharging() => const Stream<bool>.empty();
}
