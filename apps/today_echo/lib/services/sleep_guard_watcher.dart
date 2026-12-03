/// 录音期间的系统休眠守护：状态进入 recording 时 acquire，离开时 release。
///
/// 纯逻辑（相位映射）与副作用（SleepGuard 调用）分离，映射函数可独立测试；
/// 异常只经 onError 观测，不影响录音。
library;

import 'package:echo_core/echo_core.dart';

/// 纯函数：该状态是否应当持有「阻止休眠」断言。
bool shouldHoldSleepAssertion(RecorderStatus status) => status.phase == RecorderPhase.recording;

/// 订阅录音状态并同步休眠断言的持有情况。
final class SleepGuardWatcher {
  SleepGuardWatcher(this._guard, {this.onError});

  final SleepGuard _guard;
  final void Function(Object error, StackTrace stackTrace)? onError;

  bool _holding = false;

  /// 当前是否持有断言。
  bool get holding => _holding;

  /// 按状态同步断言（重复 acquire / release 均为无操作）。
  Future<void> observe(RecorderStatus status) async {
    final wanted = shouldHoldSleepAssertion(status);
    if (wanted == _holding) {
      EchoLog.verbose(EchoTag.platform, '休眠断言无需变化（相位 ${status.phase.name}、持有=$_holding）');
      return;
    }
    EchoLog.debug(EchoTag.platform, '休眠断言 ${_holding ? '释放' : '申请'}：相位 ${status.phase.name}');
    try {
      if (wanted) {
        await _guard.acquire('今日回响正在录音');
        _holding = true;
        EchoLog.info(EchoTag.platform, '已阻止系统空闲休眠（录音中）');
      } else {
        await _guard.release();
        _holding = false;
        EchoLog.info(EchoTag.platform, '已释放休眠阻断');
      }
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.platform, '休眠断言${wanted ? '申请' : '释放'}失败', error, stackTrace);
      onError?.call(error, stackTrace);
    }
  }
}
