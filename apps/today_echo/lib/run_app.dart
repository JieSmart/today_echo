/// 真实 App 的启动流程：初始化 → 装配 → ProviderScope → 根组件。
///
/// [runTodayEchoApp] 供 main.dart 与集成测试共用（注入数据目录、初始设置、
/// 音频源）；Android 需要先初始化前台服务的通信端口。
library;

import 'dart:async';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as riverpod;
import 'package:prism_ui/prism_ui.dart' as prism;

import 'bootstrap/app_bootstrap.dart';
import 'l10n/app_localizations.dart';
import 'services/crash_report/crash_capture.dart';
import 'ui/app.dart';
import 'ui/l10n/app_ui_localizations.dart';
import 'ui/theme/theme.dart';
import 'ui/widgets/format.dart';

/// 装配并运行 App。
///
/// - [dataRootOverride]：数据根目录（集成测试注入临时目录）；
/// - [initialSettings]：数据库还没有设置行时写入的初始设置（跳过引导）；
/// - [frameSourceFactory]：替换音频输入源（测试用 WavFileFrameSource）；
/// - [enableDesktopShell]：是否启用托盘、关窗隐藏与 HUD 小窗。
/// 返回 [AppAssembly]（一般调用方忽略；真机验收可拿 recorder 触发
/// 监听态做端到端验证）。
Future<AppAssembly?> runTodayEchoApp({
  Directory? dataRootOverride,
  AppSettings? initialSettings,
  AudioFrameSourceFactory? frameSourceFactory,
  bool enableDesktopShell = true,
  AppBootstrap Function()? bootstrapFactory,
  void Function(Widget app)? runAppOverride,
}) async {
  void startApp(Widget app) => (runAppOverride ?? runApp)(app);
  WidgetsFlutterBinding.ensureInitialized();
  final watch = Stopwatch()..start();
  echoLog('启动', '应用启动（${Platform.operatingSystem}、${kDebugMode ? 'debug' : 'release'}）');
  if (Platform.isAndroid) {
    // 前台服务与主 isolate 的通信端口必须在 runApp 前初始化。
    FlutterForegroundTask.initCommunicationPort();
    EchoLog.debug(EchoTag.startup, 'Android 前台服务通信端口已初始化');
  }
  AppAssembly? assembly;
  try {
    final bootstrap =
        bootstrapFactory?.call() ??
        AppBootstrap(
          dataRootOverride: dataRootOverride,
          initialSettings: initialSettings,
          frameSourceFactory: frameSourceFactory,
          enableDesktopShell: enableDesktopShell,
        );
    EchoLog.info(
      EchoTag.startup,
      '开始装配（数据根注入=${dataRootOverride != null ? '有' : '无'}、'
      '桌面外壳=$enableDesktopShell）',
    );
    final assembleWatch = Stopwatch()..start();
    final assembled = await bootstrap.assemble();
    EchoLog.info(EchoTag.startup, '装配返回（${assembleWatch.elapsedMilliseconds}ms）');
    assembly = assembled;
    // 先把上次启动留下的原生崩溃导入现有报告存储，再挂 Dart 捕获：
    // 崩溃提示只读 store，导入必须发生在它之前（导入成功才删原生文件）。
    final nativeScanWatch = Stopwatch()..start();
    final importedNativeCrashes = await assembled.nativeCrashScanner?.scan() ?? 0;
    EchoLog.debug(
      EchoTag.startup,
      '原生崩溃扫描完成（导入 $importedNativeCrashes 条，'
      '${nativeScanWatch.elapsedMilliseconds}ms）',
    );
    // 原生崩溃扫描之后处理异常退出 marker：本轮导入过 native 崩溃（原文件
    // 已删）或目录里仍有待导入文件时，都让 scanner 的报告优先，避免同一次
    // 崩溃生成两条；旧 marker 处理完再写当前进程。
    try {
      await assembled.runMarker?.recoverAndMark(nativeCrashImported: importedNativeCrashes > 0);
      EchoLog.debug(EchoTag.startup, '异常退出标记处理完成');
    } catch (error, stackTrace) {
      // marker 只是启动提示的增强，失败不阻断启动，保留文件下次重试。
      echoLogError('启动', '异常退出标记处理失败，继续启动', error, stackTrace);
    }
    // 首帧前挂上 Dart / Flutter 层崩溃捕获（数据根与版本信息此时已就绪）。
    assembled.crashCapture?.install();
    // intl 日期符号数据显式初始化（环 13 起无 GlobalMaterialLocalizations
    // 隐式来源）：符号表构建开销放在首帧之前；format.dart 内还有同步兜底。
    final formatsWatch = Stopwatch()..start();
    await initDateFormats();
    EchoLog.debug(EchoTag.startup, '日期格式符号初始化完成（${formatsWatch.elapsedMilliseconds}ms）');
  } catch (error, stackTrace) {
    // 装配失败必须给用户一个明确错误页，不能只把异常丢进 zone 后静默停在
    // 首帧前（用户会以为 App 闪退）。录音与文字稿都还在本机，不删数据。
    // 若失败发生在 marker 写入之后，先清掉，错误页退出不算异常退出。
    try {
      await assembly?.runMarker?.clear();
    } catch (clearError) {
      // 清理失败不掩盖原始装配错误。
      EchoLog.warning(EchoTag.startup, '启动失败后清理运行标记失败（${clearError.runtimeType}）');
    }
    echoLogError('启动', '启动装配失败，显示错误页', error, stackTrace);
    startApp(StartupFailureApp(error: error));
    return null;
  }
  final ready = assembly;
  startApp(riverpod.ProviderScope(overrides: ready.overrides, child: const TodayEchoApp()));
  EchoLog.info(EchoTag.startup, '首帧已提交（启动总耗时 ${watch.elapsedMilliseconds}ms）');
  return ready;
}

