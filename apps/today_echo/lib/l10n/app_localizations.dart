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
  /// **'今天'**
  String get tabToday;

  /// No description provided for @tabSort.
  ///
  /// In zh, this message translates to:
  /// **'归置'**
  String get tabSort;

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

  /// No description provided for @finishSegment.
  ///
  /// In zh, this message translates to:
  /// **'结束本段'**
  String get finishSegment;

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

  /// No description provided for @prevMonth.
  ///
  /// In zh, this message translates to:
  /// **'上个月'**
  String get prevMonth;

  /// No description provided for @nextMonth.
  ///
  /// In zh, this message translates to:
  /// **'下个月'**
  String get nextMonth;

  /// No description provided for @openMainWindow.
  ///
  /// In zh, this message translates to:
  /// **'打开主窗口'**
  String get openMainWindow;

  /// No description provided for @hudTranscriptPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'检测到人声会自动开始录音，实时字幕随录音显示'**
  String get hudTranscriptPlaceholder;

  /// HUD 窗口未置顶时右上角 pin 图标的悬停提示（点击后浮在其它窗口之上）。
  ///
  /// In zh, this message translates to:
  /// **'悬浮置顶'**
  String get hudPinOnTooltip;

  /// HUD 窗口置顶中时右上角 pin 图标的悬停提示（点击后回到普通窗口层）。
  ///
  /// In zh, this message translates to:
  /// **'取消置顶'**
  String get hudPinOffTooltip;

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

  /// No description provided for @noDenoisedHint.
  ///
  /// In zh, this message translates to:
  /// **'此片段无降噪版，已用原始录音'**
  String get noDenoisedHint;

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

  /// No description provided for @timelineDragHint.
  ///
  /// In zh, this message translates to:
  /// **'拖动定位'**
  String get timelineDragHint;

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

  /// No description provided for @speakerCount.
  ///
  /// In zh, this message translates to:
  /// **'{n} 人'**
  String speakerCount(int n);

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

  /// No description provided for @generating.
  ///
  /// In zh, this message translates to:
  /// **'正在生成总结…'**
  String get generating;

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

  /// No description provided for @searchHitCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 处命中'**
  String searchHitCount(int count);

  /// No description provided for @searchExpandHits.
  ///
  /// In zh, this message translates to:
  /// **'展开全部 {count} 处命中'**
  String searchExpandHits(int count);

  /// No description provided for @searchCollapseHits.
  ///
  /// In zh, this message translates to:
  /// **'收起'**
  String get searchCollapseHits;

  /// No description provided for @searchLoadMore.
  ///
  /// In zh, this message translates to:
  /// **'加载更多'**
  String get searchLoadMore;

  /// No description provided for @searchNoMore.
  ///
  /// In zh, this message translates to:
  /// **'没有更多结果了'**
  String get searchNoMore;

  /// No description provided for @searchIncludeTrashed.
  ///
  /// In zh, this message translates to:
  /// **'包含最近删除'**
  String get searchIncludeTrashed;

  /// No description provided for @settingsCategoryCapture.
  ///
  /// In zh, this message translates to:
  /// **'录音与识别'**
  String get settingsCategoryCapture;

  /// No description provided for @settingsCategorySummary.
  ///
  /// In zh, this message translates to:
  /// **'总结与推送'**
  String get settingsCategorySummary;

  /// No description provided for @settingsCategoryData.
  ///
  /// In zh, this message translates to:
  /// **'数据与隐私'**
  String get settingsCategoryData;

  /// No description provided for @settingsCategoryAppearance.
  ///
  /// In zh, this message translates to:
  /// **'外观与语言'**
  String get settingsCategoryAppearance;

  /// No description provided for @settingsCategoryAbout.
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get settingsCategoryAbout;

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
  /// **'大模型接口'**
  String get sectionLlm;

  /// No description provided for @llmProviderSectionDesc.
  ///
  /// In zh, this message translates to:
  /// **'判定与总结共用，只发送文字；凭据只存在本机'**
  String get llmProviderSectionDesc;

  /// No description provided for @llmAddProvider.
  ///
  /// In zh, this message translates to:
  /// **'添加供应商'**
  String get llmAddProvider;

  /// No description provided for @llmProviderEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有供应商。点「添加供应商」填入你自己配置的大模型接口地址与密钥。'**
  String get llmProviderEmpty;

  /// No description provided for @llmProviderName.
  ///
  /// In zh, this message translates to:
  /// **'供应商名称'**
  String get llmProviderName;

  /// No description provided for @llmProviderNameHint.
  ///
  /// In zh, this message translates to:
  /// **'可选，留空显示地址域名'**
  String get llmProviderNameHint;

  /// No description provided for @llmProtocol.
  ///
  /// In zh, this message translates to:
  /// **'协议'**
  String get llmProtocol;

  /// No description provided for @llmProtocolAnthropic.
  ///
  /// In zh, this message translates to:
  /// **'Anthropic'**
  String get llmProtocolAnthropic;

  /// No description provided for @llmProtocolOpenAi.
  ///
  /// In zh, this message translates to:
  /// **'OpenAI 兼容'**
  String get llmProtocolOpenAi;

  /// No description provided for @llmProviderBaseUrl.
  ///
  /// In zh, this message translates to:
  /// **'服务地址'**
  String get llmProviderBaseUrl;

  /// No description provided for @llmProviderBaseUrlDesc.
  ///
  /// In zh, this message translates to:
  /// **'Anthropic 协议需带 /v1；漏写会自动补'**
  String get llmProviderBaseUrlDesc;

  /// No description provided for @llmProviderApiKey.
  ///
  /// In zh, this message translates to:
  /// **'API Key'**
  String get llmProviderApiKey;

  /// No description provided for @llmProviderApiKeyDesc.
  ///
  /// In zh, this message translates to:
  /// **'保存在本机，只在本机读取'**
  String get llmProviderApiKeyDesc;

  /// No description provided for @llmProviderApiKeyMasked.
  ///
  /// In zh, this message translates to:
  /// **'已保存（••••{tail}）'**
  String llmProviderApiKeyMasked(String tail);

  /// No description provided for @llmTestConnection.
  ///
  /// In zh, this message translates to:
  /// **'测试连接'**
  String get llmTestConnection;

  /// No description provided for @llmTestNeedFields.
  ///
  /// In zh, this message translates to:
  /// **'先填好服务地址、API Key，并选一个模型再测试'**
  String get llmTestNeedFields;

  /// No description provided for @llmTestRunning.
  ///
  /// In zh, this message translates to:
  /// **'正在测试…'**
  String get llmTestRunning;

  /// No description provided for @llmTestOk.
  ///
  /// In zh, this message translates to:
  /// **'连接成功'**
  String get llmTestOk;

  /// No description provided for @llmFetchModels.
  ///
  /// In zh, this message translates to:
  /// **'拉取模型列表'**
  String get llmFetchModels;

  /// No description provided for @llmFetchRunning.
  ///
  /// In zh, this message translates to:
  /// **'正在拉取…'**
  String get llmFetchRunning;

  /// No description provided for @llmFetchOk.
  ///
  /// In zh, this message translates to:
  /// **'已拉到 {count} 个模型，已并入列表'**
  String llmFetchOk(int count);

  /// No description provided for @llmModelsTitle.
  ///
  /// In zh, this message translates to:
  /// **'模型'**
  String get llmModelsTitle;

  /// No description provided for @llmAddModel.
  ///
  /// In zh, this message translates to:
  /// **'手动添加模型'**
  String get llmAddModel;

  /// No description provided for @llmModelIdHint.
  ///
  /// In zh, this message translates to:
  /// **'模型 id（如 claude-sonnet-4）'**
  String get llmModelIdHint;

  /// No description provided for @llmModelNameHint.
  ///
  /// In zh, this message translates to:
  /// **'显示名（可选）'**
  String get llmModelNameHint;

  /// No description provided for @llmModelContext.
  ///
  /// In zh, this message translates to:
  /// **'上下文 {tokens}'**
  String llmModelContext(int tokens);

  /// No description provided for @llmModelsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有模型。点「拉取模型列表」自动获取，或手动添加。'**
  String get llmModelsEmpty;

  /// No description provided for @llmDeleteProvider.
  ///
  /// In zh, this message translates to:
  /// **'删除供应商'**
  String get llmDeleteProvider;

  /// No description provided for @llmDeleteProviderConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除这个供应商？'**
  String get llmDeleteProviderConfirmTitle;

  /// No description provided for @llmDeleteProviderConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」的配置与模型列表会一并删除；若它正被总结或判定使用，对应指派会清空。'**
  String llmDeleteProviderConfirmBody(String name);

  /// No description provided for @llmAssignSummary.
  ///
  /// In zh, this message translates to:
  /// **'总结模型'**
  String get llmAssignSummary;

  /// No description provided for @llmAssignJudge.
  ///
  /// In zh, this message translates to:
  /// **'判定模型'**
  String get llmAssignJudge;

  /// No description provided for @llmAssignNone.
  ///
  /// In zh, this message translates to:
  /// **'未指派'**
  String get llmAssignNone;

  /// No description provided for @llmAssignDisabledProvider.
  ///
  /// In zh, this message translates to:
  /// **'（供应商已停用）'**
  String get llmAssignDisabledProvider;

  /// No description provided for @llmProviderEnabled.
  ///
  /// In zh, this message translates to:
  /// **'启用'**
  String get llmProviderEnabled;

  /// No description provided for @llmBackToList.
  ///
  /// In zh, this message translates to:
  /// **'返回供应商列表'**
  String get llmBackToList;

  /// No description provided for @llmEnabledTag.
  ///
  /// In zh, this message translates to:
  /// **'停用'**
  String get llmEnabledTag;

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

  /// No description provided for @sectionLogging.
  ///
  /// In zh, this message translates to:
  /// **'日志'**
  String get sectionLogging;

  /// No description provided for @loggingDesc.
  ///
  /// In zh, this message translates to:
  /// **'日志只存本机。等级越低记录越多；出现问题时临时调到「详细」再复现。'**
  String get loggingDesc;

  /// No description provided for @logLevelTitle.
  ///
  /// In zh, this message translates to:
  /// **'日志等级'**
  String get logLevelTitle;

  /// No description provided for @logLevelDesc.
  ///
  /// In zh, this message translates to:
  /// **'详细/调试会记录函数进出与耗时，平时用信息即可'**
  String get logLevelDesc;

  /// No description provided for @logLevelVerbose.
  ///
  /// In zh, this message translates to:
  /// **'详细'**
  String get logLevelVerbose;

  /// No description provided for @logLevelDebug.
  ///
  /// In zh, this message translates to:
  /// **'调试'**
  String get logLevelDebug;

  /// No description provided for @logLevelInfo.
  ///
  /// In zh, this message translates to:
  /// **'信息'**
  String get logLevelInfo;

  /// No description provided for @logLevelWarning.
  ///
  /// In zh, this message translates to:
  /// **'警告'**
  String get logLevelWarning;

  /// No description provided for @logLevelError.
  ///
  /// In zh, this message translates to:
  /// **'错误'**
  String get logLevelError;

  /// No description provided for @logLevelOff.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get logLevelOff;

  /// No description provided for @logConsoleTitle.
  ///
  /// In zh, this message translates to:
  /// **'打印到控制台'**
  String get logConsoleTitle;

  /// No description provided for @logConsoleDesc.
  ///
  /// In zh, this message translates to:
  /// **'从终端启动 macOS 版时可直接看到日志；release 默认关闭'**
  String get logConsoleDesc;

  /// No description provided for @logAiExplainTitle.
  ///
  /// In zh, this message translates to:
  /// **'崩溃后用我的 AI 解释原因'**
  String get logAiExplainTitle;

  /// No description provided for @logAiExplainDesc.
  ///
  /// In zh, this message translates to:
  /// **'下次启动发现崩溃时，把脱敏后的错误与最近日志发给你配置的大模型，生成一段大白话说明'**
  String get logAiExplainDesc;

  /// No description provided for @logRecentTitle.
  ///
  /// In zh, this message translates to:
  /// **'最近日志'**
  String get logRecentTitle;

  /// No description provided for @logRecentDesc.
  ///
  /// In zh, this message translates to:
  /// **'查看本进程最近 1000 条日志，可复制'**
  String get logRecentDesc;

  /// No description provided for @logRecentCountUnit.
  ///
  /// In zh, this message translates to:
  /// **'条'**
  String get logRecentCountUnit;

  /// No description provided for @logOpenDirTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开日志文件夹'**
  String get logOpenDirTitle;

  /// No description provided for @logViewerTitle.
  ///
  /// In zh, this message translates to:
  /// **'最近日志'**
  String get logViewerTitle;

  /// No description provided for @logViewerEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有日志'**
  String get logViewerEmpty;

  /// No description provided for @logCopyAll.
  ///
  /// In zh, this message translates to:
  /// **'复制全部'**
  String get logCopyAll;

  /// No description provided for @logPathCopied.
  ///
  /// In zh, this message translates to:
  /// **'日志路径已复制'**
  String get logPathCopied;

  /// No description provided for @inputDevice.
  ///
  /// In zh, this message translates to:
  /// **'麦克风'**
  String get inputDevice;

  /// No description provided for @inputDeviceDesc.
  ///
  /// In zh, this message translates to:
  /// **'选择输入设备，下次开始监听生效'**
  String get inputDeviceDesc;

  /// No description provided for @inputDeviceSystemDefault.
  ///
  /// In zh, this message translates to:
  /// **'系统默认'**
  String get inputDeviceSystemDefault;

  /// No description provided for @inputDeviceRefresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新设备'**
  String get inputDeviceRefresh;

  /// No description provided for @inputDeviceLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取麦克风列表，已保留系统默认'**
  String get inputDeviceLoadFailed;

  /// No description provided for @inputDeviceEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有找到可用设备'**
  String get inputDeviceEmpty;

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

  /// No description provided for @summaryOnClickTitle.
  ///
  /// In zh, this message translates to:
  /// **'只在你点击时生成'**
  String get summaryOnClickTitle;

  /// No description provided for @summaryOnClickDesc.
  ///
  /// In zh, this message translates to:
  /// **'不会定时自动生成，也不会在你看不到的时候把文字发出去。'**
  String get summaryOnClickDesc;

  /// No description provided for @glossaryHint.
  ///
  /// In zh, this message translates to:
  /// **'输入术语并回车添加'**
  String get glossaryHint;

  /// No description provided for @glossaryDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'这个术语已经在列表里了'**
  String get glossaryDuplicate;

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

  /// No description provided for @sectionAsrRemote.
  ///
  /// In zh, this message translates to:
  /// **'远程转写'**
  String get sectionAsrRemote;

  /// No description provided for @asrRemoteEnabled.
  ///
  /// In zh, this message translates to:
  /// **'启用远程转写'**
  String get asrRemoteEnabled;

  /// No description provided for @asrRemoteDesc.
  ///
  /// In zh, this message translates to:
  /// **'录音的正式转写优先发给远程 Qwen3-ASR 服务，失败自动回退本机模型；开启后音频会上传到下面的地址。'**
  String get asrRemoteDesc;

  /// No description provided for @asrBaseUrl.
  ///
  /// In zh, this message translates to:
  /// **'服务地址'**
  String get asrBaseUrl;

  /// No description provided for @asrBaseUrlDesc.
  ///
  /// In zh, this message translates to:
  /// **'Qwen3-ASR 服务根地址，转写接口为 服务地址 + /v1/asr'**
  String get asrBaseUrlDesc;

  /// No description provided for @liveAsrSource.
  ///
  /// In zh, this message translates to:
  /// **'实时字幕引擎'**
  String get liveAsrSource;

  /// No description provided for @liveAsrSourceDesc.
  ///
  /// In zh, this message translates to:
  /// **'录制中字幕的识别来源：本地识别（本机模型，默认）或远程识别（边录边把音频流式推送到下面的服务地址，断线自动重连，稳定出字晚 1~2 秒属正常）。'**
  String get liveAsrSourceDesc;

  /// No description provided for @liveAsrLocal.
  ///
  /// In zh, this message translates to:
  /// **'本地识别'**
  String get liveAsrLocal;

  /// No description provided for @liveAsrRemote.
  ///
  /// In zh, this message translates to:
  /// **'远程识别'**
  String get liveAsrRemote;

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

  /// No description provided for @streakReminder.
  ///
  /// In zh, this message translates to:
  /// **'当晚无录音提醒'**
  String get streakReminder;

  /// No description provided for @streakReminderDesc.
  ///
  /// In zh, this message translates to:
  /// **'晚上 21:30 还没有录音时发一条本地通知，温和提醒一次，不打扰。'**
  String get streakReminderDesc;

  /// No description provided for @launchAtStartup.
  ///
  /// In zh, this message translates to:
  /// **'开机自启'**
  String get launchAtStartup;

  /// No description provided for @streakReminderTitle.
  ///
  /// In zh, this message translates to:
  /// **'今日回响'**
  String get streakReminderTitle;

  /// No description provided for @streakReminderBody.
  ///
  /// In zh, this message translates to:
  /// **'今天还没有录音，连续记录 {count} 天要保持吗？'**
  String streakReminderBody(int count);

  /// No description provided for @ignoreBatteryOptimization.
  ///
  /// In zh, this message translates to:
  /// **'忽略电池优化（部分国产 ROM 需要白名单才能稳定后台监听）'**
  String get ignoreBatteryOptimization;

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

  /// No description provided for @settingsSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存'**
  String get settingsSaved;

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

  /// No description provided for @onboardingMicTitle.
  ///
  /// In zh, this message translates to:
  /// **'麦克风权限'**
  String get onboardingMicTitle;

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

  /// No description provided for @back.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get back;

  /// No description provided for @clearSearch.
  ///
  /// In zh, this message translates to:
  /// **'清除搜索'**
  String get clearSearch;

  /// No description provided for @copy.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get copy;

  /// No description provided for @cut.
  ///
  /// In zh, this message translates to:
  /// **'剪切'**
  String get cut;

  /// No description provided for @dialog.
  ///
  /// In zh, this message translates to:
  /// **'对话框'**
  String get dialog;

  /// No description provided for @hidePassword.
  ///
  /// In zh, this message translates to:
  /// **'隐藏密码'**
  String get hidePassword;

  /// No description provided for @more.
  ///
  /// In zh, this message translates to:
  /// **'更多'**
  String get more;

  /// No description provided for @noSearchResults.
  ///
  /// In zh, this message translates to:
  /// **'无搜索结果'**
  String get noSearchResults;

  /// No description provided for @paste.
  ///
  /// In zh, this message translates to:
  /// **'粘贴'**
  String get paste;

  /// No description provided for @reset.
  ///
  /// In zh, this message translates to:
  /// **'重置'**
  String get reset;

  /// No description provided for @select.
  ///
  /// In zh, this message translates to:
  /// **'选择'**
  String get select;

  /// No description provided for @search.
  ///
  /// In zh, this message translates to:
  /// **'搜索'**
  String get search;

  /// No description provided for @selectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get selectAll;

  /// No description provided for @showLess.
  ///
  /// In zh, this message translates to:
  /// **'收起'**
  String get showLess;

  /// No description provided for @showMore.
  ///
  /// In zh, this message translates to:
  /// **'展开'**
  String get showMore;

  /// No description provided for @showPassword.
  ///
  /// In zh, this message translates to:
  /// **'显示密码'**
  String get showPassword;

  /// No description provided for @sort.
  ///
  /// In zh, this message translates to:
  /// **'排序'**
  String get sort;

  /// No description provided for @submit.
  ///
  /// In zh, this message translates to:
  /// **'提交'**
  String get submit;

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

  /// No description provided for @processFailed.
  ///
  /// In zh, this message translates to:
  /// **'处理失败：{reason}'**
  String processFailed(String reason);

  /// No description provided for @unknownError.
  ///
  /// In zh, this message translates to:
  /// **'未知原因'**
  String get unknownError;

  /// No description provided for @purgeConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'立即彻底删除？'**
  String get purgeConfirmTitle;

  /// No description provided for @purgeConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'这段文字稿与音频会被永久删除，无法恢复。'**
  String get purgeConfirmBody;

  /// No description provided for @modelsTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机语音模型'**
  String get modelsTitle;

  /// No description provided for @tierLow.
  ///
  /// In zh, this message translates to:
  /// **'低'**
  String get tierLow;

  /// No description provided for @tierMedium.
  ///
  /// In zh, this message translates to:
  /// **'中'**
  String get tierMedium;

  /// No description provided for @tierHigh.
  ///
  /// In zh, this message translates to:
  /// **'高'**
  String get tierHigh;

  /// No description provided for @tierMax.
  ///
  /// In zh, this message translates to:
  /// **'max'**
  String get tierMax;

  /// No description provided for @tierLowFull.
  ///
  /// In zh, this message translates to:
  /// **'低档 · Paraformer small'**
  String get tierLowFull;

  /// No description provided for @tierMediumFull.
  ///
  /// In zh, this message translates to:
  /// **'中档 · SenseVoice'**
  String get tierMediumFull;

  /// No description provided for @tierHighFull.
  ///
  /// In zh, this message translates to:
  /// **'高档 · Qwen3-ASR 0.6B'**
  String get tierHighFull;

  /// No description provided for @tierMaxFull.
  ///
  /// In zh, this message translates to:
  /// **'max 档 · Qwen3-ASR 1.7B'**
  String get tierMaxFull;

  /// No description provided for @tierLowPoint1.
  ///
  /// In zh, this message translates to:
  /// **'最省空间，中低端手机也快'**
  String get tierLowPoint1;

  /// No description provided for @tierLowPoint2.
  ///
  /// In zh, this message translates to:
  /// **'标点由独立模型补上'**
  String get tierLowPoint2;

  /// No description provided for @tierLowPoint3.
  ///
  /// In zh, this message translates to:
  /// **'适合空间紧张的设备'**
  String get tierLowPoint3;

  /// No description provided for @tierMediumPoint1.
  ///
  /// In zh, this message translates to:
  /// **'准确、快，自带标点'**
  String get tierMediumPoint1;

  /// No description provided for @tierMediumPoint2.
  ///
  /// In zh, this message translates to:
  /// **'中英混说友好（上游公开说法）'**
  String get tierMediumPoint2;

  /// No description provided for @tierMediumPoint3.
  ///
  /// In zh, this message translates to:
  /// **'转写与判定平衡之选'**
  String get tierMediumPoint3;

  /// No description provided for @tierHighPoint1.
  ///
  /// In zh, this message translates to:
  /// **'最准，支持术语表热词'**
  String get tierHighPoint1;

  /// No description provided for @tierHighPoint2.
  ///
  /// In zh, this message translates to:
  /// **'转写较慢'**
  String get tierHighPoint2;

  /// No description provided for @tierHighPoint3.
  ///
  /// In zh, this message translates to:
  /// **'需要较大内存与空间'**
  String get tierHighPoint3;

  /// No description provided for @tierMaxPoint1.
  ///
  /// In zh, this message translates to:
  /// **'最准的 1.7B 识别模型'**
  String get tierMaxPoint1;

  /// No description provided for @tierMaxPoint2.
  ///
  /// In zh, this message translates to:
  /// **'保留术语表热词'**
  String get tierMaxPoint2;

  /// No description provided for @tierMaxPoint3.
  ///
  /// In zh, this message translates to:
  /// **'降噪与说话人分离同档升级'**
  String get tierMaxPoint3;

  /// No description provided for @tierMaxDetail.
  ///
  /// In zh, this message translates to:
  /// **'桌面推荐 · 转写较慢，需要更大内存'**
  String get tierMaxDetail;

  /// No description provided for @tierRecommended.
  ///
  /// In zh, this message translates to:
  /// **'推荐'**
  String get tierRecommended;

  /// No description provided for @tierInstalled.
  ///
  /// In zh, this message translates to:
  /// **'已安装'**
  String get tierInstalled;

  /// No description provided for @envChecking.
  ///
  /// In zh, this message translates to:
  /// **'正在检查…'**
  String get envChecking;

  /// No description provided for @envRecheck.
  ///
  /// In zh, this message translates to:
  /// **'重新检查'**
  String get envRecheck;

  /// No description provided for @envUnknown.
  ///
  /// In zh, this message translates to:
  /// **'未知'**
  String get envUnknown;

  /// No description provided for @envNetworkDown.
  ///
  /// In zh, this message translates to:
  /// **'两个下载源都连不上，请检查网络'**
  String get envNetworkDown;

  /// No description provided for @envMemChipOk.
  ///
  /// In zh, this message translates to:
  /// **'内存 {size} · 充足'**
  String envMemChipOk(String size);

  /// No description provided for @envMemChipLow.
  ///
  /// In zh, this message translates to:
  /// **'内存 {size} · 偏低'**
  String envMemChipLow(String size);

  /// No description provided for @envDiskChipOk.
  ///
  /// In zh, this message translates to:
  /// **'剩余空间 {size} · 足够安装任意档位'**
  String envDiskChipOk(String size);

  /// No description provided for @envDiskChipLow.
  ///
  /// In zh, this message translates to:
  /// **'剩余空间 {size} · 偏低'**
  String envDiskChipLow(String size);

  /// No description provided for @envDiskBlocked.
  ///
  /// In zh, this message translates to:
  /// **'空间不够：需要 {need}，只剩 {free}'**
  String envDiskBlocked(String need, String free);

  /// No description provided for @envSourceChip.
  ///
  /// In zh, this message translates to:
  /// **'已自动选择下载源 {source}'**
  String envSourceChip(String source);

  /// No description provided for @sourceGithub.
  ///
  /// In zh, this message translates to:
  /// **'GitHub'**
  String get sourceGithub;

  /// No description provided for @sourceHfMirror.
  ///
  /// In zh, this message translates to:
  /// **'国内镜像'**
  String get sourceHfMirror;

  /// No description provided for @sourceModelScope.
  ///
  /// In zh, this message translates to:
  /// **'ModelScope（魔搭）'**
  String get sourceModelScope;

  /// No description provided for @ringDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载'**
  String get ringDownloading;

  /// No description provided for @ringVerifying.
  ///
  /// In zh, this message translates to:
  /// **'正在校验文件'**
  String get ringVerifying;

  /// No description provided for @ringPaused.
  ///
  /// In zh, this message translates to:
  /// **'已暂停'**
  String get ringPaused;

  /// No description provided for @ringFailed.
  ///
  /// In zh, this message translates to:
  /// **'下载没有完成'**
  String get ringFailed;

  /// No description provided for @dlDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载 {tier}（支持断点续传）'**
  String dlDownloading(String tier);

  /// No description provided for @dlDone.
  ///
  /// In zh, this message translates to:
  /// **'下载完成 · sha256 校验通过'**
  String get dlDone;

  /// No description provided for @ringBytes.
  ///
  /// In zh, this message translates to:
  /// **'{received} / {total}'**
  String ringBytes(String received, String total);

  /// No description provided for @ringSpeed.
  ///
  /// In zh, this message translates to:
  /// **'{speed} · 还剩 {eta}'**
  String ringSpeed(String speed, String eta);

  /// No description provided for @ringEtaUnknown.
  ///
  /// In zh, this message translates to:
  /// **'正在估算剩余时间'**
  String get ringEtaUnknown;

  /// No description provided for @manifestTitle.
  ///
  /// In zh, this message translates to:
  /// **'下载内容'**
  String get manifestTitle;

  /// No description provided for @kindVad.
  ///
  /// In zh, this message translates to:
  /// **'人声检测'**
  String get kindVad;

  /// No description provided for @kindAsr.
  ///
  /// In zh, this message translates to:
  /// **'语音识别'**
  String get kindAsr;

  /// No description provided for @kindPunctuation.
  ///
  /// In zh, this message translates to:
  /// **'标点'**
  String get kindPunctuation;

  /// No description provided for @kindSegmentation.
  ///
  /// In zh, this message translates to:
  /// **'说话人分段'**
  String get kindSegmentation;

  /// No description provided for @kindSpeaker.
  ///
  /// In zh, this message translates to:
  /// **'声纹'**
  String get kindSpeaker;

  /// No description provided for @kindDenoise.
  ///
  /// In zh, this message translates to:
  /// **'降噪'**
  String get kindDenoise;

  /// No description provided for @kindLiveAsr.
  ///
  /// In zh, this message translates to:
  /// **'实时字幕'**
  String get kindLiveAsr;

  /// No description provided for @fileStateWaiting.
  ///
  /// In zh, this message translates to:
  /// **'待下载'**
  String get fileStateWaiting;

  /// No description provided for @fileStateDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载'**
  String get fileStateDownloading;

  /// No description provided for @fileStateVerifying.
  ///
  /// In zh, this message translates to:
  /// **'校验中'**
  String get fileStateVerifying;

  /// No description provided for @fileStateDone.
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get fileStateDone;

  /// No description provided for @fileResumed.
  ///
  /// In zh, this message translates to:
  /// **'已收 {received} / 共 {total}'**
  String fileResumed(String received, String total);

  /// No description provided for @startDownload.
  ///
  /// In zh, this message translates to:
  /// **'开始下载 {size}'**
  String startDownload(String size);

  /// No description provided for @switchTier.
  ///
  /// In zh, this message translates to:
  /// **'切换到「{tier}」· 下载 {size}'**
  String switchTier(String tier, String size);

  /// No description provided for @pauseDownload.
  ///
  /// In zh, this message translates to:
  /// **'暂停'**
  String get pauseDownload;

  /// No description provided for @resumeDownload.
  ///
  /// In zh, this message translates to:
  /// **'继续下载'**
  String get resumeDownload;

  /// No description provided for @retryDownload.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retryDownload;

  /// No description provided for @switchNote.
  ///
  /// In zh, this message translates to:
  /// **'新档下载完成后，旧档文件会自动删除；下载期间仍用旧档转写。'**
  String get switchNote;

  /// No description provided for @liveAsrInstall.
  ///
  /// In zh, this message translates to:
  /// **'下载实时字幕模型'**
  String get liveAsrInstall;

  /// No description provided for @liveTranscriptUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'实时字幕未启用：模型未安装，可在「设置 → 本机语音模型」补全。'**
  String get liveTranscriptUnavailable;

  /// No description provided for @modelsCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前：{tier} 档'**
  String modelsCurrent(String tier);

  /// No description provided for @modelsNone.
  ///
  /// In zh, this message translates to:
  /// **'尚未下载'**
  String get modelsNone;

  /// No description provided for @statusLive.
  ///
  /// In zh, this message translates to:
  /// **'录制中 · 实时转写'**
  String get statusLive;

  /// No description provided for @statusProcessing.
  ///
  /// In zh, this message translates to:
  /// **'处理中'**
  String get statusProcessing;

  /// No description provided for @statusPending.
  ///
  /// In zh, this message translates to:
  /// **'待确认'**
  String get statusPending;

  /// No description provided for @statusConfirmed.
  ///
  /// In zh, this message translates to:
  /// **'已确认 · 正事'**
  String get statusConfirmed;

  /// No description provided for @statusTrashed.
  ///
  /// In zh, this message translates to:
  /// **'最近删除'**
  String get statusTrashed;

  /// No description provided for @statusRetrying.
  ///
  /// In zh, this message translates to:
  /// **'重试中'**
  String get statusRetrying;

  /// No description provided for @statusRetryPaused.
  ///
  /// In zh, this message translates to:
  /// **'已暂停重试'**
  String get statusRetryPaused;

  /// No description provided for @sortTabPending.
  ///
  /// In zh, this message translates to:
  /// **'待确认'**
  String get sortTabPending;

  /// No description provided for @sortTabTrash.
  ///
  /// In zh, this message translates to:
  /// **'最近删除'**
  String get sortTabTrash;

  /// No description provided for @sortPendingEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有待确认的片段了'**
  String get sortPendingEmpty;

  /// No description provided for @sortTrashEmpty.
  ///
  /// In zh, this message translates to:
  /// **'最近删除是空的'**
  String get sortTrashEmpty;

  /// No description provided for @confirmClip.
  ///
  /// In zh, this message translates to:
  /// **'是正事，参与总结'**
  String get confirmClip;

  /// No description provided for @rejectClip.
  ///
  /// In zh, this message translates to:
  /// **'不是正事'**
  String get rejectClip;

  /// No description provided for @recoverClip.
  ///
  /// In zh, this message translates to:
  /// **'恢复到「待确认」'**
  String get recoverClip;

  /// No description provided for @retranscribeClip.
  ///
  /// In zh, this message translates to:
  /// **'重新转写'**
  String get retranscribeClip;

  /// No description provided for @retranscribing.
  ///
  /// In zh, this message translates to:
  /// **'转写中…'**
  String get retranscribing;

  /// No description provided for @retranscribeFailed.
  ///
  /// In zh, this message translates to:
  /// **'重新转写失败：{error}'**
  String retranscribeFailed(String error);

  /// No description provided for @deleteClipNow.
  ///
  /// In zh, this message translates to:
  /// **'立即彻底删除'**
  String get deleteClipNow;

  /// No description provided for @viewTranscript.
  ///
  /// In zh, this message translates to:
  /// **'查看文字稿'**
  String get viewTranscript;

  /// No description provided for @hideTranscript.
  ///
  /// In zh, this message translates to:
  /// **'收起文字稿'**
  String get hideTranscript;

  /// No description provided for @daysLeftToPurge.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天后连文字带音频彻底删除'**
  String daysLeftToPurge(int days);

  /// No description provided for @todayFilterAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get todayFilterAll;

  /// No description provided for @todayFilterOk.
  ///
  /// In zh, this message translates to:
  /// **'正事'**
  String get todayFilterOk;

  /// No description provided for @todayFilterPending.
  ///
  /// In zh, this message translates to:
  /// **'待确认'**
  String get todayFilterPending;

  /// No description provided for @todayFilterTrash.
  ///
  /// In zh, this message translates to:
  /// **'最近删除'**
  String get todayFilterTrash;

  /// No description provided for @todayOrderLatest.
  ///
  /// In zh, this message translates to:
  /// **'最近在前'**
  String get todayOrderLatest;

  /// No description provided for @todayOrderEarliest.
  ///
  /// In zh, this message translates to:
  /// **'最早在前'**
  String get todayOrderEarliest;

  /// No description provided for @todaySummaryButton.
  ///
  /// In zh, this message translates to:
  /// **'总结今天（{count} 段）'**
  String todaySummaryButton(int count);

  /// No description provided for @todaySummaryButtonNoCount.
  ///
  /// In zh, this message translates to:
  /// **'总结今天'**
  String get todaySummaryButtonNoCount;

  /// No description provided for @viewDaySummary.
  ///
  /// In zh, this message translates to:
  /// **'看这天的总结'**
  String get viewDaySummary;

  /// No description provided for @todayHeadDate.
  ///
  /// In zh, this message translates to:
  /// **'{month}月{day}日'**
  String todayHeadDate(int month, int day);

  /// No description provided for @todaySubConfirmed.
  ///
  /// In zh, this message translates to:
  /// **'已确认 {confirmed} 段正事 · {pending} 段待你确认'**
  String todaySubConfirmed(int confirmed, int pending);

  /// No description provided for @todayFilterEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这个分类下暂时没有片段'**
  String get todayFilterEmpty;

  /// No description provided for @todayStreakDays.
  ///
  /// In zh, this message translates to:
  /// **'连续记录 {count} 天'**
  String todayStreakDays(int count);

  /// No description provided for @sumEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'今天没有录到对话'**
  String get sumEmptyTitle;

  /// No description provided for @sumEmptyBody.
  ///
  /// In zh, this message translates to:
  /// **'没有可参与总结的文字稿，未调用模型。'**
  String get sumEmptyBody;

  /// No description provided for @sumBackToToday.
  ///
  /// In zh, this message translates to:
  /// **'回「今天」看看'**
  String get sumBackToToday;

  /// No description provided for @sumWillSend.
  ///
  /// In zh, this message translates to:
  /// **'将把以下 {count} 段已确认正事的文字稿发给'**
  String sumWillSend(int count);

  /// No description provided for @sumYourLlmSuffix.
  ///
  /// In zh, this message translates to:
  /// **'你自己配置的大模型：'**
  String get sumYourLlmSuffix;

  /// No description provided for @sumGenerate.
  ///
  /// In zh, this message translates to:
  /// **'生成本日总结'**
  String get sumGenerate;

  /// No description provided for @sumGenerateForDay.
  ///
  /// In zh, this message translates to:
  /// **'补生成这天的总结'**
  String get sumGenerateForDay;

  /// No description provided for @sumRegenerateConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'重新生成会覆盖当前总结'**
  String get sumRegenerateConfirmTitle;

  /// No description provided for @sumRegenerateConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'上一版不会保留。确定要重新生成吗？'**
  String get sumRegenerateConfirmBody;

  /// No description provided for @sumSavedDbOnly.
  ///
  /// In zh, this message translates to:
  /// **'本地文件写入失败，内容只保存在数据库'**
  String get sumSavedDbOnly;

  /// No description provided for @sumOnlyTrashedTitle.
  ///
  /// In zh, this message translates to:
  /// **'这天的片段都在最近删除'**
  String get sumOnlyTrashedTitle;

  /// No description provided for @sumOnlyTrashedBody.
  ///
  /// In zh, this message translates to:
  /// **'没有可参与总结的片段。可在「归置」里恢复需要的片段。'**
  String get sumOnlyTrashedBody;

  /// No description provided for @sumStepAssemble.
  ///
  /// In zh, this message translates to:
  /// **'组装今天的文字稿（{count} 段 · 按片段顺序）'**
  String sumStepAssemble(int count);

  /// No description provided for @sumStepSend.
  ///
  /// In zh, this message translates to:
  /// **'发送文字至你配置的大模型'**
  String get sumStepSend;

  /// No description provided for @sumStepSave.
  ///
  /// In zh, this message translates to:
  /// **'生成 Markdown 总结并保存到本机'**
  String get sumStepSave;

  /// No description provided for @sumGenerating.
  ///
  /// In zh, this message translates to:
  /// **'正在生成今日总结…'**
  String get sumGenerating;

  /// No description provided for @sumPrivacyTitle.
  ///
  /// In zh, this message translates to:
  /// **'这次请求发送了什么'**
  String get sumPrivacyTitle;

  /// No description provided for @sumPrivacyYesText.
  ///
  /// In zh, this message translates to:
  /// **'{count} 段文字稿（约 {words} 字）'**
  String sumPrivacyYesText(int count, int words);

  /// No description provided for @sumPrivacyYesGlossary.
  ///
  /// In zh, this message translates to:
  /// **'术语表 {count} 个词'**
  String sumPrivacyYesGlossary(int count);

  /// No description provided for @sumPrivacyNoAudio.
  ///
  /// In zh, this message translates to:
  /// **'音频文件（一个字节都没有）'**
  String get sumPrivacyNoAudio;

  /// No description provided for @sumPrivacyNoPath.
  ///
  /// In zh, this message translates to:
  /// **'文件路径或其他本地信息'**
  String get sumPrivacyNoPath;

  /// No description provided for @sumPrivacyOnce.
  ///
  /// In zh, this message translates to:
  /// **'总结只在你点击「总结」时生成一次；当天不再自动运行。'**
  String get sumPrivacyOnce;

  /// No description provided for @sumTargetLlm.
  ///
  /// In zh, this message translates to:
  /// **'目标接口：{model} @ {host}（你的配置）· 总结生成后会通知你，平时保持安静。'**
  String sumTargetLlm(String model, String host);

  /// No description provided for @sumSavedAt.
  ///
  /// In zh, this message translates to:
  /// **'已存至本机 · {path}'**
  String sumSavedAt(String path);

  /// No description provided for @sumRegenerate.
  ///
  /// In zh, this message translates to:
  /// **'重新生成'**
  String get sumRegenerate;

  /// No description provided for @denoiseBannerTitle.
  ///
  /// In zh, this message translates to:
  /// **'片段录完后会在本机降噪'**
  String get denoiseBannerTitle;

  /// No description provided for @diskBannerTitle.
  ///
  /// In zh, this message translates to:
  /// **'剩余空间不足，监听已暂停'**
  String get diskBannerTitle;

  /// No description provided for @diskBannerBody.
  ///
  /// In zh, this message translates to:
  /// **'已录内容不受影响，文字稿与音频都在。清理空间或调低阈值后会自动恢复监听。'**
  String get diskBannerBody;

  /// No description provided for @goAdjustThreshold.
  ///
  /// In zh, this message translates to:
  /// **'去调整阈值'**
  String get goAdjustThreshold;

  /// No description provided for @micPausedTitle.
  ///
  /// In zh, this message translates to:
  /// **'麦克风未授权，监听未开始'**
  String get micPausedTitle;

  /// No description provided for @micPausedBody.
  ///
  /// In zh, this message translates to:
  /// **'到系统设置里允许使用麦克风，然后点「重试」。'**
  String get micPausedBody;

  /// No description provided for @modelPausedTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机语音模型未就绪'**
  String get modelPausedTitle;

  /// No description provided for @modelPausedBody.
  ///
  /// In zh, this message translates to:
  /// **'模型不完整时无法录音。到「本机语音模型」补全后重试。'**
  String get modelPausedBody;

  /// No description provided for @goModels.
  ///
  /// In zh, this message translates to:
  /// **'去模型页'**
  String get goModels;

  /// No description provided for @pausedBannerTitle.
  ///
  /// In zh, this message translates to:
  /// **'监听已暂停'**
  String get pausedBannerTitle;

  /// No description provided for @llmKeyMissingTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有配置大模型'**
  String get llmKeyMissingTitle;

  /// No description provided for @llmKeyMissingBody.
  ///
  /// In zh, this message translates to:
  /// **'判定每段是否正事、生成总结都需要你自己配置的大模型接口。请先在设置里填入端点地址（需带 /v1）、模型名与 API Key。'**
  String get llmKeyMissingBody;

  /// No description provided for @llmGoConfigure.
  ///
  /// In zh, this message translates to:
  /// **'去配置'**
  String get llmGoConfigure;

  /// No description provided for @sumPendingClipsTitle.
  ///
  /// In zh, this message translates to:
  /// **'有 {count} 段还没确认'**
  String sumPendingClipsTitle(int count);

  /// No description provided for @sumPendingClipsBody.
  ///
  /// In zh, this message translates to:
  /// **'这些片段还没归置。确认是正事后，才会参与这天的总结。'**
  String get sumPendingClipsBody;

  /// No description provided for @liveTranscribing.
  ///
  /// In zh, this message translates to:
  /// **'实时转写中 · 连续 3 分钟无人说话将自动结束本段，并裁掉尾部静音'**
  String get liveTranscribing;

  /// No description provided for @processingNote.
  ///
  /// In zh, this message translates to:
  /// **'转写已完成（实时 + 整段兜底），正在本机区分说话人……'**
  String get processingNote;

  /// No description provided for @processingNote2.
  ///
  /// In zh, this message translates to:
  /// **'区分完成后会自动判定这段是否正事；判定失败会自动重试，未定论前按「疑似」暂存。'**
  String get processingNote2;

  /// No description provided for @trashRetention.
  ///
  /// In zh, this message translates to:
  /// **'最近删除保留'**
  String get trashRetention;

  /// No description provided for @trashDaysUnit.
  ///
  /// In zh, this message translates to:
  /// **'{n} 天'**
  String trashDaysUnit(int n);

  /// No description provided for @keepTrashDays.
  ///
  /// In zh, this message translates to:
  /// **'最近删除保留天数'**
  String get keepTrashDays;

  /// No description provided for @privacyFlowMic.
  ///
  /// In zh, this message translates to:
  /// **'麦克风'**
  String get privacyFlowMic;

  /// No description provided for @privacyFlowMicDesc.
  ///
  /// In zh, this message translates to:
  /// **'监听环境音，检测到人声才开始录，触发前 5 秒已预录'**
  String get privacyFlowMicDesc;

  /// No description provided for @privacyFlowLocalTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机'**
  String get privacyFlowLocalTitle;

  /// No description provided for @privacyFlowAudioOnlyHere.
  ///
  /// In zh, this message translates to:
  /// **'音频不出第三方'**
  String get privacyFlowAudioOnlyHere;

  /// No description provided for @privacyFlowLocalDesc.
  ///
  /// In zh, this message translates to:
  /// **'降噪 → 实时转写 → 区分说话人，全部在本机完成（降噪在片段录完后进行）。正式转写默认也走本机模型，可在设置改发你自部署的识别服务；音频文件保存在本机、到期自动清理；判定与总结只发送文字。'**
  String get privacyFlowLocalDesc;

  /// No description provided for @privacyFlowLocalDescCompact.
  ///
  /// In zh, this message translates to:
  /// **'降噪 · 实时转写 · 区分说话人在本机完成；正式转写默认本机、可选自部署服务，判定与总结只发送文字'**
  String get privacyFlowLocalDescCompact;

  /// No description provided for @privacyFlowOnlyText.
  ///
  /// In zh, this message translates to:
  /// **'仅文字'**
  String get privacyFlowOnlyText;

  /// No description provided for @privacyFlowWhenSummary.
  ///
  /// In zh, this message translates to:
  /// **'判定每段自动 · 总结在你点击时'**
  String get privacyFlowWhenSummary;

  /// No description provided for @privacyFlowRemoteTitle.
  ///
  /// In zh, this message translates to:
  /// **'你配置的大模型'**
  String get privacyFlowRemoteTitle;

  /// No description provided for @privacyFlowRemoteDesc.
  ///
  /// In zh, this message translates to:
  /// **'只收到文字稿和术语表——不含音频，也不含任何文件路径'**
  String get privacyFlowRemoteDesc;

  /// No description provided for @privacyDenoisedAudio.
  ///
  /// In zh, this message translates to:
  /// **'降噪后音频'**
  String get privacyDenoisedAudio;

  /// No description provided for @speakerLabel.
  ///
  /// In zh, this message translates to:
  /// **'说话人 {n}'**
  String speakerLabel(int n);

  /// No description provided for @searchTryLabel.
  ///
  /// In zh, this message translates to:
  /// **'试一试：'**
  String get searchTryLabel;

  /// No description provided for @searchSuggestions.
  ///
  /// In zh, this message translates to:
  /// **'合同、晋中、妙搭、数字人、爬山、肖像授权'**
  String get searchSuggestions;

  /// No description provided for @unitMB.
  ///
  /// In zh, this message translates to:
  /// **'{n} MB'**
  String unitMB(int n);

  /// No description provided for @playRecording.
  ///
  /// In zh, this message translates to:
  /// **'回放'**
  String get playRecording;

  /// No description provided for @sectionPrivacyFull.
  ///
  /// In zh, this message translates to:
  /// **'隐私 · 一直在你眼前'**
  String get sectionPrivacyFull;

  /// No description provided for @privacyReplayOnboarding.
  ///
  /// In zh, this message translates to:
  /// **'重看首启隐私说明'**
  String get privacyReplayOnboarding;

  /// No description provided for @onboardingAppTagline.
  ///
  /// In zh, this message translates to:
  /// **'一天的声音，在夜里回响成文字。它安安静静地听，只把正事留给你。'**
  String get onboardingAppTagline;

  /// No description provided for @onboardingTrashNote.
  ///
  /// In zh, this message translates to:
  /// **'被判定「不是正事」的片段不会凭空消失——先进「最近删除」，默认 30 天内随时可反悔（可在设置里调 1–90 天）。文字稿与总结永久保留，音频按你的保留策略到期自动清理。'**
  String get onboardingTrashNote;

  /// No description provided for @onboardingPermIntro.
  ///
  /// In zh, this message translates to:
  /// **'只申请必要的权限，随时可以在系统设置里收回。'**
  String get onboardingPermIntro;

  /// No description provided for @onboardingPermMicDesc.
  ///
  /// In zh, this message translates to:
  /// **'用于监听人声。检测到说话才开始录，之前 5 秒也会补上'**
  String get onboardingPermMicDesc;

  /// No description provided for @onboardingPermNotifDesc.
  ///
  /// In zh, this message translates to:
  /// **'只在总结生成、需要授权或空间不足时提醒你'**
  String get onboardingPermNotifDesc;

  /// No description provided for @onboardingPermNotifButton.
  ///
  /// In zh, this message translates to:
  /// **'开启通知'**
  String get onboardingPermNotifButton;

  /// No description provided for @onboardingWindowNote.
  ///
  /// In zh, this message translates to:
  /// **'关闭主窗口只会隐藏到菜单栏，录音不会中断；录音时只阻止系统空闲休眠，屏幕照常熄灭。'**
  String get onboardingWindowNote;

  /// No description provided for @onboardingIKnow.
  ///
  /// In zh, this message translates to:
  /// **'我知道了，继续'**
  String get onboardingIKnow;

  /// No description provided for @onboardingTimeHint.
  ///
  /// In zh, this message translates to:
  /// **'接下来需要 2 分钟'**
  String get onboardingTimeHint;

  /// No description provided for @onboardingStepPrivacy.
  ///
  /// In zh, this message translates to:
  /// **'隐私说明'**
  String get onboardingStepPrivacy;

  /// No description provided for @onboardingStepAuth.
  ///
  /// In zh, this message translates to:
  /// **'授权'**
  String get onboardingStepAuth;

  /// No description provided for @onboardingStepModel.
  ///
  /// In zh, this message translates to:
  /// **'模型下载'**
  String get onboardingStepModel;

  /// No description provided for @onboardingModelHeadline.
  ///
  /// In zh, this message translates to:
  /// **'下载转写模型'**
  String get onboardingModelHeadline;

  /// No description provided for @onboardingModelLead.
  ///
  /// In zh, this message translates to:
  /// **'转写在本机完成，需要先把模型下载到这台设备。'**
  String get onboardingModelLead;

  /// No description provided for @sectionAppearance.
  ///
  /// In zh, this message translates to:
  /// **'外观'**
  String get sectionAppearance;

  /// No description provided for @themeVariant.
  ///
  /// In zh, this message translates to:
  /// **'主色调'**
  String get themeVariant;

  /// No description provided for @glassModeTitle.
  ///
  /// In zh, this message translates to:
  /// **'玻璃档位'**
  String get glassModeTitle;

  /// No description provided for @glassModeDesc.
  ///
  /// In zh, this message translates to:
  /// **'液态玻璃效果的强度；关闭可提升兼容性'**
  String get glassModeDesc;

  /// No description provided for @glassModeOff.
  ///
  /// In zh, this message translates to:
  /// **'关'**
  String get glassModeOff;

  /// No description provided for @glassModeStandard.
  ///
  /// In zh, this message translates to:
  /// **'标准'**
  String get glassModeStandard;

  /// No description provided for @glassModeUltra.
  ///
  /// In zh, this message translates to:
  /// **'超清'**
  String get glassModeUltra;

  /// No description provided for @textSizeTitle.
  ///
  /// In zh, this message translates to:
  /// **'文字大小'**
  String get textSizeTitle;

  /// No description provided for @textSizeDesc.
  ///
  /// In zh, this message translates to:
  /// **'放大全应用文字；「跟随系统」则用系统字号'**
  String get textSizeDesc;

  /// No description provided for @textSizeFollowSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get textSizeFollowSystem;

  /// No description provided for @textSizeSmall.
  ///
  /// In zh, this message translates to:
  /// **'较小'**
  String get textSizeSmall;

  /// No description provided for @textSizeStandard.
  ///
  /// In zh, this message translates to:
  /// **'标准'**
  String get textSizeStandard;

  /// No description provided for @textSizeLarge.
  ///
  /// In zh, this message translates to:
  /// **'较大'**
  String get textSizeLarge;

  /// No description provided for @textSizeExtraLarge.
  ///
  /// In zh, this message translates to:
  /// **'特大'**
  String get textSizeExtraLarge;

  /// No description provided for @settingsStoragePath.
  ///
  /// In zh, this message translates to:
  /// **'数据存储位置'**
  String get settingsStoragePath;

  /// No description provided for @settingsStoragePathChange.
  ///
  /// In zh, this message translates to:
  /// **'更改…'**
  String get settingsStoragePathChange;

  /// No description provided for @storageMigrateTitle.
  ///
  /// In zh, this message translates to:
  /// **'更改数据存储位置'**
  String get storageMigrateTitle;

  /// No description provided for @storageMigrateQuestion.
  ///
  /// In zh, this message translates to:
  /// **'是否立即迁移现有数据？（录音、文字稿、总结与模型，模型可能上 GB）'**
  String get storageMigrateQuestion;

  /// No description provided for @storageMigrateAndSwitch.
  ///
  /// In zh, this message translates to:
  /// **'迁移并切换'**
  String get storageMigrateAndSwitch;

  /// No description provided for @storageSwitchOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅切换不迁移'**
  String get storageSwitchOnly;

  /// No description provided for @storageMigrateProgress.
  ///
  /// In zh, this message translates to:
  /// **'正在迁移数据…'**
  String get storageMigrateProgress;

  /// No description provided for @storageMigrateDoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'迁移完成'**
  String get storageMigrateDoneTitle;

  /// No description provided for @storageMigrateDone.
  ///
  /// In zh, this message translates to:
  /// **'迁移完成，重启应用后生效。原位置的数据未删除。'**
  String get storageMigrateDone;

  /// No description provided for @storageMigrateFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'迁移失败'**
  String get storageMigrateFailedTitle;

  /// No description provided for @storageMigrateFailed.
  ///
  /// In zh, this message translates to:
  /// **'迁移未完成，原数据不受影响，仍使用原位置。'**
  String get storageMigrateFailed;

  /// No description provided for @storagePhasePreflight.
  ///
  /// In zh, this message translates to:
  /// **'正在检查目标位置…'**
  String get storagePhasePreflight;

  /// No description provided for @storagePhaseStopRecording.
  ///
  /// In zh, this message translates to:
  /// **'正在停止录音…'**
  String get storagePhaseStopRecording;

  /// No description provided for @storagePhaseSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'正在快照数据库…'**
  String get storagePhaseSnapshot;

  /// No description provided for @storagePhaseVerify.
  ///
  /// In zh, this message translates to:
  /// **'正在校验迁移结果…'**
  String get storagePhaseVerify;

  /// No description provided for @storagePhasePointer.
  ///
  /// In zh, this message translates to:
  /// **'正在写入位置记录…'**
  String get storagePhasePointer;

  /// No description provided for @storageRestartNow.
  ///
  /// In zh, this message translates to:
  /// **'立即重启'**
  String get storageRestartNow;

  /// No description provided for @storageRestartManually.
  ///
  /// In zh, this message translates to:
  /// **'自动重启失败，请手动退出并重新打开应用。'**
  String get storageRestartManually;

  /// No description provided for @storageTargetNotWritable.
  ///
  /// In zh, this message translates to:
  /// **'该目录不可写，请换一个位置。'**
  String get storageTargetNotWritable;

  /// No description provided for @storageTargetNotEnoughSpace.
  ///
  /// In zh, this message translates to:
  /// **'目标位置剩余空间不足，放不下现有数据。'**
  String get storageTargetNotEnoughSpace;

  /// No description provided for @storageTargetInvalid.
  ///
  /// In zh, this message translates to:
  /// **'目标路径不能是当前数据目录本身、在其内部，或包含它。'**
  String get storageTargetInvalid;

  /// No description provided for @storageTargetNotEmpty.
  ///
  /// In zh, this message translates to:
  /// **'目标目录不是空的，请选择一个空目录。'**
  String get storageTargetNotEmpty;

  /// No description provided for @storageChangeFailed.
  ///
  /// In zh, this message translates to:
  /// **'更改存储路径失败，请重试。'**
  String get storageChangeFailed;

  /// No description provided for @storagePreflightFailed.
  ///
  /// In zh, this message translates to:
  /// **'存储位置检查未通过，已取消迁移。'**
  String get storagePreflightFailed;

  /// No description provided for @liveAsrSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'实时字幕模型'**
  String get liveAsrSectionTitle;

  /// No description provided for @liveAsrSectionBody.
  ///
  /// In zh, this message translates to:
  /// **'录制中的实时字幕用，不随档位内置：选一款下载即自动启用，重开监听后生效；伪流式复用当前识别模型，无需下载。'**
  String get liveAsrSectionBody;

  /// No description provided for @liveAsrOptZipformerXlargeName.
  ///
  /// In zh, this message translates to:
  /// **'中文旗舰'**
  String get liveAsrOptZipformerXlargeName;

  /// No description provided for @liveAsrOptZipformerXlargeDesc.
  ///
  /// In zh, this message translates to:
  /// **'新一代中文大模型，识别最准；体积大，桌面推荐。'**
  String get liveAsrOptZipformerXlargeDesc;

  /// No description provided for @liveAsrOptZipformerLargeName.
  ///
  /// In zh, this message translates to:
  /// **'中文轻快'**
  String get liveAsrOptZipformerLargeName;

  /// No description provided for @liveAsrOptZipformerLargeDesc.
  ///
  /// In zh, this message translates to:
  /// **'同代中文模型的轻量版，速度最快，随身推荐。'**
  String get liveAsrOptZipformerLargeDesc;

  /// No description provided for @liveAsrOptParaformerName.
  ///
  /// In zh, this message translates to:
  /// **'中英双语'**
  String get liveAsrOptParaformerName;

  /// No description provided for @liveAsrOptParaformerDesc.
  ///
  /// In zh, this message translates to:
  /// **'中英混说友好，需要英文时选它。'**
  String get liveAsrOptParaformerDesc;

  /// No description provided for @liveAsrOptPseudoName.
  ///
  /// In zh, this message translates to:
  /// **'伪流式 · 复用识别模型'**
  String get liveAsrOptPseudoName;

  /// No description provided for @liveAsrOptPseudoDesc.
  ///
  /// In zh, this message translates to:
  /// **'说完一句出一句，字幕精度与识别档一致；无需额外下载。'**
  String get liveAsrOptPseudoDesc;

  /// No description provided for @liveAsrInUse.
  ///
  /// In zh, this message translates to:
  /// **'使用中'**
  String get liveAsrInUse;

  /// No description provided for @liveAsrSetUse.
  ///
  /// In zh, this message translates to:
  /// **'设为使用'**
  String get liveAsrSetUse;

  /// No description provided for @liveAsrDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get liveAsrDelete;

  /// No description provided for @liveAsrDownload.
  ///
  /// In zh, this message translates to:
  /// **'下载 · {size}'**
  String liveAsrDownload(Object size);

  /// No description provided for @sumDailyView.
  ///
  /// In zh, this message translates to:
  /// **'每日'**
  String get sumDailyView;

  /// No description provided for @sumWeeklyView.
  ///
  /// In zh, this message translates to:
  /// **'本周回响'**
  String get sumWeeklyView;

  /// No description provided for @sumWeeklyTitle.
  ///
  /// In zh, this message translates to:
  /// **'本周回响 · {range}'**
  String sumWeeklyTitle(String range);

  /// No description provided for @sumWeeklyDesc.
  ///
  /// In zh, this message translates to:
  /// **'把这一周每天的总结汇成一份，只在点击时生成。'**
  String get sumWeeklyDesc;

  /// No description provided for @sumWeeklyEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这一周还没有生成过总结。'**
  String get sumWeeklyEmpty;

  /// No description provided for @sumWeeklyGenerate.
  ///
  /// In zh, this message translates to:
  /// **'生成本周回响'**
  String get sumWeeklyGenerate;

  /// No description provided for @sumWeeklyRegenerate.
  ///
  /// In zh, this message translates to:
  /// **'重新生成本周回响'**
  String get sumWeeklyRegenerate;

  /// No description provided for @sumWeeklyGenerating.
  ///
  /// In zh, this message translates to:
  /// **'正在生成…'**
  String get sumWeeklyGenerating;

  /// No description provided for @sectionAbout.
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get sectionAbout;

  /// No description provided for @aboutVersion.
  ///
  /// In zh, this message translates to:
  /// **'版本'**
  String get aboutVersion;

  /// No description provided for @aboutCheckUpdate.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get aboutCheckUpdate;

  /// No description provided for @aboutChecking.
  ///
  /// In zh, this message translates to:
  /// **'检查中…'**
  String get aboutChecking;

  /// No description provided for @aboutUpToDate.
  ///
  /// In zh, this message translates to:
  /// **'已是最新版本'**
  String get aboutUpToDate;

  /// No description provided for @aboutUpdateAvailable.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本 v{version}'**
  String aboutUpdateAvailable(String version);

  /// No description provided for @aboutDownloadInstall.
  ///
  /// In zh, this message translates to:
  /// **'下载并安装'**
  String get aboutDownloadInstall;

  /// No description provided for @aboutDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载…'**
  String get aboutDownloading;

  /// No description provided for @aboutDownloadingPercent.
  ///
  /// In zh, this message translates to:
  /// **'正在下载 {percent}%'**
  String aboutDownloadingPercent(int percent);

  /// No description provided for @aboutCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get aboutCancel;

  /// No description provided for @aboutInstall.
  ///
  /// In zh, this message translates to:
  /// **'安装'**
  String get aboutInstall;

  /// No description provided for @aboutReadyToInstall.
  ///
  /// In zh, this message translates to:
  /// **'安装包已下载'**
  String get aboutReadyToInstall;

  /// No description provided for @aboutInstallHintAndroid.
  ///
  /// In zh, this message translates to:
  /// **'系统安装器会要求允许安装未知来源应用；确认后按提示完成安装。'**
  String get aboutInstallHintAndroid;

  /// No description provided for @aboutInstallHintMac.
  ///
  /// In zh, this message translates to:
  /// **'打开 dmg 后，把 today_echo.app 拖入「应用程序」完成安装；首次打开若被系统拦截，可在终端执行 xattr -cr /Applications/today_echo.app 后再打开。'**
  String get aboutInstallHintMac;

  /// No description provided for @aboutAllowUnknownSources.
  ///
  /// In zh, this message translates to:
  /// **'请在系统设置中允许「今日回响」安装未知来源应用，然后回来重试。'**
  String get aboutAllowUnknownSources;

  /// No description provided for @aboutRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get aboutRetry;

  /// No description provided for @aboutPrivacyNote.
  ///
  /// In zh, this message translates to:
  /// **'检查更新只请求 GitHub 公开的版本列表（只发送应用版本与平台信息），不上传任何录音、文字或文件路径。'**
  String get aboutPrivacyNote;

  /// No description provided for @aboutBannerUpdate.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本 v{version}，可在设置中查看'**
  String aboutBannerUpdate(String version);

  /// No description provided for @aboutGithub.
  ///
  /// In zh, this message translates to:
  /// **'GitHub'**
  String get aboutGithub;

  /// No description provided for @changelogTitle.
  ///
  /// In zh, this message translates to:
  /// **'版本更新'**
  String get changelogTitle;

  /// No description provided for @changelogIntro.
  ///
  /// In zh, this message translates to:
  /// **'已更新到 v{version}，以下是本次更新内容：'**
  String changelogIntro(String version);

  /// No description provided for @changelogDismiss.
  ///
  /// In zh, this message translates to:
  /// **'知道了'**
  String get changelogDismiss;

  /// No description provided for @crashDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'上次使用中出错了'**
  String get crashDialogTitle;

  /// No description provided for @crashDialogIntro.
  ///
  /// In zh, this message translates to:
  /// **'上次使用中出错了，可以把这次错误报告发给开发者，帮助我们修好它。'**
  String get crashDialogIntro;

  /// No description provided for @crashDialogTime.
  ///
  /// In zh, this message translates to:
  /// **'时间'**
  String get crashDialogTime;

  /// No description provided for @crashDialogVersion.
  ///
  /// In zh, this message translates to:
  /// **'版本'**
  String get crashDialogVersion;

  /// No description provided for @crashDialogError.
  ///
  /// In zh, this message translates to:
  /// **'错误'**
  String get crashDialogError;

  /// No description provided for @crashDialogDetailsTitle.
  ///
  /// In zh, this message translates to:
  /// **'详情'**
  String get crashDialogDetailsTitle;

  /// No description provided for @crashDialogShowDetails.
  ///
  /// In zh, this message translates to:
  /// **'查看详情'**
  String get crashDialogShowDetails;

  /// No description provided for @crashDialogHideDetails.
  ///
  /// In zh, this message translates to:
  /// **'收起详情'**
  String get crashDialogHideDetails;

  /// No description provided for @crashDialogNoStack.
  ///
  /// In zh, this message translates to:
  /// **'（没有堆栈信息）'**
  String get crashDialogNoStack;

  /// No description provided for @crashAiTitle.
  ///
  /// In zh, this message translates to:
  /// **'AI 推测的原因'**
  String get crashAiTitle;

  /// No description provided for @crashAiLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在用你的 AI 分析原因…'**
  String get crashAiLoading;

  /// No description provided for @crashAiPrivacy.
  ///
  /// In zh, this message translates to:
  /// **'这段解释由你配置的大模型生成，仅作参考；发送的是脱敏后的错误与最近日志。'**
  String get crashAiPrivacy;

  /// No description provided for @crashDialogDismiss.
  ///
  /// In zh, this message translates to:
  /// **'不用了'**
  String get crashDialogDismiss;

  /// No description provided for @crashDialogReport.
  ///
  /// In zh, this message translates to:
  /// **'上报'**
  String get crashDialogReport;

  /// No description provided for @crashSubmittedTitle.
  ///
  /// In zh, this message translates to:
  /// **'已提交'**
  String get crashSubmittedTitle;

  /// No description provided for @crashSubmittedBody.
  ///
  /// In zh, this message translates to:
  /// **'崩溃诊断包已作为附件上传，工单已创建，可以在 GitHub 查看：'**
  String get crashSubmittedBody;

  /// No description provided for @crashCopyLink.
  ///
  /// In zh, this message translates to:
  /// **'复制链接'**
  String get crashCopyLink;

  /// No description provided for @crashResultOk.
  ///
  /// In zh, this message translates to:
  /// **'好'**
  String get crashResultOk;

  /// No description provided for @crashCopiedTitle.
  ///
  /// In zh, this message translates to:
  /// **'已复制'**
  String get crashCopiedTitle;

  /// No description provided for @crashManualBody.
  ///
  /// In zh, this message translates to:
  /// **'已复制压缩包路径，并打开所在位置：\n{path}'**
  String crashManualBody(Object path);

  /// No description provided for @crashManualCopyOnly.
  ///
  /// In zh, this message translates to:
  /// **'已复制压缩包路径，但没能打开所在位置：\n{path}'**
  String crashManualCopyOnly(Object path);

  /// No description provided for @crashManualFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'没能完成上报'**
  String get crashManualFailedTitle;

  /// No description provided for @crashManualFailed.
  ///
  /// In zh, this message translates to:
  /// **'压缩包已生成，路径：\n{path}'**
  String crashManualFailed(Object path);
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
