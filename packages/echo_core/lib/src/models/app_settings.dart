/// 用户设置的领域模型：录音、总结、外发、存储与界面偏好。支持容错的 JSON 往返。
library;

final class AppSettings {
  const AppSettings({
    this.silenceTimeoutMinutes = 5,
    this.summaryHour = 22,
    this.glossary = const [],
    this.llmBaseUrl = 'https://open.bigmodel.cn/api/paas/v4',
    this.llmModel = 'glm-4.7',
    this.feishuEnabled = false,
    this.feishuAppId = '',
    this.feishuReceiveId = '',
    this.feishuReceiveIdType = 'open_id',
    this.keepOriginalDays = 7,
    this.keepDenoisedDays = 30,
    this.minFreeSpaceMb = 1024,
    this.processOnlyWhenCharging = false,
    this.launchAtStartup = true,
    this.followSystemLocale = true,
    this.languageTag = 'zh',
    this.onboardingDone = false,
  });

  /// 连续静音多久后结束本段录音（1–30 分钟）。
  final int silenceTimeoutMinutes;

  /// 每天生成总结的小时（0–23）。
  final int summaryHour;

  /// 术语表：纠正转写中专有名词的拼写。
  final List<String> glossary;

  /// 大模型（OpenAI 兼容）的 baseUrl 与模型名；API key 存 SecretStore。
  final String llmBaseUrl;
  final String llmModel;

  /// 飞书推送（App Secret 存 SecretStore）。
  final bool feishuEnabled;
  final String feishuAppId;
  final String feishuReceiveId;
  final String feishuReceiveIdType;

  /// 原始 / 降噪音频的保留天数。
  final int keepOriginalDays;
  final int keepDenoisedDays;

  /// 磁盘最小剩余空间（MB），低于则暂停录音。
  final int minFreeSpaceMb;

  /// 仅在充电时做后处理。
  final bool processOnlyWhenCharging;

  /// 开机自启。
  final bool launchAtStartup;

  /// 界面语言是否跟随系统。
  final bool followSystemLocale;

  /// 手动选择的语言（BCP-47 主子标签，如 `zh` / `en`）；followSystemLocale=false 时生效。
  final String languageTag;

  /// 首次启动引导是否已完成。
  final bool onboardingDone;

  AppSettings copyWith({
    int? silenceTimeoutMinutes,
    int? summaryHour,
    List<String>? glossary,
    String? llmBaseUrl,
    String? llmModel,
    bool? feishuEnabled,
    String? feishuAppId,
    String? feishuReceiveId,
    String? feishuReceiveIdType,
    int? keepOriginalDays,
    int? keepDenoisedDays,
    int? minFreeSpaceMb,
    bool? processOnlyWhenCharging,
    bool? launchAtStartup,
    bool? followSystemLocale,
    String? languageTag,
    bool? onboardingDone,
  }) => AppSettings(
    silenceTimeoutMinutes: silenceTimeoutMinutes ?? this.silenceTimeoutMinutes,
    summaryHour: summaryHour ?? this.summaryHour,
    glossary: glossary ?? this.glossary,
    llmBaseUrl: llmBaseUrl ?? this.llmBaseUrl,
    llmModel: llmModel ?? this.llmModel,
    feishuEnabled: feishuEnabled ?? this.feishuEnabled,
    feishuAppId: feishuAppId ?? this.feishuAppId,
    feishuReceiveId: feishuReceiveId ?? this.feishuReceiveId,
    feishuReceiveIdType: feishuReceiveIdType ?? this.feishuReceiveIdType,
    keepOriginalDays: keepOriginalDays ?? this.keepOriginalDays,
    keepDenoisedDays: keepDenoisedDays ?? this.keepDenoisedDays,
    minFreeSpaceMb: minFreeSpaceMb ?? this.minFreeSpaceMb,
    processOnlyWhenCharging: processOnlyWhenCharging ?? this.processOnlyWhenCharging,
    launchAtStartup: launchAtStartup ?? this.launchAtStartup,
    followSystemLocale: followSystemLocale ?? this.followSystemLocale,
    languageTag: languageTag ?? this.languageTag,
    onboardingDone: onboardingDone ?? this.onboardingDone,
  );

