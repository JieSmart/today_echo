/// 应用设置：录音、总结、大模型、飞书、保留策略与界面偏好（不含密钥，密钥走 SecretStore）。
///
/// JSON 持久化由 echo_data 负责；字段缺失或类型不符时回落到默认值，保证升级与脏数据下可读。
library;

/// 主色调变体（对齐设计原型 Tweaks 面板的「主色调」两档）。
///
/// 只换强调色族与结构色的冷暖，不换版式；亮暗仍跟随系统。
enum AppThemeVariant {
  /// 灯下誊写：夜墨底 + 灯色琥珀（默认）。
  lamp,

  /// 月浸靛青：月色冷调，主色由灯色换为月色靛青。
  moon;

  /// 从持久化字符串解析；未知值回落到默认档（升级/脏数据可读）。
  static AppThemeVariant fromName(String? name) {
    for (final variant in AppThemeVariant.values) {
      if (variant.name == name) {
        return variant;
      }
    }
    return lamp;
  }
}

final class AppSettings {
  const AppSettings({
    this.silenceTimeoutMinutes = 3,
    this.summaryHour = 22,
    this.summaryMinute = 0,
    this.glossary = const [],
    this.llmBaseUrl = '',
    this.llmModel = '',
    this.asrRemoteEnabled = false,
    this.asrBaseUrl = '',
    this.liveAsrSource = 'local',
    this.feishuEnabled = false,
    this.feishuAppId = '',
    this.feishuReceiveId = '',
    this.feishuReceiveIdType = 'open_id',
    this.rawRetentionDays = 30,
    this.denoisedRetentionDays = 90,
    this.trashRetentionDays = 30,
    this.minFreeSpaceMb = 2048,
    this.processOnlyWhenCharging = false,
    this.streakReminderEnabled = true,
    this.launchAtStartup = true,
    this.followSystemLocale = true,
    this.languageTag = 'zh',
    this.themeVariant = AppThemeVariant.lamp,
    this.onboardingDone = false,
  });

  /// 连续无人声多久结束本段录音（1–30 分钟）。
  final int silenceTimeoutMinutes;

  /// 每日自动总结的预设时刻（本地时区，24 小时制）。
  ///
  /// 自动总结已于 2026-10-19 删除（红线：只在用户点击时生成），当前无
  /// 运行时使用方；字段与 [SummaryScheduler] 一并保留（含既有测试与历史
  /// 存档的兼容），若确认不做定时总结可连同调度器一起移除。
  final int summaryHour;

  /// 同 [summaryHour] 的分钟部分。
  final int summaryMinute;

  /// 术语表：纠正转写中的专有名词拼写，随文字稿一起发给大模型。
  final List<String> glossary;

  /// 大模型（Claude 协议 / Anthropic Messages API 兼容接口）的 baseUrl 与模型名；
  /// 均由用户自行填入（baseUrl 需带 `/v1`），不预填任何厂商端点；API key 存 SecretStore。
  final String llmBaseUrl;

  final String llmModel;

  /// 录音片段的正式转写是否优先走远程 ASR 服务（用户自部署的 Qwen3-ASR）。
  ///
  /// 默认关闭（不预填端点，音频不出设备是默认事实）。开启且 [asrBaseUrl] 非空时，
  /// 音频会上传到用户自有端点，请求失败自动回退本机模型；关闭后完全本机转写。
  final bool asrRemoteEnabled;

  /// 远程 ASR 服务的根地址（请求发到 `{baseUrl}/v1/asr`）；API key 存 SecretStore。
  final String asrBaseUrl;

  /// 录制中实时字幕的识别来源：`local`（本机 streaming-zipformer 模型，默认）
  /// 或 `remote`（经 WebSocket 流式推送到 [asrBaseUrl] 指向的自部署服务）。
  /// 未知值按 `local` 口径处理（引擎侧只认 `remote`）。
  final String liveAsrSource;

  /// 是否把每日总结推送到飞书（App Secret 存 SecretStore）。
  final bool feishuEnabled;

  final String feishuAppId;

  final String feishuReceiveId;

  /// `open_id` / `user_id` / `chat_id` / `email`。
  final String feishuReceiveIdType;

  /// 原始音频保留天数。
  final int rawRetentionDays;

  /// 降噪音频保留天数。文字稿与总结永久保留。
  final int denoisedRetentionDays;

  /// 「最近删除」片段保留天数（1–90）；到期连文字带音频彻底删除。
  final int trashRetentionDays;

  /// 磁盘剩余空间低于此值（MB）时暂停录音。
  final int minFreeSpaceMb;

