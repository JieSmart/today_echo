/// 模型安装界面的文字格式化：体积、速度、剩余时间，以及档位 / 来源 / 模型种类的名称。
library;

import 'package:echo_core/echo_core.dart';

import '../../l10n/app_localizations.dart';

/// 体积：默认按十进制（与下载站一致，1 MB = 10^6 B）；内存用 [binary]（GB = 2^30）。
String formatBytes(int bytes, {bool binary = false}) {
  final unit = binary ? 1024.0 : 1000.0;
  const names = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= unit && i < names.length - 1) {
    v /= unit;
    i++;
  }
  if (i == 0) return '$bytes B';
  final digits = v >= 100 ? 0 : (v >= 10 ? 1 : 2);
  final s = v.toStringAsFixed(digits);
  // 去掉多余的小数 0：1.50 GB → 1.5 GB，24.0 GB → 24 GB。
  final trimmed = s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
  return '$trimmed ${names[i]}';
}

String formatSpeed(double bytesPerSecond) => '${formatBytes(bytesPerSecond.round())}/s';

/// 剩余时间：不足 1 分钟按秒，不足 1 小时按「分 秒」，否则按「时 分」。
String formatEta(Duration d, AppLocalizations l10n) {
  final zh = l10n.localeName.startsWith('zh');
  final s = d.inSeconds;
  if (s < 60) return zh ? '$s 秒' : '${s}s';
  if (s < 3600) {
    final m = s ~/ 60;
    final r = s % 60;
    return zh ? '$m 分 $r 秒' : '${m}m ${r}s';
  }
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  return zh ? '$h 小时 $m 分' : '${h}h ${m}m';
}

String tierLabel(ModelTier tier, AppLocalizations l10n) => switch (tier) {
  ModelTier.low => l10n.tierLow,
  ModelTier.medium => l10n.tierMedium,
  ModelTier.high => l10n.tierHigh,
  // 桥接占位：max 档正式文案（tierMax 系 l10n 键）由 UI 层落地 .arb 后替换。
  ModelTier.max => l10n.tierHigh,
};

/// 档位卡标题：档位 + 上游模型名（原型 data.jsx TIERS 的 name）。
String tierFullName(ModelTier tier, AppLocalizations l10n) => switch (tier) {
  ModelTier.low => l10n.tierLowFull,
  ModelTier.medium => l10n.tierMediumFull,
  ModelTier.high => l10n.tierHighFull,
  // 桥接占位：同上，待 UI 层换正式 l10n 键。
  ModelTier.max => l10n.tierHighFull,
};

/// 档位卡的三条卖点（原型 data.jsx TIERS 的 points）。
List<String> tierPoints(ModelTier tier, AppLocalizations l10n) => switch (tier) {
  ModelTier.low => [l10n.tierLowPoint1, l10n.tierLowPoint2, l10n.tierLowPoint3],
  ModelTier.medium => [l10n.tierMediumPoint1, l10n.tierMediumPoint2, l10n.tierMediumPoint3],
  ModelTier.high => [l10n.tierHighPoint1, l10n.tierHighPoint2, l10n.tierHighPoint3],
  // 桥接占位：同上，待 UI 层换正式 l10n 键。
  ModelTier.max => [l10n.tierHighPoint1, l10n.tierHighPoint2, l10n.tierHighPoint3],
};

String sourceLabel(DownloadSource source, AppLocalizations l10n) => switch (source) {
  DownloadSource.github => l10n.sourceGithub,
  DownloadSource.hfMirror => l10n.sourceHfMirror,
  // 桥接占位：ModelScope 源正式文案（sourceModelScope l10n 键）由 UI 层落地后替换。
  DownloadSource.modelScope => l10n.sourceHfMirror,
};

/// 模型种类名（下载清单每行的左标签，如「语音识别」「实时字幕」）。
String kindLabel(SpeechModelKind kind, AppLocalizations l10n) => switch (kind) {
  SpeechModelKind.vad => l10n.kindVad,
  SpeechModelKind.asr => l10n.kindAsr,
  SpeechModelKind.punctuation => l10n.kindPunctuation,
  SpeechModelKind.diarizationSegmentation => l10n.kindSegmentation,
  SpeechModelKind.speakerEmbedding => l10n.kindSpeaker,
  SpeechModelKind.denoise => l10n.kindDenoise,
  SpeechModelKind.liveAsr => l10n.kindLiveAsr,
};
