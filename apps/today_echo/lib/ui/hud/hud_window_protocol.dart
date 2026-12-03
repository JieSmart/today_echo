/// 主窗 ↔ HUD 子窗的窗口 method channel 协议与载荷编解码。
///
/// 两端分属同进程的两个 Flutter engine（主窗 engine / HUD engine，见
/// MainFlutterWindow.swift 的子窗回调与 ui/hud/hud_sub_app.dart），经
/// desktop_multi_window 的窗口专属通道双向通信。载荷用
/// StandardMethodCodec 原生支持的 Map/List/num/String（DateTime、
/// Duration 不在支持面内，一律转 ms 整数）。
library;

import 'package:echo_core/echo_core.dart';

/// HUD 子窗的窗口参数前缀：创建时带「hud:<主色调名>」，main.dart 据此
/// 分流、HUD 侧据此解析初始主色调（避免首帧用错 accent 再闪变）。
const String kHudWindowArgumentPrefix = 'hud:';

/// 窗口参数是否指向 HUD 子窗（主窗参数为空字符串，天然为 false）。
bool isHudWindowArgument(String arguments) => arguments.startsWith(kHudWindowArgumentPrefix);

/// 解析窗口参数里的主色调名（未知值回落 lamp，与持久化同口径）。
AppThemeVariant themeVariantFromArgument(String arguments) =>
    AppThemeVariant.fromName(arguments.substring(kHudWindowArgumentPrefix.length));

/// 窗口 method 名（两侧共用，避免裸字符串漂移）。
final class HudWindowMethod {
  HudWindowMethod._();

  /// HUD engine 就绪握手：主窗收到后推一次全量快照（状态 + 主色调）。
  /// create 返回后主窗立刻推的快照可能赶在 HUD handler 建立之前被丢，
  /// 握手兜底保证 HUD 不空等。
  static const ready = 'hud/ready';

  /// 主窗 → HUD：录音状态。
  static const status = 'hud/status';

  /// 主窗 → HUD：输入电平（double，0..1，引擎约 10 Hz 节流）。
  static const level = 'hud/level';

  /// 主窗 → HUD：实时转写（当前片段全部行）。
  static const transcript = 'hud/transcript';

  /// 主窗 → HUD：主色调名（设置变化时推）。
  static const theme = 'hud/theme';

  /// HUD → 主窗：结束本段。
  static const finishSegment = 'hud/finishSegment';

  /// HUD → 主窗：打开主窗口。
  static const restoreMain = 'hud/restoreMain';

  /// HUD → 主窗：HUD engine 的日志记录（Map，EchoLogRecord.toMap）。
  static const log = 'hud/log';

  /// HUD → 主窗：HUD engine 的未捕获异常（{error, stack, type}）。
  static const error = 'hud/error';

  /// HUD → 原生（窗口私有通道 `today_echo/hud_window`，与 startDrag 同
  /// 通道）：置顶开关。载荷 = bool（true 浮在普通窗之上 / false 普通层）。
  /// 不经过主窗 engine——窗口 level 是原生侧 NSWindow 属性，主窗无状态。
  /// 通道 handler 见 macos/Runner/MainFlutterWindow.swift。
  static const setAlwaysOnTop = 'setAlwaysOnTop';
}

/// RecorderStatus → method channel 载荷。
Map<String, Object?> encodeRecorderStatus(RecorderStatus status) => <String, Object?>{
  'phase': status.phase.name,
  'currentRecordingId': status.currentRecordingId,
  'segmentStartedAtMs': status.segmentStartedAt?.millisecondsSinceEpoch,
  'pauseReason': status.pauseReason,
};

/// method channel 载荷 → RecorderStatus。
RecorderStatus decodeRecorderStatus(Object? arguments) {
  final map = (arguments as Map?)?.cast<String, Object?>() ?? const <String, Object?>{};
  return RecorderStatus(
    phase: RecorderPhase.values.firstWhere(
      (phase) => phase.name == map['phase'],
      orElse: () => RecorderPhase.stopped,
    ),
    currentRecordingId: map['currentRecordingId'] as String?,
    segmentStartedAt: map['segmentStartedAtMs'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(map['segmentStartedAtMs']! as int),
    pauseReason: map['pauseReason'] as String?,
  );
}

/// 实时转写行列表 → method channel 载荷（start 转 ms）。
List<Object?> encodeLiveUtterances(List<LiveUtterance> utterances) => <Object?>[
  for (final utterance in utterances)
    <String, Object?>{
      'speaker': utterance.speaker,
      'text': utterance.text,
      'startMs': utterance.start.inMilliseconds,
      'partial': utterance.partial,
    },
];

/// method channel 载荷 → 实时转写行列表。
List<LiveUtterance> decodeLiveUtterances(Object? arguments) => <LiveUtterance>[
  for (final row in (arguments as List?) ?? const <Object?>[])
    () {
      final map = (row as Map?)?.cast<String, Object?>() ?? const <String, Object?>{};
      return LiveUtterance(
        speaker: map['speaker'] as int? ?? 1,
        text: map['text'] as String? ?? '',
        start: Duration(milliseconds: map['startMs'] as int? ?? 0),
        partial: map['partial'] as bool? ?? false,
      );
    }(),
];