  Map<String, Object?> toJson() => {
    'silenceTimeoutMinutes': silenceTimeoutMinutes,
    'summaryHour': summaryHour,
    'glossary': glossary,
    'llmBaseUrl': llmBaseUrl,
    'llmModel': llmModel,
    'feishuEnabled': feishuEnabled,
    'feishuAppId': feishuAppId,
    'feishuReceiveId': feishuReceiveId,
    'feishuReceiveIdType': feishuReceiveIdType,
    'keepOriginalDays': keepOriginalDays,
    'keepDenoisedDays': keepDenoisedDays,
    'minFreeSpaceMb': minFreeSpaceMb,
    'processOnlyWhenCharging': processOnlyWhenCharging,
    'launchAtStartup': launchAtStartup,
    'followSystemLocale': followSystemLocale,
    'languageTag': languageTag,
    'onboardingDone': onboardingDone,
  };

  /// 缺失或类型错误的字段回落到默认值，保证损坏的设置文件不会让 App 崩溃。
  factory AppSettings.fromJson(Map<String, Object?> json) => AppSettings(
    silenceTimeoutMinutes: _int(json['silenceTimeoutMinutes'], 5),
    summaryHour: _int(json['summaryHour'], 22).clamp(0, 23),
    glossary: json['glossary'] is List
        ? (json['glossary']! as List<Object?>).whereType<String>().toList(growable: false)
        : const [],
    llmBaseUrl: _string(json['llmBaseUrl'], 'https://open.bigmodel.cn/api/paas/v4'),
    llmModel: _string(json['llmModel'], 'glm-4.7'),
    feishuEnabled: json['feishuEnabled'] is bool ? json['feishuEnabled']! as bool : false,
    feishuAppId: _string(json['feishuAppId'], ''),
    feishuReceiveId: _string(json['feishuReceiveId'], ''),
    feishuReceiveIdType: _string(json['feishuReceiveIdType'], 'open_id'),
    keepOriginalDays: _int(json['keepOriginalDays'], 7),
    keepDenoisedDays: _int(json['keepDenoisedDays'], 30),
    minFreeSpaceMb: _int(json['minFreeSpaceMb'], 1024),
    processOnlyWhenCharging: json['processOnlyWhenCharging'] is bool
        ? json['processOnlyWhenCharging']! as bool
        : false,
    launchAtStartup: json['launchAtStartup'] is bool ? json['launchAtStartup']! as bool : true,
    followSystemLocale: json['followSystemLocale'] is bool
        ? json['followSystemLocale']! as bool
        : true,
    languageTag: _string(json['languageTag'], 'zh'),
    onboardingDone: json['onboardingDone'] is bool ? json['onboardingDone']! as bool : false,
  );

  static int _int(Object? value, int fallback) => value is int ? value : fallback;

  static String _string(Object? value, String fallback) => value is String ? value : fallback;

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.silenceTimeoutMinutes == silenceTimeoutMinutes &&
      other.summaryHour == summaryHour &&
      _listEquals(other.glossary, glossary) &&
      other.llmBaseUrl == llmBaseUrl &&
      other.llmModel == llmModel &&
      other.feishuEnabled == feishuEnabled &&
      other.feishuAppId == feishuAppId &&
      other.feishuReceiveId == feishuReceiveId &&
      other.feishuReceiveIdType == feishuReceiveIdType &&
      other.keepOriginalDays == keepOriginalDays &&
      other.keepDenoisedDays == keepDenoisedDays &&
      other.minFreeSpaceMb == minFreeSpaceMb &&
      other.processOnlyWhenCharging == processOnlyWhenCharging &&
      other.launchAtStartup == launchAtStartup &&
      other.followSystemLocale == followSystemLocale &&
      other.languageTag == languageTag &&
      other.onboardingDone == onboardingDone;

  @override
  int get hashCode => Object.hash(
    silenceTimeoutMinutes,
    summaryHour,
    Object.hashAll(glossary),
    llmBaseUrl,
    llmModel,
    feishuEnabled,
    feishuAppId,
    feishuReceiveId,
    feishuReceiveIdType,
    keepOriginalDays,
    keepDenoisedDays,
    minFreeSpaceMb,
    processOnlyWhenCharging,
    launchAtStartup,
    followSystemLocale,
    languageTag,
    onboardingDone,
  );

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