/// 在 zone 内启动 App：同步异常与异步 Future 异常都汇入 [CrashCapture]。
///
/// `runZonedGuarded` 本身只捕获同步异常；`_run` 是 async，必须把返回的
/// Future 也接住，否则启动失败会变成未处理异步错误（main 里旧写法就是
/// 这个漏洞）。
void runGuardedApp(Future<void> Function() app, {void Function(Object, StackTrace)? onError}) {
  EchoLog.debug(EchoTag.startup, '在受保护 zone 内启动 App');
  runZonedGuarded(
    () {
      unawaited(
        Future<void>.sync(app).catchError((Object error, StackTrace stackTrace) {
          EchoLog.error(EchoTag.backgroundError, '受保护启动 Future 失败', error, stackTrace);
          CrashCapture.reportZoneError(error, stackTrace);
          onError?.call(error, stackTrace);
        }),
      );
    },
    (error, stackTrace) {
      EchoLog.error(EchoTag.backgroundError, 'zone 未捕获异常', error, stackTrace);
      CrashCapture.reportZoneError(error, stackTrace);
      onError?.call(error, stackTrace);
    },
  );
}

/// 启动装配失败时的兜底页（无 ProviderScope、无数据库依赖）。
///
/// 只渲染错误摘要与退出按钮：数据没被删除，用户可重启重试；不自动退出，
/// 避免用户连错误原因都看不到。
final class StartupFailureApp extends StatelessWidget {
  const StartupFailureApp({super.key, required this.error, this.onQuit});

  final Object error;
  final VoidCallback? onQuit;

  @override
  Widget build(BuildContext context) {
    return prism.PrismApp(
      theme: EchoPrismTheme.light(),
      darkTheme: EchoPrismTheme.dark(),
      themeMode: prism.ThemeMode.system,
      supportedLocales: const [Locale('zh'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        AppUiLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '启动失败',
                  key: const Key('startup-error-page'),
                  style: prism.AppTextStyle.pageTitle.of(context),
                ),
                const SizedBox(height: 10),
                Text(
                  '${AppIdentity.nameZh}未能读取本地数据或完成初始化。你的录音与文字稿仍在本机，没有被删除。',
                  style: prism.AppTextStyle.body.of(context),
                ),
                const SizedBox(height: 12),
                Text(
                  '$error',
                  key: const Key('startup-error-message'),
                  style: prism.AppTextStyle.caption1
                      .of(context)
                      .copyWith(
                        color: prism.ColorScheme.of(context).error,
                        fontFamily: EchoFonts.mono,
                        fontFamilyFallback: EchoFonts.monoFallback,
                      ),
                ),
                const SizedBox(height: 20),
                prism.FilledButton(
                  key: const Key('startup-error-quit'),
                  onPressed: onQuit ?? () => exit(0),
                  child: const Text('退出应用'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 音频源工厂的类型别名（与 bootstrap 的注入点一致）。
typedef AudioFrameSourceFactory = AudioFrameSource Function();
