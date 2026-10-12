/// 应用设置：录音参数调整、总结时间、推送开关与保留策略。JSON 持久化由 echo_data 负责。
library;

/// 用户可调整的设置项。字段缺失或类型不符时回落到默认值，保证升级与脏数据下的健壮性。
final class AppSettings {
  const AppSettings({
    this.silenceTimeoutMinutes = 5,
    this.summaryHour = 22,
    this.summaryMinute = 0,
    this.processOnlyWhenCharging = false,
    this.feishuEnabled = false,
    this.rawRetentionDays = 30,
    this.denoisedRetentionDays = 90,
    this.glossary = const [],
  });

  /// 连续无人声多久结束本段录音（分钟）。
  final int silenceTimeoutMinutes;

  /// 每天生成总结的时刻（本地时区，24 小时制）。
  final int summaryHour;
  final int summaryMinute;

  /// 自动触发的后处理是否仅在充电时执行（手动 runNow 不受限）。
  final bool processOnlyWhenCharging;

  /// 是否把每日总结推送到飞书。
  final bool feishuEnabled;

  /// 原始音频保留天数。
  final int rawRetentionDays;

  /// 降噪音频保留天数。
  final int denoisedRetentionDays;

  /// 术语表：纠正转写中的专有名词拼写，随文字稿一起发给大模型。
  final List<String> glossary;

  static int _readInt(Map<String, Object?> json, String key, int fallback) {
    final value = json[key];
    return value is int ? value : fallback;
  }

  static bool _readBool(Map<String, Object?> json, String key, bool fallback) {
    final value = json[key];
    return value is bool ? value : fallback;
  }

  factory AppSettings.fromJson(Map<String, Object?> json) => AppSettings(
    silenceTimeoutMinutes: _readInt(json, 'silenceTimeoutMinutes', 5),
    summaryHour: _readInt(json, 'summaryHour', 22),
    summaryMinute: _readInt(json, 'summaryMinute', 0),
    processOnlyWhenCharging: _readBool(json, 'processOnlyWhenCharging', false),
    feishuEnabled: _readBool(json, 'feishuEnabled', false),
    rawRetentionDays: _readInt(json, 'rawRetentionDays', 30),
    denoisedRetentionDays: _readInt(json, 'denoisedRetentionDays', 90),
    glossary: _readGlossary(json['glossary']),
  );

  static List<String> _readGlossary(Object? value) {
    if (value is! List) {
      return const [];
    }
    return [
      for (final item in value)
        if (item is String) item,
    ];
  }

  Map<String, Object?> toJson() => {
    'silenceTimeoutMinutes': silenceTimeoutMinutes,
    'summaryHour': summaryHour,
    'summaryMinute': summaryMinute,
    'processOnlyWhenCharging': processOnlyWhenCharging,
    'feishuEnabled': feishuEnabled,
    'rawRetentionDays': rawRetentionDays,
    'denoisedRetentionDays': denoisedRetentionDays,
    'glossary': glossary,
  };

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.silenceTimeoutMinutes == silenceTimeoutMinutes &&
      other.summaryHour == summaryHour &&
      other.summaryMinute == summaryMinute &&
      other.processOnlyWhenCharging == processOnlyWhenCharging &&
      other.feishuEnabled == feishuEnabled &&
      other.rawRetentionDays == rawRetentionDays &&
      other.denoisedRetentionDays == denoisedRetentionDays &&
      _listEquals(other.glossary, glossary);

  @override
  int get hashCode => Object.hash(
    silenceTimeoutMinutes,
    summaryHour,
    summaryMinute,
    processOnlyWhenCharging,
    feishuEnabled,
    rawRetentionDays,
    denoisedRetentionDays,
    Object.hashAll(glossary),
  );

  @override
  String toString() => 'AppSettings(${toJson()})';

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}