  /// 自动触发的后处理是否仅在充电时执行（手动「立即处理」不受限）。
  final bool processOnlyWhenCharging;

  /// 当晚还没有录音时是否发温和提醒（21:30 检查一次，本地通知）。
  ///
  /// 老数据无此字段时回落到 true（默认开）。
  final bool streakReminderEnabled;

  /// 开机（登录）自启。
  final bool launchAtStartup;

  /// 界面语言是否跟随系统。
  final bool followSystemLocale;

  /// 手动选择的语言（`zh` / `en`），followSystemLocale=false 时生效。
  final String languageTag;

  /// 主色调变体（灯下誊写 / 月浸靛青）；亮暗仍跟随系统。
  final AppThemeVariant themeVariant;

  /// 首次启动引导是否已完成。
  final bool onboardingDone;

  AppSettings copyWith({
    int? silenceTimeoutMinutes,
    int? summaryHour,
    int? summaryMinute,
    List<String>? glossary,
    String? llmBaseUrl,
    String? llmModel,
    bool? asrRemoteEnabled,
    String? asrBaseUrl,
    String? liveAsrSource,
    bool? feishuEnabled,
    String? feishuAppId,
    String? feishuReceiveId,
    String? feishuReceiveIdType,
    int? rawRetentionDays,
    int? denoisedRetentionDays,
    int? trashRetentionDays,
    int? minFreeSpaceMb,
    bool? processOnlyWhenCharging,
    bool? streakReminderEnabled,
    bool? launchAtStartup,
    bool? followSystemLocale,
    String? languageTag,
    AppThemeVariant? themeVariant,
    bool? onboardingDone,
  }) => AppSettings(
    silenceTimeoutMinutes: silenceTimeoutMinutes ?? this.silenceTimeoutMinutes,
    summaryHour: summaryHour ?? this.summaryHour,
    summaryMinute: summaryMinute ?? this.summaryMinute,
    glossary: glossary ?? this.glossary,
    llmBaseUrl: llmBaseUrl ?? this.llmBaseUrl,
    llmModel: llmModel ?? this.llmModel,
    asrRemoteEnabled: asrRemoteEnabled ?? this.asrRemoteEnabled,
    asrBaseUrl: asrBaseUrl ?? this.asrBaseUrl,
    liveAsrSource: liveAsrSource ?? this.liveAsrSource,
    feishuEnabled: feishuEnabled ?? this.feishuEnabled,
    feishuAppId: feishuAppId ?? this.feishuAppId,
    feishuReceiveId: feishuReceiveId ?? this.feishuReceiveId,
    feishuReceiveIdType: feishuReceiveIdType ?? this.feishuReceiveIdType,
    rawRetentionDays: rawRetentionDays ?? this.rawRetentionDays,
    denoisedRetentionDays: denoisedRetentionDays ?? this.denoisedRetentionDays,
    trashRetentionDays: trashRetentionDays ?? this.trashRetentionDays,
    minFreeSpaceMb: minFreeSpaceMb ?? this.minFreeSpaceMb,
    processOnlyWhenCharging: processOnlyWhenCharging ?? this.processOnlyWhenCharging,
    streakReminderEnabled: streakReminderEnabled ?? this.streakReminderEnabled,
    launchAtStartup: launchAtStartup ?? this.launchAtStartup,
    followSystemLocale: followSystemLocale ?? this.followSystemLocale,
    languageTag: languageTag ?? this.languageTag,
    themeVariant: themeVariant ?? this.themeVariant,
    onboardingDone: onboardingDone ?? this.onboardingDone,
  );

