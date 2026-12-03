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
  String get tabSort => 'Sort';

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
  String get finishSegment => 'Finish segment';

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
  String get prevMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String get openMainWindow => 'Open main window';

  @override
  String get hudTranscriptPlaceholder =>
      'Recording starts on speech; live captions appear while recording';

  @override
  String get hudPinOnTooltip => 'Float on top';

  @override
  String get hudPinOffTooltip => 'Stop floating on top';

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
  String get noDenoisedHint => 'No denoised version; using the original recording';

  @override
  String get playbackSpeed => 'Speed';

  @override
  String get noTranscript => 'No transcript yet';

  @override
  String get timelineDragHint => 'Drag to seek';

  @override
  String get playThisLine => 'Play this line';

  @override
  String speaker(int n) {
    return 'Speaker $n';
  }

  @override
  String speakerCount(int n) {
    return '$n people';
  }

  @override
  String get regenerate => 'Regenerate';

  @override
  String get generateNow => 'Generate now';

  @override
  String get openFeishu => 'View on Feishu';

  @override
  String get generating => 'Generating summary…';

  @override
  String get searchHint => 'Search transcripts…';

  @override
  String get searchEmpty => 'No results';

  @override
  String searchHitCount(int count) {
    return '$count matches';
  }

  @override
  String searchExpandHits(int count) {
    return 'Show all $count matches';
  }

  @override
  String get searchCollapseHits => 'Collapse';

  @override
  String get searchLoadMore => 'Load more';

  @override
  String get searchNoMore => 'No more results';

  @override
  String get searchIncludeTrashed => 'Include recently deleted';

  @override
  String get settingsCategoryCapture => 'Recording & recognition';

  @override
  String get settingsCategorySummary => 'Summary & delivery';

  @override
  String get settingsCategoryData => 'Data & privacy';

  @override
  String get settingsCategoryAppearance => 'Appearance & language';

  @override
  String get settingsCategoryAbout => 'About';

  @override
  String get sectionRecording => 'Recording';

  @override
  String get sectionSummary => 'Summary';

  @override
  String get sectionGlossary => 'Glossary';

  @override
  String get sectionLlm => 'LLM Endpoint';

  @override
  String get llmProviderSectionDesc =>
      'Used for triage and summaries; only text is sent; credentials stay on this device';

  @override
  String get llmAddProvider => 'Add provider';

  @override
  String get llmProviderEmpty =>
      'No providers yet. Tap \"Add provider\" to enter your own LLM endpoint and key.';

  @override
  String get llmProviderName => 'Provider name';

  @override
  String get llmProviderNameHint => 'Optional; shows the host when empty';

  @override
  String get llmProtocol => 'Protocol';

  @override
  String get llmProtocolAnthropic => 'Anthropic';

  @override
  String get llmProtocolOpenAi => 'OpenAI compatible';

  @override
  String get llmProviderBaseUrl => 'Base URL';

  @override
  String get llmProviderBaseUrlDesc =>
      'Anthropic protocol needs /v1; it will be added automatically if missing';

  @override
  String get llmProviderApiKey => 'API Key';

  @override
  String get llmProviderApiKeyDesc => 'Kept on this device only';

  @override
  String llmProviderApiKeyMasked(String tail) {
    return 'Saved (••••$tail)';
  }

  @override
  String get llmTestConnection => 'Test connection';

  @override
  String get llmTestNeedFields => 'Fill in the base URL and API key, and pick a model first';

  @override
  String get llmTestRunning => 'Testing…';

  @override
  String get llmTestOk => 'Connection OK';

  @override
  String get llmFetchModels => 'Fetch models';

  @override
  String get llmFetchRunning => 'Fetching…';

  @override
  String llmFetchOk(int count) {
    return 'Fetched $count models, merged into the list';
  }

  @override
  String get llmModelsTitle => 'Models';

  @override
  String get llmAddModel => 'Add model manually';

  @override
  String get llmModelIdHint => 'Model id (e.g. claude-sonnet-4)';

  @override
  String get llmModelNameHint => 'Display name (optional)';

  @override
  String llmModelContext(int tokens) {
    return 'Context $tokens';
  }

  @override
  String get llmModelsEmpty => 'No models yet. Fetch the list or add one manually.';

  @override
  String get llmDeleteProvider => 'Delete provider';

  @override
  String get llmDeleteProviderConfirmTitle => 'Delete this provider?';

  @override
  String llmDeleteProviderConfirmBody(String name) {
    return 'The configuration and model list of \"$name\" will be removed; if it is assigned to summaries or triage, that assignment will be cleared.';
  }

  @override
  String get llmAssignSummary => 'Summary model';

  @override
  String get llmAssignJudge => 'Triage model';

  @override
  String get llmAssignNone => 'Not assigned';

  @override
  String get llmAssignDisabledProvider => ' (provider disabled)';

  @override
  String get llmProviderEnabled => 'Enabled';

  @override
  String get llmBackToList => 'Back to providers';

  @override
  String get llmEnabledTag => 'Off';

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
  String get sectionLogging => 'Logs';

  @override
  String get loggingDesc =>
      'Logs stay on this device. Lower levels record more; switch to Verbose temporarily when reproducing an issue.';

  @override
  String get logLevelTitle => 'Log level';

  @override
  String get logLevelDesc =>
      'Verbose/Debug record function entry, exit and timing; Info is the normal default';

  @override
  String get logLevelVerbose => 'Verbose';

  @override
  String get logLevelDebug => 'Debug';

  @override
  String get logLevelInfo => 'Info';

  @override
  String get logLevelWarning => 'Warning';

  @override
  String get logLevelError => 'Error';

  @override
  String get logLevelOff => 'Off';

  @override
  String get logConsoleTitle => 'Print to console';

  @override
  String get logConsoleDesc =>
      'Visible when launching the macOS app from a terminal; off by default in release';

  @override
  String get logAiExplainTitle => 'Explain crashes with my AI';

  @override
  String get logAiExplainDesc =>
      'On the next launch after a crash, send the sanitized error and recent logs to your configured model for a plain-language explanation';

  @override
  String get logRecentTitle => 'Recent logs';

  @override
  String get logRecentDesc => 'View the last 1000 log lines of this process; copyable';

  @override
  String get logRecentCountUnit => 'lines';

  @override
  String get logOpenDirTitle => 'Open log folder';

  @override
  String get logViewerTitle => 'Recent logs';

  @override
  String get logViewerEmpty => 'No logs yet';

  @override
  String get logCopyAll => 'Copy all';

  @override
  String get logPathCopied => 'Log path copied';

  @override
  String get inputDevice => 'Microphone';

  @override
  String get inputDeviceDesc => 'Applies the next time you start listening';

  @override
  String get inputDeviceSystemDefault => 'System default';

  @override
  String get inputDeviceRefresh => 'Refresh devices';

  @override
  String get inputDeviceLoadFailed => 'Could not read microphone list; keeping system default';

  @override
  String get inputDeviceEmpty => 'No devices found';

  @override
  String get silenceTimeout => 'Silence stop duration';

  @override
  String minutes(int n) {
    return '$n min';
  }

  @override
  String get summaryOnClickTitle => 'Generated only when you tap';

  @override
  String get summaryOnClickDesc =>
      'Nothing is generated on a timer, and no text leaves your device unless you ask.';

  @override
  String get glossaryHint => 'Type a term and press enter';

  @override
  String get glossaryDuplicate => 'This term is already in the list';

  @override
  String get addTerm => 'Add term';

  @override
  String get delete => 'Delete';

  @override
  String get sectionAsrRemote => 'Remote Transcription';

  @override
  String get asrRemoteEnabled => 'Enable remote transcription';

  @override
  String get asrRemoteDesc =>
      'Finished recordings are transcribed by your self-hosted Qwen3-ASR service first, falling back to on-device models on failure; audio is uploaded to the address below while enabled.';

  @override
  String get asrBaseUrl => 'Base URL';

  @override
  String get asrBaseUrlDesc => 'Root URL of your Qwen3-ASR service (endpoint: base URL + /v1/asr)';

  @override
  String get liveAsrSource => 'Live caption engine';

  @override
  String get liveAsrSourceDesc =>
      'Where live captions come from while recording: local (on-device model, default) or remote (streams audio to the service address below as you speak, reconnecting automatically; stable text may lag 1-2s).';

  @override
  String get liveAsrLocal => 'Local';

  @override
  String get liveAsrRemote => 'Remote';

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
  String get streakReminder => 'Reminder on empty evenings';

  @override
  String get streakReminderDesc =>
      'A gentle local notification at 21:30 if nothing has been recorded yet today.';

  @override
  String get launchAtStartup => 'Launch at startup';

  @override
  String get streakReminderTitle => 'Today Echo';

  @override
  String streakReminderBody(int count) {
    return 'Nothing recorded today yet — keep your $count-day streak going?';
  }

  @override
  String get ignoreBatteryOptimization =>
      'Ignore battery optimization (needed for reliable background listening on some Android ROMs)';

  @override
  String get followSystemLocale => 'Follow system language';

  @override
  String get modelReady => 'Models ready';

  @override
  String get settingsSaved => 'Saved';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingBack => 'Back';

  @override
  String get onboardingDone => 'Done';

  @override
  String get onboardingPrivacyTitle => 'Privacy';

  @override
  String get onboardingMicTitle => 'Microphone permission';

  @override
  String get onboardingMicGranted => 'Microphone granted';

  @override
  String get onboardingRequestMic => 'Grant microphone';

  @override
  String get onboardingStart => 'Get started';

  @override
  String get close => 'Close';

  @override
  String get cancel => 'Cancel';

  @override
  String get back => 'Back';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get copy => 'Copy';

  @override
  String get cut => 'Cut';

  @override
  String get dialog => 'Dialog';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get more => 'More';

  @override
  String get noSearchResults => 'No search results';

  @override
  String get paste => 'Paste';

  @override
  String get reset => 'Reset';

  @override
  String get select => 'Select';

  @override
  String get search => 'Search';

  @override
  String get selectAll => 'Select all';

  @override
  String get showLess => 'Show less';

  @override
  String get showMore => 'Show more';

  @override
  String get showPassword => 'Show password';

  @override
  String get sort => 'Sort';

  @override
  String get submit => 'Submit';

  @override
  String get ok => 'OK';

  @override
  String get copyLink => 'Copy link';

  @override
  String get copied => 'Copied to clipboard';

  @override
  String get summaryLinkTitle => 'Feishu document link';

  @override
  String get loading => 'Loading…';

  @override
  String get loadFailed => 'Failed to load';

  @override
  String get retry => 'Retry';

  @override
  String processFailed(String reason) {
    return 'Processing failed: $reason';
  }

  @override
  String get unknownError => 'unknown reason';

  @override
  String get purgeConfirmTitle => 'Delete permanently?';

  @override
  String get purgeConfirmBody => 'This clip\'s transcript and audio will be gone for good.';

  @override
  String get modelsTitle => 'On-device speech models';

  @override
  String get tierLow => 'Low';

  @override
  String get tierMedium => 'Medium';

  @override
  String get tierHigh => 'High';

  @override
  String get tierMax => 'Max';

  @override
  String get tierLowFull => 'Low · Paraformer small';

  @override
  String get tierMediumFull => 'Mid · SenseVoice';

  @override
  String get tierHighFull => 'High · Qwen3-ASR 0.6B';

  @override
  String get tierMaxFull => 'Max · Qwen3-ASR 1.7B';

  @override
  String get tierLowPoint1 => 'Smallest footprint, fast even on modest phones';

  @override
  String get tierLowPoint2 => 'Punctuation added by a separate model';

  @override
  String get tierLowPoint3 => 'For devices with tight storage';

  @override
  String get tierMediumPoint1 => 'Accurate and fast, with built-in punctuation';

  @override
  String get tierMediumPoint2 => 'Handles mixed Chinese and English (per upstream)';

  @override
  String get tierMediumPoint3 => 'A balanced pick for transcription and triage';

  @override
  String get tierHighPoint1 => 'Most accurate, supports glossary hotwords';

  @override
  String get tierHighPoint2 => 'Slower to transcribe';

  @override
  String get tierHighPoint3 => 'Needs more memory and space';

  @override
  String get tierMaxPoint1 => 'The most accurate 1.7B recognizer';

  @override
  String get tierMaxPoint2 => 'Keeps glossary hotwords';

  @override
  String get tierMaxPoint3 => 'Upgraded denoiser and speaker separation';

  @override
  String get tierMaxDetail => 'Best on desktop · Slower transcription, needs more memory';

  @override
  String get tierRecommended => 'Recommended';

  @override
  String get tierInstalled => 'Installed';

  @override
  String get envChecking => 'Checking…';

  @override
  String get envRecheck => 'Check again';

  @override
  String get envUnknown => 'Unknown';

  @override
  String get envNetworkDown => 'Neither download source is reachable. Check your connection.';

  @override
  String envMemChipOk(String size) {
    return 'Memory $size · plenty';
  }

  @override
  String envMemChipLow(String size) {
    return 'Memory $size · low';
  }

  @override
  String envDiskChipOk(String size) {
    return 'Free space $size · enough for any tier';
  }

  @override
  String envDiskChipLow(String size) {
    return 'Free space $size · low';
  }

  @override
  String envDiskBlocked(String need, String free) {
    return 'Not enough space: needs $need, only $free free';
  }

  @override
  String envSourceChip(String source) {
    return 'Download source picked automatically: $source';
  }

  @override
  String get sourceGithub => 'GitHub';

  @override
  String get sourceHfMirror => 'China mirror';

  @override
  String get sourceModelScope => 'ModelScope';

  @override
  String get ringDownloading => 'Downloading';

  @override
  String get ringVerifying => 'Verifying files';

  @override
  String get ringPaused => 'Paused';

  @override
  String get ringFailed => 'Download incomplete';

  @override
  String dlDownloading(String tier) {
    return 'Downloading $tier (resumable)';
  }

  @override
  String get dlDone => 'Download complete · sha256 verified';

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
  String get manifestTitle => 'Download contents';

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
  String get kindLiveAsr => 'Live captions';

  @override
  String get fileStateWaiting => 'Pending';

  @override
  String get fileStateDownloading => 'Downloading';

  @override
  String get fileStateVerifying => 'Verifying';

  @override
  String get fileStateDone => 'Done';

  @override
  String fileResumed(String received, String total) {
    return '$received of $total received';
  }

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
  String get liveAsrInstall => 'Download live caption model';

  @override
  String get liveTranscriptUnavailable =>
      'Live captions are off: model not installed. Complete it in Settings → Speech models.';

  @override
  String modelsCurrent(String tier) {
    return 'Current: $tier';
  }

  @override
  String get modelsNone => 'Not downloaded';

  @override
  String get statusLive => 'Recording · live transcript';

  @override
  String get statusProcessing => 'Processing';

  @override
  String get statusPending => 'To confirm';

  @override
  String get statusConfirmed => 'Confirmed · work';

  @override
  String get statusTrashed => 'Recently deleted';

  @override
  String get statusRetrying => 'Retrying';

  @override
  String get statusRetryPaused => 'Retry paused';

  @override
  String get sortTabPending => 'To confirm';

  @override
  String get sortTabTrash => 'Recently deleted';

  @override
  String get sortPendingEmpty => 'Nothing waiting for confirmation';

  @override
  String get sortTrashEmpty => 'Recently Deleted is empty';

  @override
  String get confirmClip => 'It\'s work, join summary';

  @override
  String get rejectClip => 'Not work';

  @override
  String get recoverClip => 'Recover to To confirm';

  @override
  String get retranscribeClip => 'Re-transcribe';

  @override
  String get retranscribing => 'Transcribing…';

  @override
  String retranscribeFailed(String error) {
    return 'Re-transcribe failed: $error';
  }

  @override
  String get deleteClipNow => 'Delete forever now';

  @override
  String get viewTranscript => 'View transcript';

  @override
  String get hideTranscript => 'Hide transcript';

  @override
  String daysLeftToPurge(int days) {
    return 'Text and audio purged in $days days';
  }

  @override
  String get todayFilterAll => 'All';

  @override
  String get todayFilterOk => 'Work';

  @override
  String get todayFilterPending => 'To confirm';

  @override
  String get todayFilterTrash => 'Recently deleted';

  @override
  String get todayOrderLatest => 'Latest first';

  @override
  String get todayOrderEarliest => 'Earliest first';

  @override
  String todaySummaryButton(int count) {
    return 'Summarize today ($count)';
  }

  @override
  String get todaySummaryButtonNoCount => 'Summarize today';

  @override
  String get viewDaySummary => 'View this day\'s summary';

  @override
  String todayHeadDate(int month, int day) {
    return '$month/$day';
  }

  @override
  String todaySubConfirmed(int confirmed, int pending) {
    return '$confirmed work clips confirmed · $pending awaiting you';
  }

  @override
  String get todayFilterEmpty => 'No clips in this filter yet';

  @override
  String todayStreakDays(int count) {
    return '$count-day recording streak';
  }

  @override
  String get sumEmptyTitle => 'No conversations recorded today';

  @override
  String get sumEmptyBody => 'No transcript to summarize; the model was not called.';

  @override
  String get sumBackToToday => 'Back to Today';

  @override
  String sumWillSend(int count) {
    return 'The transcripts of the following $count confirmed work clips will be sent to';
  }

  @override
  String get sumYourLlmSuffix => ' the LLM you configured:';

  @override
  String get sumGenerate => 'Generate today\'s summary';

  @override
  String get sumGenerateForDay => 'Generate this day\'s summary';

  @override
  String get sumRegenerateConfirmTitle => 'Regenerating replaces the current summary';

  @override
  String get sumRegenerateConfirmBody => 'The previous version won\'t be kept. Regenerate anyway?';

  @override
  String get sumSavedDbOnly => 'Local file write failed; content is kept in the database only';

  @override
  String get sumOnlyTrashedTitle => 'All clips from this day are in Recently Deleted';

  @override
  String get sumOnlyTrashedBody => 'Nothing to summarize. Restore the clips you need from Sort.';

  @override
  String sumStepAssemble(int count) {
    return 'Assembling today\'s transcripts ($count clips, in order)';
  }

  @override
  String get sumStepSend => 'Sending text to your configured LLM';

  @override
  String get sumStepSave => 'Generating the Markdown summary and saving locally';

  @override
  String get sumGenerating => 'Generating today\'s summary…';

  @override
  String get sumPrivacyTitle => 'What this request sends';

  @override
  String sumPrivacyYesText(int count, int words) {
    return '$count transcripts (about $words characters)';
  }

  @override
  String sumPrivacyYesGlossary(int count) {
    return 'Glossary of $count terms';
  }

  @override
  String get sumPrivacyNoAudio => 'Audio files (not a single byte)';

  @override
  String get sumPrivacyNoPath => 'File paths or any other local info';

  @override
  String get sumPrivacyOnce =>
      'The summary is generated once, only when you tap Summarize; it never runs automatically that day.';

  @override
  String sumTargetLlm(String model, String host) {
    return 'Target: $model @ $host (yours) · You\'ll be notified when it\'s done; otherwise it stays quiet.';
  }

  @override
  String sumSavedAt(String path) {
    return 'Saved locally · $path';
  }

  @override
  String get sumRegenerate => 'Regenerate';

  @override
  String get denoiseBannerTitle => 'Denoising runs on-device after each clip';

  @override
  String get diskBannerTitle => 'Low disk space, listening paused';

  @override
  String get diskBannerBody =>
      'Recorded content is untouched; transcripts and audio are intact. Listening resumes automatically after you free space or lower the threshold.';

  @override
  String get goAdjustThreshold => 'Adjust threshold';

  @override
  String get micPausedTitle => 'Microphone not allowed, listening not started';

  @override
  String get micPausedBody => 'Allow microphone access in System Settings, then tap Retry.';

  @override
  String get modelPausedTitle => 'On-device speech model not ready';

  @override
  String get modelPausedBody =>
      'Recording needs a complete model. Finish the download in Speech models, then retry.';

  @override
  String get goModels => 'Go to models';

  @override
  String get pausedBannerTitle => 'Listening paused';

  @override
  String get llmKeyMissingTitle => 'No model configured yet';

  @override
  String get llmKeyMissingBody =>
      'Classifying clips and writing summaries both need your own model endpoint. Enter the base URL (including /v1), model name, and API key in Settings first.';

  @override
  String get llmGoConfigure => 'Configure';

  @override
  String sumPendingClipsTitle(int count) {
    return '$count clips still need a decision';
  }

  @override
  String get sumPendingClipsBody =>
      'These clips haven\'t been sorted yet. Only clips you confirm will be included in this day\'s summary.';

  @override
  String get liveTranscribing =>
      'Live transcript · auto-ends after 3 quiet minutes, trailing silence trimmed';

  @override
  String get processingNote =>
      'Transcription done (live + full-pass), separating speakers on-device…';

  @override
  String get processingNote2 =>
      'Then it classifies the clip automatically; failed checks retry, undecided clips stay as maybe.';

  @override
  String get trashRetention => 'Keep Recently Deleted';

  @override
  String trashDaysUnit(int n) {
    return '$n days';
  }

  @override
  String get keepTrashDays => 'Recently Deleted retention (days)';

  @override
  String get privacyFlowMic => 'Microphone';

  @override
  String get privacyFlowMicDesc =>
      'Listens for voice; recording starts on speech, with the previous 5 seconds pre-recorded';

  @override
  String get privacyFlowLocalTitle => 'On this device';

  @override
  String get privacyFlowAudioOnlyHere => 'No third-party audio';

  @override
  String get privacyFlowLocalDesc =>
      'Denoise → live transcription → speaker separation, all on this device (denoising runs after each clip ends). Final transcription also runs on this device by default and can be switched to your self-hosted service in Settings; audio is kept on this device and expires automatically; classification and summary send text only.';

  @override
  String get privacyFlowLocalDescCompact =>
      'Denoise, live-transcribe and separate speakers on this device; final transcription is on-device by default (self-hosted optional); classification and summary send text only';

  @override
  String get privacyFlowOnlyText => 'Text only';

  @override
  String get privacyFlowWhenSummary => 'Classification per clip · summary on your tap';

  @override
  String get privacyFlowRemoteTitle => 'Your LLM';

  @override
  String get privacyFlowRemoteDesc =>
      'Receives only transcripts and the glossary — no audio, no file paths';

  @override
  String get privacyDenoisedAudio => 'Denoised audio';

  @override
  String speakerLabel(int n) {
    return 'Speaker $n';
  }

  @override
  String get searchTryLabel => 'Try:';

  @override
  String get searchSuggestions => 'contract,Jinzhong,miaoda,digital human,hiking,portrait license';

  @override
  String unitMB(int n) {
    return '$n MB';
  }

  @override
  String get playRecording => 'Play back';

  @override
  String get sectionPrivacyFull => 'Privacy · always in front of you';

  @override
  String get privacyReplayOnboarding => 'Replay the intro privacy walkthrough';

  @override
  String get onboardingAppTagline =>
      'A day of sound, echoed into words at night. It listens quietly and keeps only what matters for you.';

  @override
  String get onboardingTrashNote =>
      'Clips judged \"not work\" don\'t vanish — they go to Recently Deleted first, reversible within 30 days by default (1–90 in Settings). Transcripts and summaries are kept; audio is cleaned up per your retention policy.';

  @override
  String get onboardingPermIntro =>
      'Only the permissions we need; revoke any of them in system settings at any time.';

  @override
  String get onboardingPermMicDesc =>
      'For listening for voices. Recording starts only when speech is detected; the 5 seconds before are included';

  @override
  String get onboardingPermNotifDesc =>
      'Notifies only when a summary is ready, permission is needed, or disk space is low';

  @override
  String get onboardingPermNotifButton => 'Enable notifications';

  @override
  String get onboardingWindowNote =>
      'Closing the main window only hides it to the menu bar; recording continues. Only system idle sleep is prevented while recording — the screen can still turn off.';

  @override
  String get onboardingIKnow => 'Got it, continue';

  @override
  String get onboardingTimeHint => 'About 2 minutes ahead';

  @override
  String get onboardingStepPrivacy => 'Privacy';

  @override
  String get onboardingStepAuth => 'Permissions';

  @override
  String get onboardingStepModel => 'Model download';

  @override
  String get onboardingModelHeadline => 'Download the transcription model';

  @override
  String get onboardingModelLead =>
      'Transcription happens on this device — the model needs to be downloaded first.';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get themeVariant => 'Accent theme';

  @override
  String get glassModeTitle => 'Glass effect';

  @override
  String get glassModeDesc =>
      'Intensity of the liquid glass look; turning it off improves compatibility';

  @override
  String get glassModeOff => 'Off';

  @override
  String get glassModeStandard => 'Standard';

  @override
  String get glassModeUltra => 'Ultra';

  @override
  String get textSizeTitle => 'Text size';

  @override
  String get textSizeDesc => 'Scales all app text; follows the system when not set';

  @override
  String get textSizeFollowSystem => 'Follow system';

  @override
  String get textSizeSmall => 'Small';

  @override
  String get textSizeStandard => 'Standard';

  @override
  String get textSizeLarge => 'Large';

  @override
  String get textSizeExtraLarge => 'Extra large';

  @override
  String get settingsStoragePath => 'Data location';

  @override
  String get settingsStoragePathChange => 'Change…';

  @override
  String get storageMigrateTitle => 'Change data location';

  @override
  String get storageMigrateQuestion =>
      'Migrate existing data now? (recordings, transcripts, summaries and models — models can be several GB)';

  @override
  String get storageMigrateAndSwitch => 'Migrate & switch';

  @override
  String get storageSwitchOnly => 'Switch without migrating';

  @override
  String get storageMigrateProgress => 'Migrating data…';

  @override
  String get storageMigrateDoneTitle => 'Migration complete';

  @override
  String get storageMigrateDone =>
      'Migration complete. Restart the app to apply it. Nothing was deleted from the old location.';

  @override
  String get storageMigrateFailedTitle => 'Migration failed';

  @override
  String get storageMigrateFailed =>
      'Migration did not finish. Existing data is untouched and the current location is still in use.';

  @override
  String get storagePhasePreflight => 'Checking target location…';

  @override
  String get storagePhaseStopRecording => 'Stopping recording…';

  @override
  String get storagePhaseSnapshot => 'Snapshotting database…';

  @override
  String get storagePhaseVerify => 'Verifying migrated data…';

  @override
  String get storagePhasePointer => 'Writing location record…';

  @override
  String get storageRestartNow => 'Restart now';

  @override
  String get storageRestartManually => 'Automatic restart failed. Please quit and reopen the app.';

  @override
  String get storageTargetNotWritable => 'That folder is not writable. Choose another location.';

  @override
  String get storageTargetNotEnoughSpace =>
      'Not enough free space at the target location for the existing data.';

  @override
  String get storageTargetInvalid =>
      'The target path cannot be the current data folder itself, inside it, or contain it.';

  @override
  String get storageTargetNotEmpty =>
      'The target directory is not empty. Choose an empty directory.';

  @override
  String get storageChangeFailed => 'Changing the storage location failed. Please try again.';

  @override
  String get storagePreflightFailed => 'Storage checks failed. Migration was cancelled.';

  @override
  String get liveAsrSectionTitle => 'Live captions model';

  @override
  String get liveAsrSectionBody =>
      'For on-screen captions while recording. Not bundled with tiers — install one and restart listening to apply. Pseudo-live reuses the installed tier model, no download.';

  @override
  String get liveAsrOptZipformerXlargeName => 'Chinese flagship';

  @override
  String get liveAsrOptZipformerXlargeDesc =>
      'Newest Chinese model, most accurate; large, recommended on desktop.';

  @override
  String get liveAsrOptZipformerLargeName => 'Chinese light';

  @override
  String get liveAsrOptZipformerLargeDesc =>
      'Lighter sibling of the flagship, fastest; recommended on mobile.';

  @override
  String get liveAsrOptParaformerName => 'Chinese-English';

  @override
  String get liveAsrOptParaformerDesc => 'Bilingual; choose this if you need English.';

  @override
  String get liveAsrOptPseudoName => 'Pseudo-live · reuse tier model';

  @override
  String get liveAsrOptPseudoDesc =>
      'One sentence at a time, after you finish speaking; accuracy matches the installed tier. No extra download.';

  @override
  String get liveAsrInUse => 'In use';

  @override
  String get liveAsrSetUse => 'Use this';

  @override
  String get liveAsrDelete => 'Delete';

  @override
  String liveAsrDownload(Object size) {
    return 'Download · $size';
  }

  @override
  String get sumDailyView => 'Daily';

  @override
  String get sumWeeklyView => 'Weekly Echo';

  @override
  String sumWeeklyTitle(String range) {
    return 'Weekly Echo · $range';
  }

  @override
  String get sumWeeklyDesc =>
      'Gather this week\'s daily summaries into one. Generated only when you tap.';

  @override
  String get sumWeeklyEmpty => 'No weekly summary yet for this week.';

  @override
  String get sumWeeklyGenerate => 'Generate weekly echo';

  @override
  String get sumWeeklyRegenerate => 'Regenerate weekly echo';

  @override
  String get sumWeeklyGenerating => 'Generating…';

  @override
  String get sectionAbout => 'About';

  @override
  String get aboutVersion => 'Version';

  @override
  String get aboutCheckUpdate => 'Check for updates';

  @override
  String get aboutChecking => 'Checking…';

  @override
  String get aboutUpToDate => 'You\'re up to date';

  @override
  String aboutUpdateAvailable(String version) {
    return 'New version v$version available';
  }

  @override
  String get aboutDownloadInstall => 'Download & install';

  @override
  String get aboutDownloading => 'Downloading…';

  @override
  String aboutDownloadingPercent(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String get aboutCancel => 'Cancel';

  @override
  String get aboutInstall => 'Install';

  @override
  String get aboutReadyToInstall => 'Installer downloaded';

  @override
  String get aboutInstallHintAndroid =>
      'The system installer will ask you to allow installing from unknown sources; confirm to continue.';

  @override
  String get aboutInstallHintMac =>
      'Open the dmg and drag today_echo.app into Applications to finish; if macOS blocks the first launch, run xattr -cr /Applications/today_echo.app in Terminal.';

  @override
  String get aboutAllowUnknownSources =>
      'Allow TodayEcho to install unknown apps in System Settings, then come back and retry.';

  @override
  String get aboutRetry => 'Retry';

  @override
  String get aboutPrivacyNote =>
      'Update checks only request GitHub\'s public release list (sending the app version and platform); no recordings, transcripts, or file paths are uploaded.';

  @override
  String aboutBannerUpdate(String version) {
    return 'New version v$version available — see Settings';
  }

  @override
  String get aboutGithub => 'GitHub';

  @override
  String get changelogTitle => 'What\'s new';

  @override
  String changelogIntro(String version) {
    return 'Updated to v$version. Here\'s what changed:';
  }

  @override
  String get changelogDismiss => 'Got it';

  @override
  String get crashDialogTitle => 'Something went wrong last time';

  @override
  String get crashDialogIntro =>
      'Something went wrong last time. You can send this error report to the developer to help fix it.';

  @override
  String get crashDialogTime => 'Time';

  @override
  String get crashDialogVersion => 'Version';

  @override
  String get crashDialogError => 'Error';

  @override
  String get crashDialogDetailsTitle => 'Details';

  @override
  String get crashDialogShowDetails => 'Show details';

  @override
  String get crashDialogHideDetails => 'Hide details';

  @override
  String get crashDialogNoStack => '(no stack trace)';

  @override
  String get crashAiTitle => 'AI diagnosis';

  @override
  String get crashAiLoading => 'Asking your AI what went wrong…';

  @override
  String get crashAiPrivacy =>
      'Generated by your configured model for reference only; only the sanitized error and recent logs are sent.';

  @override
  String get crashDialogDismiss => 'Not now';

  @override
  String get crashDialogReport => 'Report';

  @override
  String get crashSubmittedTitle => 'Submitted';

  @override
  String get crashSubmittedBody =>
      'The crash bundle was uploaded as an attachment and the issue was created — view it on GitHub:';

  @override
  String get crashCopyLink => 'Copy link';

  @override
  String get crashResultOk => 'OK';

  @override
  String get crashCopiedTitle => 'Copied';

  @override
  String crashManualBody(Object path) {
    return 'Copied the bundle path and opened its location:\n$path';
  }

  @override
  String crashManualCopyOnly(Object path) {
    return 'Copied the bundle path, but could not open its location:\n$path';
  }

  @override
  String get crashManualFailedTitle => 'Could not submit';

  @override
  String crashManualFailed(Object path) {
    return 'The bundle was created at:\n$path';
  }
}
