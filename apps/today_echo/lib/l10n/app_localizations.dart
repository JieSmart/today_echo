import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('zh')];

  /// No description provided for @tabToday.
  ///
  /// In zh, this message translates to:
  /// **'今日'**
  String get tabToday;

  /// No description provided for @tabSummary.
  ///
  /// In zh, this message translates to:
  /// **'总结'**
  String get tabSummary;

  /// No description provided for @tabSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索'**
  String get tabSearch;

  /// No description provided for @tabSettings.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get tabSettings;

  /// No description provided for @recorderStopped.
  ///
  /// In zh, this message translates to:
  /// **'已停止'**
  String get recorderStopped;

  /// No description provided for @recorderListening.
  ///
  /// In zh, this message translates to:
  /// **'监听中'**
  String get recorderListening;

  /// No description provided for @recorderRecording.
  ///
  /// In zh, this message translates to:
  /// **'录音中'**
  String get recorderRecording;

  /// No description provided for @recorderPaused.
  ///
  /// In zh, this message translates to:
  /// **'已暂停'**
  String get recorderPaused;

  /// No description provided for @pauseReason.
  ///
  /// In zh, this message translates to:
  /// **'原因：{reason}'**
  String pauseReason(String reason);

  /// No description provided for @startListening.
  ///
  /// In zh, this message translates to:
  /// **'开始监听'**
  String get startListening;

  /// No description provided for @stopListening.
  ///
  /// In zh, this message translates to:
  /// **'停止监听'**
  String get stopListening;

  /// No description provided for @pendingSegments.
  ///
  /// In zh, this message translates to:
  /// **'还有 {count} 段待处理'**
  String pendingSegments(int count);

  /// No description provided for @processNow.
  ///
  /// In zh, this message translates to:
  /// **'立即处理'**
  String get processNow;

  /// No description provided for @elapsed.
  ///
  /// In zh, this message translates to:
  /// **'已录 {duration}'**
  String elapsed(String duration);

  /// No description provided for @prevDay.
  ///
  /// In zh, this message translates to:
  /// **'前一天'**
  String get prevDay;

  /// No description provided for @nextDay.
  ///
  /// In zh, this message translates to:
  /// **'后一天'**
  String get nextDay;

  /// No description provided for @pickDate.
  ///
  /// In zh, this message translates to:
  /// **'选择日期'**
  String get pickDate;

  /// No description provided for @emptyDay.
  ///
  /// In zh, this message translates to:
  /// **'这一天还没有录音'**
  String get emptyDay;

  /// No description provided for @statusRecorded.
  ///
  /// In zh, this message translates to:
  /// **'待处理'**
  String get statusRecorded;

  /// No description provided for @statusDenoised.
  ///
  /// In zh, this message translates to:
  /// **'已降噪'**
  String get statusDenoised;

  /// No description provided for @statusTranscribed.
  ///
  /// In zh, this message translates to:
  /// **'已转写'**
  String get statusTranscribed;

  /// No description provided for @statusFailed.
  ///
  /// In zh, this message translates to:
  /// **'失败'**
  String get statusFailed;

  /// No description provided for @segmentDetail.
  ///
  /// In zh, this message translates to:
  /// **'片段详情'**
  String get segmentDetail;

  /// No description provided for @play.
  ///
  /// In zh, this message translates to:
  /// **'播放'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In zh, this message translates to:
  /// **'暂停'**
  String get pause;

  /// No description provided for @originalAudio.
  ///
  /// In zh, this message translates to:
  /// **'原始'**
  String get originalAudio;

  /// No description provided for @denoisedAudio.
  ///
  /// In zh, this message translates to:
  /// **'降噪版'**
  String get denoisedAudio;

  /// No description provided for @playbackSpeed.
  ///
  /// In zh, this message translates to:
  /// **'倍速'**
  String get playbackSpeed;

  /// No description provided for @noTranscript.
  ///
  /// In zh, this message translates to:
  /// **'暂无文字稿'**
  String get noTranscript;

  /// No description provided for @playThisLine.
  ///
  /// In zh, this message translates to:
  /// **'播放此句'**
  String get playThisLine;

  /// No description provided for @speaker.
  ///
  /// In zh, this message translates to:
  /// **'说话人 {n}'**
  String speaker(int n);

  /// No description provided for @noAudioFile.
  ///
  /// In zh, this message translates to:
  /// **'找不到音频文件'**
  String get noAudioFile;

  /// No description provided for @regenerate.
  ///
  /// In zh, this message translates to:
  /// **'重新生成'**
  String get regenerate;

  /// No description provided for @generateNow.
  ///
  /// In zh, this message translates to:
  /// **'立即生成'**
  String get generateNow;

  /// No description provided for @openFeishu.
  ///
  /// In zh, this message translates to:
  /// **'查看飞书文档'**
  String get openFeishu;

  /// No description provided for @emptySummaryTitle.
  ///
  /// In zh, this message translates to:
  /// **'今天还没有总结'**
  String get emptySummaryTitle;

  /// No description provided for @emptySummaryHint.
  ///
  /// In zh, this message translates to:
  /// **'在设置里配置大模型后，可以在这里为当天生成一份总结。'**
  String get emptySummaryHint;

  /// No description provided for @generating.
  ///
  /// In zh, this message translates to:
  /// **'正在生成总结…'**
  String get generating;

  /// No description provided for @generateFailed.
  ///
  /// In zh, this message translates to:
  /// **'生成失败：{error}'**
  String generateFailed(String error);

  /// No description provided for @searchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索文字稿…'**
  String get searchHint;

  /// No description provided for @searchEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有找到相关内容'**
  String get searchEmpty;

  /// No description provided for @searchTooShort.
  ///
  /// In zh, this message translates to:
  /// **'请输入至少 1 个字符'**
  String get searchTooShort;

  /// No description provided for @sectionRecording.
  ///
  /// In zh, this message translates to:
  /// **'录音'**
  String get sectionRecording;

  /// No description provided for @sectionSummary.
  ///
  /// In zh, this message translates to:
  /// **'总结'**
  String get sectionSummary;

  /// No description provided for @sectionGlossary.
  ///
  /// In zh, this message translates to:
  /// **'术语表'**
  String get sectionGlossary;

  /// No description provided for @sectionLlm.
  ///
  /// In zh, this message translates to:
  /// **'大模型'**
  String get sectionLlm;

  /// No description provided for @sectionFeishu.
  ///
  /// In zh, this message translates to:
  /// **'飞书'**
  String get sectionFeishu;

  /// No description provided for @sectionStorage.
  ///
  /// In zh, this message translates to:
  /// **'存储'**
  String get sectionStorage;

  /// No description provided for @sectionModel.
  ///
  /// In zh, this message translates to:
  /// **'模型'**
  String get sectionModel;

  /// No description provided for @sectionLanguage.
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get sectionLanguage;

  /// No description provided for @sectionPrivacy.
  ///
  /// In zh, this message translates to:
  /// **'隐私'**
  String get sectionPrivacy;

  /// No description provided for @silenceTimeout.
  ///
  /// In zh, this message translates to:
  /// **'静音停止时长'**
  String get silenceTimeout;

  /// No description provided for @minutes.
  ///
  /// In zh, this message translates to:
  /// **'{n} 分钟'**
  String minutes(int n);

  /// No description provided for @summaryTime.
  ///
  /// In zh, this message translates to:
  /// **'总结时间'**
  String get summaryTime;

  /// No description provided for @glossaryHint.
  ///
  /// In zh, this message translates to:
  /// **'输入术语并回车添加'**
  String get glossaryHint;

  /// No description provided for @addTerm.
  ///
  /// In zh, this message translates to:
  /// **'添加术语'**
  String get addTerm;

  /// No description provided for @delete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get delete;

  /// No description provided for @llmBaseUrl.
  ///
  /// In zh, this message translates to:
  /// **'服务地址'**
  String get llmBaseUrl;

  /// No description provided for @llmModel.
  ///
  /// In zh, this message translates to:
  /// **'模型名'**
  String get llmModel;

  /// No description provided for @llmApiKey.
  ///
  /// In zh, this message translates to:
  /// **'API Key'**
  String get llmApiKey;

  /// No description provided for @save.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get save;

  /// No description provided for @feishuEnabled.
  ///
  /// In zh, this message translates to:
  /// **'启用飞书推送'**
  String get feishuEnabled;

  /// No description provided for @feishuAppId.
  ///
  /// In zh, this message translates to:
  /// **'App ID'**
  String get feishuAppId;

  /// No description provided for @feishuAppSecret.
  ///
  /// In zh, this message translates to:
  /// **'App Secret'**
  String get feishuAppSecret;

  /// No description provided for @feishuReceiveId.
  ///
  /// In zh, this message translates to:
  /// **'接收人 ID'**
  String get feishuReceiveId;

  /// No description provided for @feishuReceiveIdType.
  ///
  /// In zh, this message translates to:
  /// **'接收人类型'**
  String get feishuReceiveIdType;

  /// No description provided for @keepOriginalDays.
  ///
  /// In zh, this message translates to:
  /// **'原始音频保留天数'**
  String get keepOriginalDays;

  /// No description provided for @keepDenoisedDays.
  ///
  /// In zh, this message translates to:
  /// **'降噪音频保留天数'**
  String get keepDenoisedDays;

  /// No description provided for @minFreeSpace.
  ///
  /// In zh, this message translates to:
  /// **'最小剩余空间（MB）'**
  String get minFreeSpace;

  /// No description provided for @chargeOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅充电时处理'**
  String get chargeOnly;

  /// No description provided for @launchAtStartup.
  ///
  /// In zh, this message translates to:
  /// **'开机自启'**
  String get launchAtStartup;

  /// No description provided for @ignoreBatteryOptimization.
  ///
  /// In zh, this message translates to:
  /// **'忽略电池优化（部分国产 ROM 需要白名单才能稳定后台监听）'**
  String get ignoreBatteryOptimization;

  /// No description provided for @ignoreBatteryOptimizationAction.
  ///
  /// In zh, this message translates to:
  /// **'去设置开启'**
  String get ignoreBatteryOptimizationAction;

  /// No description provided for @followSystemLocale.
  ///
  /// In zh, this message translates to:
  /// **'语言跟随系统'**
  String get followSystemLocale;

  /// No description provided for @modelReady.
  ///
  /// In zh, this message translates to:
  /// **'模型已就绪'**
  String get modelReady;

  /// No description provided for @modelMissing.
  ///
  /// In zh, this message translates to:
  /// **'模型未下载'**
  String get modelMissing;

  /// No description provided for @downloadModels.
  ///
  /// In zh, this message translates to:
  /// **'下载模型'**
  String get downloadModels;

  /// No description provided for @downloadingModel.
  ///
  /// In zh, this message translates to:
  /// **'正在下载 {model}…'**
  String downloadingModel(String model);

  /// No description provided for @privacyNote.
  ///
  /// In zh, this message translates to:
  /// **'录音仅保存在本机；只有文字稿会被发送给你配置的大模型。'**
  String get privacyNote;

  /// No description provided for @settingsSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存'**
  String get settingsSaved;

  /// No description provided for @onboardingWelcome.
  ///
  /// In zh, this message translates to:
  /// **'欢迎使用'**
  String get onboardingWelcome;

  /// No description provided for @onboardingNext.
  ///
  /// In zh, this message translates to:
  /// **'下一步'**
  String get onboardingNext;

  /// No description provided for @onboardingBack.
  ///
  /// In zh, this message translates to:
  /// **'上一步'**
  String get onboardingBack;

  /// No description provided for @onboardingDone.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get onboardingDone;

  /// No description provided for @onboardingPrivacyTitle.
  ///
  /// In zh, this message translates to:
  /// **'隐私说明'**
  String get onboardingPrivacyTitle;

  /// No description provided for @onboardingPrivacyBody.
  ///
  /// In zh, this message translates to:
  /// **'所有录音只保存在你的设备上。App 只会把转写出的文字发送给你自己配置的大模型，用于生成每日总结。'**
  String get onboardingPrivacyBody;

  /// No description provided for @onboardingMicTitle.
  ///
  /// In zh, this message translates to:
  /// **'麦克风权限'**
  String get onboardingMicTitle;

  /// No description provided for @onboardingMicBody.
  ///
  /// In zh, this message translates to:
  /// **'自动录音需要麦克风权限。系统会弹出授权对话框，请选择允许。'**
  String get onboardingMicBody;

  /// No description provided for @onboardingMicGranted.
  ///
  /// In zh, this message translates to:
  /// **'麦克风已授权'**
  String get onboardingMicGranted;

  /// No description provided for @onboardingRequestMic.
  ///
  /// In zh, this message translates to:
  /// **'授权麦克风'**
  String get onboardingRequestMic;

  /// No description provided for @onboardingNotificationGranted.
  ///
  /// In zh, this message translates to:
  /// **'通知已开启'**
  String get onboardingNotificationGranted;

  /// No description provided for @onboardingModelTitle.
  ///
  /// In zh, this message translates to:
  /// **'下载模型'**
  String get onboardingModelTitle;

  /// No description provided for @onboardingModelBody.
  ///
  /// In zh, this message translates to:
  /// **'语音识别、说话人分离与降噪都在本机离线完成，首次使用需要下载模型包。'**
  String get onboardingModelBody;

  /// No description provided for @onboardingModelReady.
  ///
  /// In zh, this message translates to:
  /// **'模型已就绪'**
  String get onboardingModelReady;

  /// No description provided for @onboardingStart.
  ///
  /// In zh, this message translates to:
  /// **'开始使用'**
  String get onboardingStart;

  /// No description provided for @close.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get close;

  /// No description provided for @cancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel;

  /// No description provided for @ok.
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get ok;

  /// No description provided for @copyLink.
  ///
  /// In zh, this message translates to:
  /// **'复制链接'**
  String get copyLink;

  /// No description provided for @copied.
  ///
  /// In zh, this message translates to:
  /// **'已复制到剪贴板'**
  String get copied;

  /// No description provided for @summaryLinkTitle.
  ///
  /// In zh, this message translates to:
  /// **'飞书云文档链接'**
  String get summaryLinkTitle;

  /// No description provided for @languageChinese.
  ///
  /// In zh, this message translates to:
  /// **'中文'**
  String get languageChinese;

  /// No description provided for @languageEnglish.
  ///
  /// In zh, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageManual.
  ///
  /// In zh, this message translates to:
  /// **'手动选择语言'**
  String get languageManual;

  /// No description provided for @loading.
  ///
  /// In zh, this message translates to:
  /// **'加载中…'**
  String get loading;

  /// No description provided for @loadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载失败'**
  String get loadFailed;

  /// No description provided for @retry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retry;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