  factory AppSettings.fromJson(Map<String, Object?> json) {
    const d = AppSettings();
    T pick<T>(String key, T fallback) => json[key] is T ? json[key] as T : fallback;
    final g = json['glossary'];
    return AppSettings(
      silenceTimeoutMinutes: pick('silenceTimeoutMinutes', d.silenceTimeoutMinutes),
      summaryHour: pick('summaryHour', d.summaryHour),
      summaryMinute: pick('summaryMinute', d.summaryMinute),
      glossary: g is List
          ? [
              for (final item in g)
                if (item is String) item,
            ]
          : d.glossary,
      llmBaseUrl: pick('llmBaseUrl', d.llmBaseUrl),
      llmModel: pick('llmModel', d.llmModel),
      asrRemoteEnabled: pick('asrRemoteEnabled', d.asrRemoteEnabled),
      asrBaseUrl: pick('asrBaseUrl', d.asrBaseUrl),
      liveAsrSource: pick('liveAsrSource', d.liveAsrSource),
      feishuEnabled: pick('feishuEnabled', d.feishuEnabled),
      feishuAppId: pick('feishuAppId', d.feishuAppId),
      feishuReceiveId: pick('feishuReceiveId', d.feishuReceiveId),
      feishuReceiveIdType: pick('feishuReceiveIdType', d.feishuReceiveIdType),
      rawRetentionDays: pick('rawRetentionDays', d.rawRetentionDays),
      denoisedRetentionDays: pick('denoisedRetentionDays', d.denoisedRetentionDays),
      trashRetentionDays: pick('trashRetentionDays', d.trashRetentionDays),
      minFreeSpaceMb: pick('minFreeSpaceMb', d.minFreeSpaceMb),
      processOnlyWhenCharging: pick('processOnlyWhenCharging', d.processOnlyWhenCharging),
      streakReminderEnabled: pick('streakReminderEnabled', d.streakReminderEnabled),
      launchAtStartup: pick('launchAtStartup', d.launchAtStartup),
      followSystemLocale: pick('followSystemLocale', d.followSystemLocale),
      languageTag: pick('languageTag', d.languageTag),
      themeVariant: AppThemeVariant.fromName(pick<String?>('themeVariant', null)),
      onboardingDone: pick('onboardingDone', d.onboardingDone),
    );
  }

  Map<String, Object?> toJson() => {
    'silenceTimeoutMinutes': silenceTimeoutMinutes,
    'summaryHour': summaryHour,
    'summaryMinute': summaryMinute,
    'glossary': glossary,
    'llmBaseUrl': llmBaseUrl,
    'llmModel': llmModel,
    'asrRemoteEnabled': asrRemoteEnabled,
    'asrBaseUrl': asrBaseUrl,
    'liveAsrSource': liveAsrSource,
    'feishuEnabled': feishuEnabled,
    'feishuAppId': feishuAppId,
    'feishuReceiveId': feishuReceiveId,
    'feishuReceiveIdType': feishuReceiveIdType,
    'rawRetentionDays': rawRetentionDays,
    'denoisedRetentionDays': denoisedRetentionDays,
    'trashRetentionDays': trashRetentionDays,
    'minFreeSpaceMb': minFreeSpaceMb,
    'processOnlyWhenCharging': processOnlyWhenCharging,
    'streakReminderEnabled': streakReminderEnabled,
    'launchAtStartup': launchAtStartup,
    'followSystemLocale': followSystemLocale,
    'languageTag': languageTag,
    'themeVariant': themeVariant.name,
    'onboardingDone': onboardingDone,
  };

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.silenceTimeoutMinutes == silenceTimeoutMinutes &&
      other.summaryHour == summaryHour &&
      other.summaryMinute == summaryMinute &&
      other.llmBaseUrl == llmBaseUrl &&
      other.llmModel == llmModel &&
      other.asrRemoteEnabled == asrRemoteEnabled &&
      other.asrBaseUrl == asrBaseUrl &&
      other.liveAsrSource == liveAsrSource &&
      other.feishuEnabled == feishuEnabled &&
      other.feishuAppId == feishuAppId &&
      other.feishuReceiveId == feishuReceiveId &&
      other.feishuReceiveIdType == feishuReceiveIdType &&
      other.rawRetentionDays == rawRetentionDays &&
      other.denoisedRetentionDays == denoisedRetentionDays &&
      other.trashRetentionDays == trashRetentionDays &&
      other.minFreeSpaceMb == minFreeSpaceMb &&
      other.processOnlyWhenCharging == processOnlyWhenCharging &&
      other.streakReminderEnabled == streakReminderEnabled &&
      other.launchAtStartup == launchAtStartup &&
      other.followSystemLocale == followSystemLocale &&
      other.languageTag == languageTag &&
      other.themeVariant == themeVariant &&
      other.onboardingDone == onboardingDone &&
      _listEquals(other.glossary, glossary);

  @override
  int get hashCode => Object.hashAll([
    silenceTimeoutMinutes,
    summaryHour,
    summaryMinute,
    Object.hashAll(glossary),
    llmBaseUrl,
    llmModel,
    asrRemoteEnabled,
    asrBaseUrl,
    liveAsrSource,
    feishuEnabled,
    feishuAppId,
    feishuReceiveId,
    feishuReceiveIdType,
    rawRetentionDays,
    denoisedRetentionDays,
    trashRetentionDays,
    minFreeSpaceMb,
    processOnlyWhenCharging,
    streakReminderEnabled,
    launchAtStartup,
    followSystemLocale,
    languageTag,
    themeVariant,
    onboardingDone,
  ]);

  @override
  String toString() => 'AppSettings(${toJson()})';

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
