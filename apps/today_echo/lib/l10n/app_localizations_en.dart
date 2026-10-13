// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tabToday => 'Today';

  @override
  String get tabSummary => 'Summary';

  @override
  String get tabSearch => 'Search';

  @override
  String get tabSettings => 'Settings';

  @override
  String get recorderStopped => 'Stopped';

  @override
  String get recorderListening => 'Listening';

  @override
  String get recorderRecording => 'Recording';

  @override
  String get recorderPaused => 'Paused';

  @override
  String pauseReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get startListening => 'Start listening';

  @override
  String get stopListening => 'Stop listening';

  @override
  String pendingSegments(int count) {
    return '$count segments pending';
  }

  @override
  String get processNow => 'Process now';

  @override
  String elapsed(String duration) {
    return 'Recorded $duration';
  }

  @override
  String get prevDay => 'Previous day';

  @override
  String get nextDay => 'Next day';

  @override
  String get pickDate => 'Pick a date';

  @override
  String get emptyDay => 'No recordings on this day';

  @override
  String get statusRecorded => 'Pending';

  @override
  String get statusDenoised => 'Denoised';

  @override
  String get statusTranscribed => 'Transcribed';

  @override
  String get statusFailed => 'Failed';

  @override
  String get segmentDetail => 'Segment detail';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get originalAudio => 'Original';

  @override
  String get denoisedAudio => 'Denoised';

  @override
  String get playbackSpeed => 'Speed';

  @override
  String get noTranscript => 'No transcript yet';

  @override
  String get playThisLine => 'Play this line';

  @override
  String speaker(int n) {
    return 'Speaker $n';
  }

  @override
  String get noAudioFile => 'Audio file not found';

  @override
  String get regenerate => 'Regenerate';

  @override
  String get generateNow => 'Generate now';

  @override
  String get openFeishu => 'View on Feishu';

  @override
  String get emptySummaryTitle => 'No summary yet';

  @override
  String get emptySummaryHint =>
      'Configure an LLM in Settings, then generate a daily summary here.';

  @override
  String get generating => 'Generating summary…';

  @override
  String generateFailed(String error) {
    return 'Generation failed: $error';
  }

  @override
  String get searchHint => 'Search transcripts…';

  @override
  String get searchEmpty => 'No results';

  @override
  String get searchTooShort => 'Enter at least 1 character';

  @override
  String get sectionRecording => 'Recording';

  @override
  String get sectionSummary => 'Summary';

  @override
  String get sectionGlossary => 'Glossary';

  @override
  String get sectionLlm => 'LLM';

  @override
  String get sectionFeishu => 'Feishu';

  @override
  String get sectionStorage => 'Storage';

  @override
  String get sectionModel => 'Models';

  @override
  String get sectionLanguage => 'Language';

  @override
  String get sectionPrivacy => 'Privacy';

  @override
  String get silenceTimeout => 'Silence stop duration';

  @override
  String minutes(int n) {
    return '$n min';
  }

  @override
  String get summaryTime => 'Summary time';

  @override
  String get glossaryHint => 'Type a term and press enter';

  @override
  String get addTerm => 'Add term';

  @override
  String get delete => 'Delete';

  @override
  String get llmBaseUrl => 'Base URL';

  @override
  String get llmModel => 'Model';

  @override
  String get llmApiKey => 'API Key';

  @override
  String get save => 'Save';

  @override
  String get feishuEnabled => 'Enable Feishu push';

  @override
  String get feishuAppId => 'App ID';

  @override
  String get feishuAppSecret => 'App Secret';

  @override
  String get feishuReceiveId => 'Receive ID';

  @override
  String get feishuReceiveIdType => 'Receive ID type';

  @override
  String get keepOriginalDays => 'Keep original (days)';

  @override
  String get keepDenoisedDays => 'Keep denoised (days)';

  @override
  String get minFreeSpace => 'Minimum free space (MB)';

  @override
  String get chargeOnly => 'Process only when charging';

  @override
  String get launchAtStartup => 'Launch at startup';

  @override
  String get ignoreBatteryOptimization =>
      'Ignore battery optimization (needed for reliable background listening on some Android ROMs)';

  @override
  String get ignoreBatteryOptimizationAction => 'Open settings';

  @override
  String get followSystemLocale => 'Follow system language';

  @override
  String get modelReady => 'Models ready';

  @override
  String get modelMissing => 'Models not downloaded';

  @override
  String get downloadModels => 'Download models';

  @override
  String downloadingModel(String model) {
    return 'Downloading $model…';
  }

  @override
  String get privacyNote =>
      'Recordings stay on this device. Only transcripts are sent to the LLM you configure.';

  @override
  String get settingsSaved => '已保存';

  @override
  String get onboardingWelcome => 'Welcome';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingBack => 'Back';

  @override
  String get onboardingDone => 'Done';

  @override
  String get onboardingPrivacyTitle => 'Privacy';

  @override
  String get onboardingPrivacyBody =>
      'All recordings stay on your device. Only the transcribed text is sent to the LLM you configure, to generate daily summaries.';

  @override
  String get onboardingMicTitle => 'Microphone permission';

  @override
  String get onboardingMicBody =>
      'Automatic recording needs microphone access. Please allow it in the system dialog.';

  @override
  String get onboardingMicGranted => 'Microphone granted';

  @override
  String get onboardingRequestMic => 'Grant microphone';

  @override
  String get onboardingNotificationGranted => 'Notifications enabled';

  @override
  String get onboardingModelTitle => 'Download models';

  @override
  String get onboardingModelBody =>
      'Speech recognition, speaker diarization and denoising all run offline on this device. Model packages are downloaded on first use.';

  @override
  String get onboardingModelReady => 'Models ready';

  @override
  String get onboardingStart => 'Get started';

  @override
  String get close => 'Close';

  @override
  String get cancel => 'Cancel';

  @override
  String get ok => 'OK';

  @override
  String get copyLink => 'Copy link';

  @override
  String get copied => 'Copied to clipboard';

  @override
  String get summaryLinkTitle => 'Feishu document link';

  @override
  String get languageChinese => '中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageManual => 'Choose language manually';

  @override
  String get loading => 'Loading…';

  @override
  String get loadFailed => 'Failed to load';

  @override
  String get retry => 'Retry';

  @override
  String get modelsTitle => 'On-device speech models';

  @override
  String get modelsSubtitle =>
      'Recordings are transcribed on this device. Download the models once and work offline.';

  @override
  String get modelsPrivacy => 'Audio never leaves this device';

  @override
  String get tierLow => 'Low';

  @override
  String get tierMedium => 'Medium';

  @override
  String get tierHigh => 'High';

  @override
  String get tierLowDesc =>
      'Smallest and fastest, good on budget phones; punctuation added by a separate model.';

  @override
  String get tierMediumDesc =>
      'Accurate and fast, built-in punctuation, handles mixed Chinese and English.';

  @override
  String get tierHighDesc =>
      'Most accurate, uses your glossary for names and terms; large and slower.';

  @override
  String get tierRecommended => 'Recommended';

  @override
  String get tierInstalled => 'Installed';

  @override
  String get tierGlossary => 'Glossary support';

  @override
  String get qualityLabel => 'Quality';

  @override
  String downloadSize(String size) {
    return 'Download $size';
  }

  @override
  String diskSize(String size) {
    return 'Uses $size';
  }

  @override
  String get envTitle => 'Environment check';

  @override
  String get envChecking => 'Checking…';

  @override
  String get envRecheck => 'Check again';

  @override
  String get envNetwork => 'Network';

  @override
  String get envDisk => 'Free space';

  @override
  String get envMemory => 'Memory';

  @override
  String get envSystem => 'System';

  @override
  String get envUnknown => 'Unknown';

  @override
  String envNetworkOk(String source) {
    return '$source reachable';
  }

  @override
  String get envNetworkReachable => 'reachable';

  @override
  String get envNetworkDown => 'Neither download source is reachable. Check your connection.';

  @override
  String envDiskFree(String size) {
    return '$size free';
  }

  @override
  String envDiskBlocked(String need, String free) {
    return 'Not enough space: needs $need, only $free free';
  }

  @override
  String get envDiskLow => 'Less than 5 GB will be left for recordings';

  @override
  String get envMemoryLow => 'Low memory: the Low tier is recommended';

  @override
  String get sourceGithub => 'GitHub';

  @override
  String get sourceHfMirror => 'China mirror';

  @override
  String get ringChecking => 'Checking environment';

  @override
  String get ringReady => 'Ready';

  @override
  String get ringDownloading => 'Downloading';

  @override
  String get ringVerifying => 'Verifying files';

  @override
  String get ringPaused => 'Paused';

  @override
  String get ringDone => 'Models ready';

  @override
  String get ringFailed => 'Download incomplete';

  @override
  String ringBytes(String received, String total) {
    return '$received / $total';
  }

  @override
  String ringSpeed(String speed, String eta) {
    return '$speed · $eta left';
  }

  @override
  String get ringEtaUnknown => 'Estimating time left';

  @override
  String startDownload(String size) {
    return 'Download $size';
  }

  @override
  String switchTier(String tier, String size) {
    return 'Switch to $tier · $size';
  }

  @override
  String get pauseDownload => 'Pause';

  @override
  String get resumeDownload => 'Resume';

  @override
  String get retryDownload => 'Retry';

  @override
  String get switchNote =>
      'The old tier is removed after the new one finishes. Transcription keeps using it until then.';

  @override
  String get filesTitle => 'Files';

  @override
  String get kindVad => 'Voice detection';

  @override
  String get kindAsr => 'Speech recognition';

  @override
  String get kindPunctuation => 'Punctuation';

  @override
  String get kindSegmentation => 'Speaker segmentation';

  @override
  String get kindSpeaker => 'Voiceprint';

  @override
  String get kindDenoise => 'Noise reduction';

  @override
  String get modelsManage => 'Manage';

  @override
  String modelsCurrent(String tier) {
    return 'Current: $tier';
  }

  @override
  String get modelsNone => 'Not downloaded';
}
