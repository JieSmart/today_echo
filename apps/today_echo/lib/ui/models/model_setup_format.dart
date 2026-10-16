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
};

String tierDescription(ModelTier tier, AppLocalizations l10n) => switch (tier) {
  ModelTier.low => l10n.tierLowDesc,
  ModelTier.medium => l10n.tierMediumDesc,
  ModelTier.high => l10n.tierHighDesc,
};

String sourceLabel(DownloadSource source, AppLocalizations l10n) => switch (source) {
  DownloadSource.github => l10n.sourceGithub,
  DownloadSource.hfMirror => l10n.sourceHfMirror,
};

String kindLabel(SpeechModelKind kind, AppLocalizations l10n) => switch (kind) {
  SpeechModelKind.vad => l10n.kindVad,
  SpeechModelKind.asr => l10n.kindAsr,
  SpeechModelKind.punctuation => l10n.kindPunctuation,
  SpeechModelKind.diarizationSegmentation => l10n.kindSegmentation,
  SpeechModelKind.speakerEmbedding => l10n.kindSpeaker,
  SpeechModelKind.denoise => l10n.kindDenoise,
  SpeechModelKind.liveAsr => l10n.kindLiveAsr,
};
