// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get tabToday => '今日';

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
  String get playbackSpeed => '倍速';

  @override
  String get noTranscript => '暂无文字稿';

  @override
  String get playThisLine => '播放此句';

  @override
  String speaker(int n) {
    return '说话人 $n';
  }

  @override
  String get noAudioFile => '找不到音频文件';

  @override
  String get regenerate => '重新生成';

  @override
  String get generateNow => '立即生成';

  @override
  String get openFeishu => '查看飞书文档';

  @override
  String get emptySummaryTitle => '今天还没有总结';

  @override
  String get emptySummaryHint => '在设置里配置大模型后，可以在这里为当天生成一份总结。';

  @override
  String get generating => '正在生成总结…';

  @override
  String generateFailed(String error) {
    return '生成失败：$error';
  }

  @override
  String get searchHint => '搜索文字稿…';

  @override
  String get searchEmpty => '没有找到相关内容';

  @override
  String get searchTooShort => '请输入至少 1 个字符';

  @override
  String get sectionRecording => '录音';

  @override
  String get sectionSummary => '总结';

  @override
  String get sectionGlossary => '术语表';

  @override
  String get sectionLlm => '大模型';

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
  String get silenceTimeout => '静音停止时长';

  @override
  String minutes(int n) {
    return '$n 分钟';
  }

  @override
  String get summaryTime => '总结时间';

  @override
  String get glossaryHint => '输入术语并回车添加';

  @override
  String get addTerm => '添加术语';

  @override
  String get delete => '删除';

  @override
  String get llmBaseUrl => '服务地址';

  @override
  String get llmModel => '模型名';

  @override
  String get llmApiKey => 'API Key';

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
  String get launchAtStartup => '开机自启';

  @override
  String get ignoreBatteryOptimization => '忽略电池优化（部分国产 ROM 需要白名单才能稳定后台监听）';

  @override
  String get ignoreBatteryOptimizationAction => '去设置开启';

  @override
  String get followSystemLocale => '语言跟随系统';

  @override
  String get modelReady => '模型已就绪';

  @override
  String get modelMissing => '模型未下载';

  @override
  String get downloadModels => '下载模型';

  @override
  String downloadingModel(String model) {
    return '正在下载 $model…';
  }

  @override
  String get privacyNote => '录音仅保存在本机；只有文字稿会被发送给你配置的大模型。';

  @override
  String get settingsSaved => '已保存';

  @override
  String get onboardingWelcome => '欢迎使用';

  @override
  String get onboardingNext => '下一步';

  @override
  String get onboardingBack => '上一步';

  @override
  String get onboardingDone => '完成';

  @override
  String get onboardingPrivacyTitle => '隐私说明';

  @override
  String get onboardingPrivacyBody => '所有录音只保存在你的设备上。App 只会把转写出的文字发送给你自己配置的大模型，用于生成每日总结。';

  @override
  String get onboardingMicTitle => '麦克风权限';

  @override
  String get onboardingMicBody => '自动录音需要麦克风权限。系统会弹出授权对话框，请选择允许。';

  @override
  String get onboardingMicGranted => '麦克风已授权';

  @override
  String get onboardingRequestMic => '授权麦克风';

  @override
  String get onboardingNotificationGranted => '通知已开启';

  @override
  String get onboardingModelTitle => '下载模型';

  @override
  String get onboardingModelBody => '语音识别、说话人分离与降噪都在本机离线完成，首次使用需要下载模型包。';

  @override
  String get onboardingModelReady => '模型已就绪';

  @override
  String get onboardingStart => '开始使用';

  @override
  String get close => '关闭';

  @override
  String get cancel => '取消';

  @override
  String get ok => '确定';

  @override
  String get copyLink => '复制链接';

  @override
  String get copied => '已复制到剪贴板';

  @override
  String get summaryLinkTitle => '飞书云文档链接';

  @override
  String get languageChinese => '中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageManual => '手动选择语言';

  @override
  String get loading => '加载中…';

  @override
  String get loadFailed => '加载失败';

  @override
  String get retry => '重试';

  @override
  String get modelsTitle => '本机语音模型';

  @override
  String get modelsSubtitle => '录音只在这台设备上转成文字，模型下载一次即可离线使用。';

  @override
  String get modelsPrivacy => '录音不出这台设备';

  @override
  String get tierLow => '低';

  @override
  String get tierMedium => '中';

  @override
  String get tierHigh => '高';

  @override
  String get tierLowDesc => '最省空间，中低端手机也快；标点由独立模型补上。';

  @override
  String get tierMediumDesc => '准确、快，自带标点，中英混说友好。';

  @override
  String get tierHighDesc => '最准，能用术语表认出专有名词；体积大、转写慢。';

  @override
  String get tierRecommended => '推荐';

  @override
  String get tierInstalled => '已安装';

  @override
  String get tierGlossary => '支持术语表';

  @override
  String get qualityLabel => '质量';

  @override
  String downloadSize(String size) {
    return '下载 $size';
  }

  @override
  String diskSize(String size) {
    return '占用 $size';
  }

  @override
  String get envTitle => '环境检查';

  @override
  String get envChecking => '正在检查…';

  @override
  String get envRecheck => '重新检查';

  @override
  String get envNetwork => '网络';

  @override
  String get envDisk => '剩余空间';

  @override
  String get envMemory => '内存';

  @override
  String get envSystem => '系统';

  @override
  String get envUnknown => '未知';

  @override
  String envNetworkOk(String source) {
    return '$source 可用';
  }

  @override
  String get envNetworkReachable => '可用';

  @override
  String get envNetworkDown => '两个下载源都连不上，请检查网络';

  @override
  String envDiskFree(String size) {
    return '$size 可用';
  }

  @override
  String envDiskBlocked(String need, String free) {
    return '空间不够：需要 $need，只剩 $free';
  }

  @override
  String get envDiskLow => '安装后剩余不到 5 GB，录音空间会比较紧张';

  @override
  String get envMemoryLow => '内存较小，建议选「低」档';

  @override
  String get sourceGithub => 'GitHub';

  @override
  String get sourceHfMirror => '国内镜像';

  @override
  String get ringChecking => '正在检查环境';

  @override
  String get ringReady => '准备就绪';

  @override
  String get ringDownloading => '正在下载';

  @override
  String get ringVerifying => '正在校验文件';

  @override
  String get ringPaused => '已暂停';

  @override
  String get ringDone => '模型已就绪';

  @override
  String get ringFailed => '下载没有完成';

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
  String get filesTitle => '文件';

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
  String get modelsManage => '管理';

  @override
  String modelsCurrent(String tier) {
    return '当前：$tier 档';
  }

  @override
  String get modelsNone => '尚未下载';
}
