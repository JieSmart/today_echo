// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get tabToday => '今天';

  @override
  String get tabSort => '归置';

  @override
  String get tabSummary => '总结';

  @override
  String get tabSearch => '搜索';

  @override
  String get tabSettings => '设置';

  @override
  String get recorderStopped => '已停止';

  @override
  String get recorderListening => '监听中';

  @override
  String get recorderRecording => '录音中';

  @override
  String get recorderPaused => '已暂停';

  @override
  String pauseReason(String reason) {
    return '原因：$reason';
  }

  @override
  String get startListening => '开始监听';

  @override
  String get stopListening => '停止监听';

  @override
  String get finishSegment => '结束本段';

  @override
  String pendingSegments(int count) {
    return '还有 $count 段待处理';
  }

  @override
  String get processNow => '立即处理';

  @override
  String elapsed(String duration) {
    return '已录 $duration';
  }

  @override
  String get prevDay => '前一天';

  @override
  String get nextDay => '后一天';

  @override
  String get pickDate => '选择日期';

  @override
  String get prevMonth => '上个月';

  @override
  String get nextMonth => '下个月';

  @override
  String get openMainWindow => '打开主窗口';

  @override
  String get hudTranscriptPlaceholder => '检测到人声会自动开始录音，实时字幕随录音显示';

  @override
  String get hudPinOnTooltip => '悬浮置顶';

  @override
  String get hudPinOffTooltip => '取消置顶';

  @override
  String get emptyDay => '这一天还没有录音';

  @override
  String get statusRecorded => '待处理';

  @override
  String get statusDenoised => '已降噪';

  @override
  String get statusTranscribed => '已转写';

  @override
  String get statusFailed => '失败';

  @override
  String get segmentDetail => '片段详情';

  @override
  String get play => '播放';

  @override
  String get pause => '暂停';

  @override
  String get originalAudio => '原始';

  @override
  String get denoisedAudio => '降噪版';

  @override
  String get noDenoisedHint => '此片段无降噪版，已用原始录音';

  @override
  String get playbackSpeed => '倍速';

  @override
  String get noTranscript => '暂无文字稿';

  @override
  String get timelineDragHint => '拖动定位';

  @override
  String get playThisLine => '播放此句';

  @override
  String speaker(int n) {
    return '说话人 $n';
  }

  @override
  String speakerCount(int n) {
    return '$n 人';
  }

  @override
  String get regenerate => '重新生成';

  @override
  String get generateNow => '立即生成';

  @override
  String get openFeishu => '查看飞书文档';

  @override
  String get generating => '正在生成总结…';

  @override
  String get searchHint => '搜索文字稿…';

  @override
  String get searchEmpty => '没有找到相关内容';

  @override
  String searchHitCount(int count) {
    return '$count 处命中';
  }

  @override
  String searchExpandHits(int count) {
    return '展开全部 $count 处命中';
  }

  @override
  String get searchCollapseHits => '收起';

  @override
  String get searchLoadMore => '加载更多';

  @override
  String get searchNoMore => '没有更多结果了';

  @override
  String get searchIncludeTrashed => '包含最近删除';

  @override
  String get settingsCategoryCapture => '录音与识别';

  @override
  String get settingsCategorySummary => '总结与推送';

  @override
  String get settingsCategoryData => '数据与隐私';

  @override
  String get settingsCategoryAppearance => '外观与语言';

  @override
  String get settingsCategoryAbout => '关于';

  @override
  String get sectionRecording => '录音';

  @override
  String get sectionSummary => '总结';

  @override
  String get sectionGlossary => '术语表';

  @override
  String get sectionLlm => '大模型接口';

  @override
  String get llmProviderSectionDesc => '判定与总结共用，只发送文字；凭据只存在本机';

  @override
  String get llmAddProvider => '添加供应商';

  @override
  String get llmProviderEmpty => '还没有供应商。点「添加供应商」填入你自己配置的大模型接口地址与密钥。';

  @override
  String get llmProviderName => '供应商名称';

  @override
  String get llmProviderNameHint => '可选，留空显示地址域名';

  @override
  String get llmProtocol => '协议';

  @override
  String get llmProtocolAnthropic => 'Anthropic';

  @override
  String get llmProtocolOpenAi => 'OpenAI 兼容';

  @override
  String get llmProviderBaseUrl => '服务地址';

  @override
  String get llmProviderBaseUrlDesc => 'Anthropic 协议需带 /v1；漏写会自动补';

  @override
  String get llmProviderApiKey => 'API Key';

  @override
  String get llmProviderApiKeyDesc => '保存在本机，只在本机读取';

  @override
  String llmProviderApiKeyMasked(String tail) {
    return '已保存（••••$tail）';
  }

  @override
  String get llmTestConnection => '测试连接';

  @override
  String get llmTestNeedFields => '先填好服务地址、API Key，并选一个模型再测试';

  @override
  String get llmTestRunning => '正在测试…';

  @override
  String get llmTestOk => '连接成功';

  @override
  String get llmFetchModels => '拉取模型列表';

  @override
  String get llmFetchRunning => '正在拉取…';

  @override
  String llmFetchOk(int count) {
    return '已拉到 $count 个模型，已并入列表';
  }

  @override
  String get llmModelsTitle => '模型';

  @override
  String get llmAddModel => '手动添加模型';

  @override
  String get llmModelIdHint => '模型 id（如 claude-sonnet-4）';

  @override
  String get llmModelNameHint => '显示名（可选）';

  @override
  String llmModelContext(int tokens) {
    return '上下文 $tokens';
  }

  @override
  String get llmModelsEmpty => '还没有模型。点「拉取模型列表」自动获取，或手动添加。';

  @override
  String get llmDeleteProvider => '删除供应商';

  @override
  String get llmDeleteProviderConfirmTitle => '删除这个供应商？';

  @override
  String llmDeleteProviderConfirmBody(String name) {
    return '「$name」的配置与模型列表会一并删除；若它正被总结或判定使用，对应指派会清空。';
  }

  @override
  String get llmAssignSummary => '总结模型';

  @override
  String get llmAssignJudge => '判定模型';

  @override
  String get llmAssignNone => '未指派';

  @override
  String get llmAssignDisabledProvider => '（供应商已停用）';

  @override
  String get llmProviderEnabled => '启用';

  @override
  String get llmBackToList => '返回供应商列表';

  @override
  String get llmEnabledTag => '停用';

  @override
  String get sectionFeishu => '飞书';

  @override
  String get sectionStorage => '存储';

  @override
  String get sectionModel => '模型';

  @override
  String get sectionLanguage => '语言';

  @override
  String get sectionPrivacy => '隐私';

  @override
  String get sectionLogging => '日志';

  @override
  String get loggingDesc => '日志只存本机。等级越低记录越多；出现问题时临时调到「详细」再复现。';

  @override
  String get logLevelTitle => '日志等级';

  @override
  String get logLevelDesc => '详细/调试会记录函数进出与耗时，平时用信息即可';

  @override
  String get logLevelVerbose => '详细';

  @override
  String get logLevelDebug => '调试';

  @override
  String get logLevelInfo => '信息';

  @override
  String get logLevelWarning => '警告';

  @override
  String get logLevelError => '错误';

  @override
  String get logLevelOff => '关闭';

  @override
  String get logConsoleTitle => '打印到控制台';

  @override
  String get logConsoleDesc => '从终端启动 macOS 版时可直接看到日志；release 默认关闭';

  @override
  String get logAiExplainTitle => '崩溃后用我的 AI 解释原因';

  @override
  String get logAiExplainDesc => '下次启动发现崩溃时，把脱敏后的错误与最近日志发给你配置的大模型，生成一段大白话说明';

  @override
  String get logRecentTitle => '最近日志';

  @override
  String get logRecentDesc => '查看本进程最近 1000 条日志，可复制';

  @override
  String get logRecentCountUnit => '条';

  @override
  String get logOpenDirTitle => '打开日志文件夹';

  @override
  String get logViewerTitle => '最近日志';

  @override
  String get logViewerEmpty => '还没有日志';

  @override
  String get logCopyAll => '复制全部';

  @override
  String get logPathCopied => '日志路径已复制';

  @override
  String get inputDevice => '麦克风';

  @override
  String get inputDeviceDesc => '选择输入设备，下次开始监听生效';

  @override
  String get inputDeviceSystemDefault => '系统默认';

  @override
  String get inputDeviceRefresh => '刷新设备';

  @override
  String get inputDeviceLoadFailed => '无法读取麦克风列表，已保留系统默认';

  @override
  String get inputDeviceEmpty => '没有找到可用设备';

  @override
  String get silenceTimeout => '静音停止时长';

  @override
  String minutes(int n) {
    return '$n 分钟';
  }

  @override
  String get summaryOnClickTitle => '只在你点击时生成';

  @override
  String get summaryOnClickDesc => '不会定时自动生成，也不会在你看不到的时候把文字发出去。';

  @override
  String get glossaryHint => '输入术语并回车添加';

  @override
  String get glossaryDuplicate => '这个术语已经在列表里了';

  @override
  String get addTerm => '添加术语';

  @override
  String get delete => '删除';

  @override
  String get sectionAsrRemote => '远程转写';

  @override
  String get asrRemoteEnabled => '启用远程转写';

  @override
  String get asrRemoteDesc => '录音的正式转写优先发给远程 Qwen3-ASR 服务，失败自动回退本机模型；开启后音频会上传到下面的地址。';

  @override
  String get asrBaseUrl => '服务地址';

  @override
  String get asrBaseUrlDesc => 'Qwen3-ASR 服务根地址，转写接口为 服务地址 + /v1/asr';

  @override
  String get liveAsrSource => '实时字幕引擎';

  @override
  String get liveAsrSourceDesc =>
      '录制中字幕的识别来源：本地识别（本机模型，默认）或远程识别（边录边把音频流式推送到下面的服务地址，断线自动重连，稳定出字晚 1~2 秒属正常）。';

  @override
  String get liveAsrLocal => '本地识别';

  @override
  String get liveAsrRemote => '远程识别';

  @override
  String get save => '保存';

  @override
  String get feishuEnabled => '启用飞书推送';

  @override
  String get feishuAppId => 'App ID';

  @override
  String get feishuAppSecret => 'App Secret';

  @override
  String get feishuReceiveId => '接收人 ID';

  @override
  String get feishuReceiveIdType => '接收人类型';

  @override
  String get keepOriginalDays => '原始音频保留天数';

  @override
  String get keepDenoisedDays => '降噪音频保留天数';

  @override
  String get minFreeSpace => '最小剩余空间（MB）';

  @override
  String get chargeOnly => '仅充电时处理';

  @override
  String get streakReminder => '当晚无录音提醒';

  @override
  String get streakReminderDesc => '晚上 21:30 还没有录音时发一条本地通知，温和提醒一次，不打扰。';

  @override
  String get launchAtStartup => '开机自启';

  @override
  String get streakReminderTitle => '今日回响';

  @override
  String streakReminderBody(int count) {
    return '今天还没有录音，连续记录 $count 天要保持吗？';
  }

  @override
  String get ignoreBatteryOptimization => '忽略电池优化（部分国产 ROM 需要白名单才能稳定后台监听）';

  @override
  String get followSystemLocale => '语言跟随系统';

  @override
  String get modelReady => '模型已就绪';

  @override
  String get settingsSaved => '已保存';

  @override
  String get onboardingNext => '下一步';

  @override
  String get onboardingBack => '上一步';

  @override
  String get onboardingDone => '完成';

  @override
  String get onboardingPrivacyTitle => '隐私说明';

  @override
  String get onboardingMicTitle => '麦克风权限';

  @override
  String get onboardingMicGranted => '麦克风已授权';

  @override
  String get onboardingRequestMic => '授权麦克风';

  @override
  String get onboardingStart => '开始使用';

  @override
  String get close => '关闭';

  @override
  String get cancel => '取消';

  @override
  String get back => '返回';

  @override
  String get clearSearch => '清除搜索';

  @override
  String get copy => '复制';

  @override
  String get cut => '剪切';

  @override
  String get dialog => '对话框';

  @override
  String get hidePassword => '隐藏密码';

  @override
  String get more => '更多';

  @override
  String get noSearchResults => '无搜索结果';

  @override
  String get paste => '粘贴';

  @override
  String get reset => '重置';

  @override
  String get select => '选择';

  @override
  String get search => '搜索';

  @override
  String get selectAll => '全选';

  @override
  String get showLess => '收起';

  @override
  String get showMore => '展开';

  @override
  String get showPassword => '显示密码';

  @override
  String get sort => '排序';

  @override
  String get submit => '提交';

  @override
  String get ok => '确定';

  @override
  String get copyLink => '复制链接';

  @override
  String get copied => '已复制到剪贴板';

  @override
  String get summaryLinkTitle => '飞书云文档链接';

  @override
  String get loading => '加载中…';

  @override
  String get loadFailed => '加载失败';

  @override
  String get retry => '重试';

  @override
  String processFailed(String reason) {
    return '处理失败：$reason';
  }

  @override
  String get unknownError => '未知原因';

  @override
  String get purgeConfirmTitle => '立即彻底删除？';

  @override
  String get purgeConfirmBody => '这段文字稿与音频会被永久删除，无法恢复。';

  @override
  String get modelsTitle => '本机语音模型';

  @override
  String get tierLow => '低';

  @override
  String get tierMedium => '中';

  @override
  String get tierHigh => '高';

  @override
  String get tierMax => 'max';

  @override
  String get tierLowFull => '低档 · Paraformer small';

  @override
  String get tierMediumFull => '中档 · SenseVoice';

  @override
  String get tierHighFull => '高档 · Qwen3-ASR 0.6B';

  @override
  String get tierMaxFull => 'max 档 · Qwen3-ASR 1.7B';

  @override
  String get tierLowPoint1 => '最省空间，中低端手机也快';

  @override
  String get tierLowPoint2 => '标点由独立模型补上';

  @override
  String get tierLowPoint3 => '适合空间紧张的设备';

  @override
  String get tierMediumPoint1 => '准确、快，自带标点';

  @override
  String get tierMediumPoint2 => '中英混说友好（上游公开说法）';

  @override
  String get tierMediumPoint3 => '转写与判定平衡之选';

  @override
  String get tierHighPoint1 => '最准，支持术语表热词';

  @override
  String get tierHighPoint2 => '转写较慢';

  @override
  String get tierHighPoint3 => '需要较大内存与空间';

  @override
  String get tierMaxPoint1 => '最准的 1.7B 识别模型';

  @override
  String get tierMaxPoint2 => '保留术语表热词';

  @override
  String get tierMaxPoint3 => '降噪与说话人分离同档升级';

  @override
  String get tierMaxDetail => '桌面推荐 · 转写较慢，需要更大内存';

  @override
  String get tierRecommended => '推荐';

  @override
  String get tierInstalled => '已安装';

  @override
  String get envChecking => '正在检查…';

  @override
  String get envRecheck => '重新检查';

  @override
  String get envUnknown => '未知';

  @override
  String get envNetworkDown => '两个下载源都连不上，请检查网络';

  @override
  String envMemChipOk(String size) {
    return '内存 $size · 充足';
  }

  @override
  String envMemChipLow(String size) {
    return '内存 $size · 偏低';
  }

  @override
  String envDiskChipOk(String size) {
    return '剩余空间 $size · 足够安装任意档位';
  }

  @override
  String envDiskChipLow(String size) {
    return '剩余空间 $size · 偏低';
  }

  @override
  String envDiskBlocked(String need, String free) {
    return '空间不够：需要 $need，只剩 $free';
  }

  @override
  String envSourceChip(String source) {
    return '已自动选择下载源 $source';
  }

  @override
  String get sourceGithub => 'GitHub';

  @override
  String get sourceHfMirror => '国内镜像';

  @override
  String get sourceModelScope => 'ModelScope（魔搭）';

  @override
  String get ringDownloading => '正在下载';

  @override
  String get ringVerifying => '正在校验文件';

  @override
  String get ringPaused => '已暂停';

  @override
  String get ringFailed => '下载没有完成';

  @override
  String dlDownloading(String tier) {
    return '正在下载 $tier（支持断点续传）';
  }

  @override
  String get dlDone => '下载完成 · sha256 校验通过';

  @override
  String ringBytes(String received, String total) {
    return '$received / $total';
  }

  @override
  String ringSpeed(String speed, String eta) {
    return '$speed · 还剩 $eta';
  }

  @override
  String get ringEtaUnknown => '正在估算剩余时间';

  @override
  String get manifestTitle => '下载内容';

  @override
  String get kindVad => '人声检测';

  @override
  String get kindAsr => '语音识别';

  @override
  String get kindPunctuation => '标点';

  @override
  String get kindSegmentation => '说话人分段';

  @override
  String get kindSpeaker => '声纹';

  @override
  String get kindDenoise => '降噪';

  @override
  String get kindLiveAsr => '实时字幕';

  @override
  String get fileStateWaiting => '待下载';

  @override
  String get fileStateDownloading => '正在下载';

  @override
  String get fileStateVerifying => '校验中';

  @override
  String get fileStateDone => '已完成';

  @override
  String fileResumed(String received, String total) {
    return '已收 $received / 共 $total';
  }

  @override
  String startDownload(String size) {
    return '开始下载 $size';
  }

  @override
  String switchTier(String tier, String size) {
    return '切换到「$tier」· 下载 $size';
  }

  @override
  String get pauseDownload => '暂停';

  @override
  String get resumeDownload => '继续下载';

  @override
  String get retryDownload => '重试';

  @override
  String get switchNote => '新档下载完成后，旧档文件会自动删除；下载期间仍用旧档转写。';

  @override
  String get liveAsrInstall => '下载实时字幕模型';

  @override
  String get liveTranscriptUnavailable => '实时字幕未启用：模型未安装，可在「设置 → 本机语音模型」补全。';

  @override
  String modelsCurrent(String tier) {
    return '当前：$tier 档';
  }

  @override
  String get modelsNone => '尚未下载';

  @override
  String get statusLive => '录制中 · 实时转写';

  @override
  String get statusProcessing => '处理中';

  @override
  String get statusPending => '待确认';

  @override
  String get statusConfirmed => '已确认 · 正事';

  @override
  String get statusTrashed => '最近删除';

  @override
  String get statusRetrying => '重试中';

  @override
  String get statusRetryPaused => '已暂停重试';

  @override
  String get sortTabPending => '待确认';

  @override
  String get sortTabTrash => '最近删除';

  @override
  String get sortPendingEmpty => '没有待确认的片段了';

  @override
  String get sortTrashEmpty => '最近删除是空的';

  @override
  String get confirmClip => '是正事，参与总结';

  @override
  String get rejectClip => '不是正事';

  @override
  String get recoverClip => '恢复到「待确认」';

  @override
  String get retranscribeClip => '重新转写';

  @override
  String get retranscribing => '转写中…';

  @override
  String retranscribeFailed(String error) {
    return '重新转写失败：$error';
  }

  @override
  String get deleteClipNow => '立即彻底删除';

  @override
  String get viewTranscript => '查看文字稿';

  @override
  String get hideTranscript => '收起文字稿';

  @override
  String daysLeftToPurge(int days) {
    return '$days 天后连文字带音频彻底删除';
  }

  @override
  String get todayFilterAll => '全部';

  @override
  String get todayFilterOk => '正事';

  @override
  String get todayFilterPending => '待确认';

  @override
  String get todayFilterTrash => '最近删除';

  @override
  String get todayOrderLatest => '最近在前';

  @override
  String get todayOrderEarliest => '最早在前';

  @override
  String todaySummaryButton(int count) {
    return '总结今天（$count 段）';
  }

  @override
  String get todaySummaryButtonNoCount => '总结今天';

  @override
  String get viewDaySummary => '看这天的总结';

  @override
  String todayHeadDate(int month, int day) {
    return '$month月$day日';
  }

  @override
  String todaySubConfirmed(int confirmed, int pending) {
    return '已确认 $confirmed 段正事 · $pending 段待你确认';
  }

  @override
  String get todayFilterEmpty => '这个分类下暂时没有片段';

  @override
  String todayStreakDays(int count) {
    return '连续记录 $count 天';
  }

  @override
  String get sumEmptyTitle => '今天没有录到对话';

  @override
  String get sumEmptyBody => '没有可参与总结的文字稿，未调用模型。';

  @override
  String get sumBackToToday => '回「今天」看看';

  @override
  String sumWillSend(int count) {
    return '将把以下 $count 段已确认正事的文字稿发给';
  }

  @override
  String get sumYourLlmSuffix => '你自己配置的大模型：';

  @override
  String get sumGenerate => '生成本日总结';

  @override
  String get sumGenerateForDay => '补生成这天的总结';

  @override
  String get sumRegenerateConfirmTitle => '重新生成会覆盖当前总结';

  @override
  String get sumRegenerateConfirmBody => '上一版不会保留。确定要重新生成吗？';

  @override
  String get sumSavedDbOnly => '本地文件写入失败，内容只保存在数据库';

  @override
  String get sumOnlyTrashedTitle => '这天的片段都在最近删除';

  @override
  String get sumOnlyTrashedBody => '没有可参与总结的片段。可在「归置」里恢复需要的片段。';

  @override
  String sumStepAssemble(int count) {
    return '组装今天的文字稿（$count 段 · 按片段顺序）';
  }

  @override
  String get sumStepSend => '发送文字至你配置的大模型';

  @override
  String get sumStepSave => '生成 Markdown 总结并保存到本机';

  @override
  String get sumGenerating => '正在生成今日总结…';

  @override
  String get sumPrivacyTitle => '这次请求发送了什么';

  @override
  String sumPrivacyYesText(int count, int words) {
    return '$count 段文字稿（约 $words 字）';
  }

  @override
  String sumPrivacyYesGlossary(int count) {
    return '术语表 $count 个词';
  }

  @override
  String get sumPrivacyNoAudio => '音频文件（一个字节都没有）';

  @override
  String get sumPrivacyNoPath => '文件路径或其他本地信息';

  @override
  String get sumPrivacyOnce => '总结只在你点击「总结」时生成一次；当天不再自动运行。';

  @override
  String sumTargetLlm(String model, String host) {
    return '目标接口：$model @ $host（你的配置）· 总结生成后会通知你，平时保持安静。';
  }

  @override
  String sumSavedAt(String path) {
    return '已存至本机 · $path';
  }

  @override
  String get sumRegenerate => '重新生成';

  @override
  String get denoiseBannerTitle => '片段录完后会在本机降噪';

  @override
  String get diskBannerTitle => '剩余空间不足，监听已暂停';

  @override
  String get diskBannerBody => '已录内容不受影响，文字稿与音频都在。清理空间或调低阈值后会自动恢复监听。';

  @override
  String get goAdjustThreshold => '去调整阈值';

  @override
  String get micPausedTitle => '麦克风未授权，监听未开始';

  @override
  String get micPausedBody => '到系统设置里允许使用麦克风，然后点「重试」。';

  @override
  String get modelPausedTitle => '本机语音模型未就绪';

  @override
  String get modelPausedBody => '模型不完整时无法录音。到「本机语音模型」补全后重试。';

  @override
  String get goModels => '去模型页';

  @override
  String get pausedBannerTitle => '监听已暂停';

  @override
  String get llmKeyMissingTitle => '还没有配置大模型';

  @override
  String get llmKeyMissingBody => '判定每段是否正事、生成总结都需要你自己配置的大模型接口。请先在设置里填入端点地址（需带 /v1）、模型名与 API Key。';

  @override
  String get llmGoConfigure => '去配置';

  @override
  String sumPendingClipsTitle(int count) {
    return '有 $count 段还没确认';
  }

  @override
  String get sumPendingClipsBody => '这些片段还没归置。确认是正事后，才会参与这天的总结。';

  @override
  String get liveTranscribing => '实时转写中 · 连续 3 分钟无人说话将自动结束本段，并裁掉尾部静音';

  @override
  String get processingNote => '转写已完成（实时 + 整段兜底），正在本机区分说话人……';

  @override
  String get processingNote2 => '区分完成后会自动判定这段是否正事；判定失败会自动重试，未定论前按「疑似」暂存。';

  @override
  String get trashRetention => '最近删除保留';

  @override
  String trashDaysUnit(int n) {
    return '$n 天';
  }

  @override
  String get keepTrashDays => '最近删除保留天数';

  @override
  String get privacyFlowMic => '麦克风';

  @override
  String get privacyFlowMicDesc => '监听环境音，检测到人声才开始录，触发前 5 秒已预录';

  @override
  String get privacyFlowLocalTitle => '本机';

  @override
  String get privacyFlowAudioOnlyHere => '音频不出第三方';

  @override
  String get privacyFlowLocalDesc =>
      '降噪 → 实时转写 → 区分说话人，全部在本机完成（降噪在片段录完后进行）。正式转写默认也走本机模型，可在设置改发你自部署的识别服务；音频文件保存在本机、到期自动清理；判定与总结只发送文字。';

  @override
  String get privacyFlowLocalDescCompact => '降噪 · 实时转写 · 区分说话人在本机完成；正式转写默认本机、可选自部署服务，判定与总结只发送文字';

  @override
  String get privacyFlowOnlyText => '仅文字';

  @override
  String get privacyFlowWhenSummary => '判定每段自动 · 总结在你点击时';

  @override
  String get privacyFlowRemoteTitle => '你配置的大模型';

  @override
  String get privacyFlowRemoteDesc => '只收到文字稿和术语表——不含音频，也不含任何文件路径';

  @override
  String get privacyDenoisedAudio => '降噪后音频';

  @override
  String speakerLabel(int n) {
    return '说话人 $n';
  }

  @override
  String get searchTryLabel => '试一试：';

  @override
  String get searchSuggestions => '合同、晋中、妙搭、数字人、爬山、肖像授权';

  @override
  String unitMB(int n) {
    return '$n MB';
  }

  @override
  String get playRecording => '回放';

  @override
  String get sectionPrivacyFull => '隐私 · 一直在你眼前';

  @override
  String get privacyReplayOnboarding => '重看首启隐私说明';

  @override
  String get onboardingAppTagline => '一天的声音，在夜里回响成文字。它安安静静地听，只把正事留给你。';

  @override
  String get onboardingTrashNote =>
      '被判定「不是正事」的片段不会凭空消失——先进「最近删除」，默认 30 天内随时可反悔（可在设置里调 1–90 天）。文字稿与总结永久保留，音频按你的保留策略到期自动清理。';

  @override
  String get onboardingPermIntro => '只申请必要的权限，随时可以在系统设置里收回。';

  @override
  String get onboardingPermMicDesc => '用于监听人声。检测到说话才开始录，之前 5 秒也会补上';

  @override
  String get onboardingPermNotifDesc => '只在总结生成、需要授权或空间不足时提醒你';

  @override
  String get onboardingPermNotifButton => '开启通知';

  @override
  String get onboardingWindowNote => '关闭主窗口只会隐藏到菜单栏，录音不会中断；录音时只阻止系统空闲休眠，屏幕照常熄灭。';

  @override
  String get onboardingIKnow => '我知道了，继续';

  @override
  String get onboardingTimeHint => '接下来需要 2 分钟';

  @override
  String get onboardingStepPrivacy => '隐私说明';

  @override
  String get onboardingStepAuth => '授权';

  @override
  String get onboardingStepModel => '模型下载';

  @override
  String get onboardingModelHeadline => '下载转写模型';

  @override
  String get onboardingModelLead => '转写在本机完成，需要先把模型下载到这台设备。';

  @override
  String get sectionAppearance => '外观';

  @override
  String get themeVariant => '主色调';

  @override
  String get glassModeTitle => '玻璃档位';

  @override
  String get glassModeDesc => '液态玻璃效果的强度；关闭可提升兼容性';

  @override
  String get glassModeOff => '关';

  @override
  String get glassModeStandard => '标准';

  @override
  String get glassModeUltra => '超清';

  @override
  String get textSizeTitle => '文字大小';

  @override
  String get textSizeDesc => '放大全应用文字；「跟随系统」则用系统字号';

  @override
  String get textSizeFollowSystem => '跟随系统';

  @override
  String get textSizeSmall => '较小';

  @override
  String get textSizeStandard => '标准';

  @override
  String get textSizeLarge => '较大';

  @override
  String get textSizeExtraLarge => '特大';

  @override
  String get settingsStoragePath => '数据存储位置';

  @override
  String get settingsStoragePathChange => '更改…';

  @override
  String get storageMigrateTitle => '更改数据存储位置';

  @override
  String get storageMigrateQuestion => '是否立即迁移现有数据？（录音、文字稿、总结与模型，模型可能上 GB）';

  @override
  String get storageMigrateAndSwitch => '迁移并切换';

  @override
  String get storageSwitchOnly => '仅切换不迁移';

  @override
  String get storageMigrateProgress => '正在迁移数据…';

  @override
  String get storageMigrateDoneTitle => '迁移完成';

  @override
  String get storageMigrateDone => '迁移完成，重启应用后生效。原位置的数据未删除。';

  @override
  String get storageMigrateFailedTitle => '迁移失败';

  @override
  String get storageMigrateFailed => '迁移未完成，原数据不受影响，仍使用原位置。';

  @override
  String get storagePhasePreflight => '正在检查目标位置…';

  @override
  String get storagePhaseStopRecording => '正在停止录音…';

  @override
  String get storagePhaseSnapshot => '正在快照数据库…';

  @override
  String get storagePhaseVerify => '正在校验迁移结果…';

  @override
  String get storagePhasePointer => '正在写入位置记录…';

  @override
  String get storageRestartNow => '立即重启';

  @override
  String get storageRestartManually => '自动重启失败，请手动退出并重新打开应用。';

  @override
  String get storageTargetNotWritable => '该目录不可写，请换一个位置。';

  @override
  String get storageTargetNotEnoughSpace => '目标位置剩余空间不足，放不下现有数据。';

  @override
  String get storageTargetInvalid => '目标路径不能是当前数据目录本身、在其内部，或包含它。';

  @override
  String get storageTargetNotEmpty => '目标目录不是空的，请选择一个空目录。';

  @override
  String get storageChangeFailed => '更改存储路径失败，请重试。';

  @override
  String get storagePreflightFailed => '存储位置检查未通过，已取消迁移。';

  @override
  String get liveAsrSectionTitle => '实时字幕模型';

  @override
  String get liveAsrSectionBody => '录制中的实时字幕用，不随档位内置：选一款下载即自动启用，重开监听后生效；伪流式复用当前识别模型，无需下载。';

  @override
  String get liveAsrOptZipformerXlargeName => '中文旗舰';

  @override
  String get liveAsrOptZipformerXlargeDesc => '新一代中文大模型，识别最准；体积大，桌面推荐。';

  @override
  String get liveAsrOptZipformerLargeName => '中文轻快';

  @override
  String get liveAsrOptZipformerLargeDesc => '同代中文模型的轻量版，速度最快，随身推荐。';

  @override
  String get liveAsrOptParaformerName => '中英双语';

  @override
  String get liveAsrOptParaformerDesc => '中英混说友好，需要英文时选它。';

  @override
  String get liveAsrOptPseudoName => '伪流式 · 复用识别模型';

  @override
  String get liveAsrOptPseudoDesc => '说完一句出一句，字幕精度与识别档一致；无需额外下载。';

  @override
  String get liveAsrInUse => '使用中';

  @override
  String get liveAsrSetUse => '设为使用';

  @override
  String get liveAsrDelete => '删除';

  @override
  String liveAsrDownload(Object size) {
    return '下载 · $size';
  }

  @override
  String get sumDailyView => '每日';

  @override
  String get sumWeeklyView => '本周回响';

  @override
  String sumWeeklyTitle(String range) {
    return '本周回响 · $range';
  }

  @override
  String get sumWeeklyDesc => '把这一周每天的总结汇成一份，只在点击时生成。';

  @override
  String get sumWeeklyEmpty => '这一周还没有生成过总结。';

  @override
  String get sumWeeklyGenerate => '生成本周回响';

  @override
  String get sumWeeklyRegenerate => '重新生成本周回响';

  @override
  String get sumWeeklyGenerating => '正在生成…';

  @override
  String get sectionAbout => '关于';

  @override
  String get aboutVersion => '版本';

  @override
  String get aboutCheckUpdate => '检查更新';

  @override
  String get aboutChecking => '检查中…';

  @override
  String get aboutUpToDate => '已是最新版本';

  @override
  String aboutUpdateAvailable(String version) {
    return '发现新版本 v$version';
  }

  @override
  String get aboutDownloadInstall => '下载并安装';

  @override
  String get aboutDownloading => '正在下载…';

  @override
  String aboutDownloadingPercent(int percent) {
    return '正在下载 $percent%';
  }

  @override
  String get aboutCancel => '取消';

  @override
  String get aboutInstall => '安装';

  @override
  String get aboutReadyToInstall => '安装包已下载';

  @override
  String get aboutInstallHintAndroid => '系统安装器会要求允许安装未知来源应用；确认后按提示完成安装。';

  @override
  String get aboutInstallHintMac =>
      '打开 dmg 后，把 today_echo.app 拖入「应用程序」完成安装；首次打开若被系统拦截，可在终端执行 xattr -cr /Applications/today_echo.app 后再打开。';

  @override
  String get aboutAllowUnknownSources => '请在系统设置中允许「今日回响」安装未知来源应用，然后回来重试。';

  @override
  String get aboutRetry => '重试';

  @override
  String get aboutPrivacyNote => '检查更新只请求 GitHub 公开的版本列表（只发送应用版本与平台信息），不上传任何录音、文字或文件路径。';

  @override
  String aboutBannerUpdate(String version) {
    return '发现新版本 v$version，可在设置中查看';
  }

  @override
  String get aboutGithub => 'GitHub';

  @override
  String get changelogTitle => '版本更新';

  @override
  String changelogIntro(String version) {
    return '已更新到 v$version，以下是本次更新内容：';
  }

  @override
  String get changelogDismiss => '知道了';

  @override
  String get crashDialogTitle => '上次使用中出错了';

  @override
  String get crashDialogIntro => '上次使用中出错了，可以把这次错误报告发给开发者，帮助我们修好它。';

  @override
  String get crashDialogTime => '时间';

  @override
  String get crashDialogVersion => '版本';

  @override
  String get crashDialogError => '错误';

  @override
  String get crashDialogDetailsTitle => '详情';

  @override
  String get crashDialogShowDetails => '查看详情';

  @override
  String get crashDialogHideDetails => '收起详情';

  @override
  String get crashDialogNoStack => '（没有堆栈信息）';

  @override
  String get crashAiTitle => 'AI 推测的原因';

  @override
  String get crashAiLoading => '正在用你的 AI 分析原因…';

  @override
  String get crashAiPrivacy => '这段解释由你配置的大模型生成，仅作参考；发送的是脱敏后的错误与最近日志。';

  @override
  String get crashDialogDismiss => '不用了';

  @override
  String get crashDialogReport => '上报';

  @override
  String get crashSubmittedTitle => '已提交';

  @override
  String get crashSubmittedBody => '崩溃诊断包已作为附件上传，工单已创建，可以在 GitHub 查看：';

  @override
  String get crashCopyLink => '复制链接';

  @override
  String get crashResultOk => '好';

  @override
  String get crashCopiedTitle => '已复制';

  @override
  String crashManualBody(Object path) {
    return '已复制压缩包路径，并打开所在位置：\n$path';
  }

  @override
  String crashManualCopyOnly(Object path) {
    return '已复制压缩包路径，但没能打开所在位置：\n$path';
  }

  @override
  String get crashManualFailedTitle => '没能完成上报';

  @override
  String crashManualFailed(Object path) {
    return '压缩包已生成，路径：\n$path';
  }
}
