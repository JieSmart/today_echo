/// App 根组件：Prism 主题、多语言、玻璃档位与文字大小、视图断点与三态
/// （loading / error / onboarding / 主壳）的整体切换。
/// main.dart（演示或装配层）只负责 ProviderScope + overrides。
///
/// 环 3b：`MaterialApp.router` → `prism.PrismApp`（TECH §2.1）；URL 路由
/// 一次性退役（无深链需求，M10），主壳内 Tab 由 `currentTabIndexProvider` 驱动，子页走
/// `CardPageRoute` 栈。loading/error 用 Prism 形态占位页；onboarding 与全部
/// 页面/弹窗为 Prism（环 13 清零后无 Material 桥）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../l10n/app_localizations.dart';
import '../services/ui_prefs.dart';
import 'adaptive/adaptive_scaffold.dart';
import 'adaptive/app_view_scope.dart';
import 'l10n/app_ui_localizations.dart';
import 'pages/onboarding/onboarding_page.dart';
import 'providers/providers.dart';
import 'providers/ui_prefs_provider.dart';
import 'theme/theme.dart';
import 'widgets/changelog_prompt.dart';
import 'widgets/crash_report_prompt.dart';

/// App 根组件。
///
/// [themeMode] 控制亮/暗主题（默认跟随系统）。注意 AppSettings 目前没有
/// 主题字段，因此由入口（main_demo、测试等）显式传入。
/// [locale] 显式指定界面语言（如演示入口强制中文）；不传时按
/// AppSettings.followSystemLocale 决定跟随系统还是用用户选择的语言。
final class TodayEchoApp extends ConsumerWidget {
  const TodayEchoApp({super.key, this.themeMode = prism.ThemeMode.system, this.locale});

  /// Prism 主题模式（亮/暗/系统）；入口（main_demo、测试等）可显式传入。
  final prism.ThemeMode themeMode;
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);
    ref.listen(settingsProvider, (_, next) {
      if (next.hasError) {
        EchoLog.error('页面', 'App 根读取设置失败', next.error, next.stackTrace);
      }
    });
    // 外观偏好（TECH §2.6）：玻璃档位 / 文字大小；装配层已 override 服务。
    final glassMode = ref.watch(glassModeProvider);
    final textScale = ref.watch(uiTextScaleProvider);
    final isMobile = ref.watch(isMobileViewProvider);

    return settingsAsync.when(
      loading: () => _buildApp(
        ref,
        glassMode: glassMode,
        textScale: textScale,
        isMobile: isMobile,
        home: const _LoadingPage(),
      ),
      error: (error, _) => _buildApp(
        ref,
        glassMode: glassMode,
        textScale: textScale,
        isMobile: isMobile,
        home: _ErrorPage(message: '$error'),
      ),
      data: (settings) {
        final locale =
            this.locale ?? (settings.followSystemLocale ? null : Locale(settings.languageTag));
        final home = !settings.onboardingDone ? const OnboardingPage() : const AdaptiveScaffold();
        return _buildApp(
          ref,
          glassMode: glassMode,
          textScale: textScale,
          isMobile: isMobile,
          locale: locale,
          home: home,
        );
      },
    );
  }

  /// PrismApp 完整装配（TECH §2.1；参数对齐 FlClash application.dart）。
  prism.PrismApp _buildApp(
    WidgetRef ref, {
    required Widget home,
    Locale? locale,
    required GlassMode glassMode,
    required double? textScale,
    required bool isMobile,
  }) {
    return prism.PrismApp(
      theme: EchoPrismTheme.light(),
      darkTheme: EchoPrismTheme.dark(),
      themeMode: themeMode,
      locale: locale,
      supportedLocales: const [Locale('zh'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        AppUiLocalizations.delegate,
        // 环 13 清零：Material 已全删，Material 本地化委托不再注册；
        // 树内控件无 Material 本地化依赖（grep 归零）。
        GlobalWidgetsLocalizations.delegate,
      ],
      title: _appTitle(locale),
      // 应用级文字大小（null = 跟随系统）；min/max 钳制按 TECH 推荐
      // 0.85 / 1.6，走查校准（叠加语义见 PrismApp 源码 _TextScale）。
      textScale: textScale,
      minTextScale: 0.85,
      maxTextScale: 1.6,
      liquidGlass: liquidGlassOf(glassMode),
      // 桌面堆叠、移动单条（FlClash 口径）；bannerTopInset 壳层无顶部
      // 遮挡，0 起步走查校准。
      stackedBanners: !isMobile,
      bannerTopInset: 0,
      // 环 13 清零：Material 主题桥已删（TECH §2.3.1 过渡件），builder
      // 只保留断点注入——PrismApp 的 Theme 是 Prism ThemeData，树内
      // 组件全部走 prism.ColorScheme.of / AppTextStyle，无 Material 依赖。
      // 主按钮/文字按钮前景与底色档（P2b + 换蓝复检 P2a）：
      // ButtonTheme.merge 注入 recordingDeep 实心底与亮暗配对的 TextButton
      // 前景（theme.dart EchoPrismTheme.buttonTheme，解析顺序见其注释）。
      // 亮度取当前 Theme（themeMode 已生效，HUD 子窗永远暗色）。
      builder: (context, child) => prism.ButtonTheme.merge(
        data: EchoPrismTheme.buttonTheme(prism.Theme.brightnessOf(context)),
        // PrismApp 的 WidgetsApp.textStyle 是诊断 fallback（红字黄双
        // 下划线，提示文本应放进 surface）；本应用 Material 已清零、
        // 全 Prism 化，手写样式（页面大标题/品牌名/计时等）有意裸放，
        // 故用主题 body 样式覆盖为正常默认（bodyTextStyle 自带
        // decoration: none 与 onSurface 色，inherit: false 全量替换）。
        // Prism 组件内部（Card/ListRow/AlertDialog 等）自带 surface 的
        // DefaultTextStyle 覆盖，不受本层影响；只影响裸手写样式文本。
        child: DefaultTextStyle(
          style: prism.AppTextStyle.body.of(context),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // riverpod 3 禁止在构建期改 provider：布局后下一帧写窗口
              // 尺寸（update 只在尺寸变化时触发重建，LayoutBuilder 每帧
              // 都可能跑）。
              WidgetsBinding.instance.addPostFrameCallback((_) {
                ref.read(viewSizeProvider.notifier).update(constraints.biggest);
              });
              return AppViewScope(child: child!);
            },
          ),
        ),
      ),
      // 崩溃提示在外层：更新说明等它的检查/弹窗结束再触发。
      home: CrashReportPromptHost(child: ChangelogPromptHost(child: home)),
    );
  }

  /// 产品名来自 AppIdentity（不进 ARB）。[locale] 未显式指定时回落到
  /// 系统语言（WidgetsApp 之下才能解析 Localizations，这里在根上直接查）。
  String _appTitle(Locale? locale) {
    final locales = WidgetsBinding.instance.platformDispatcher.locales;
    final code = locale?.languageCode ?? (locales.isEmpty ? null : locales.first.languageCode);
    return code == 'en' ? AppIdentity.nameEn : AppIdentity.nameZh;
  }
}

/// 设置尚未就绪时的 Prism 加载页（环 3b：loading 态进 PrismApp home 分支）。
final class _LoadingPage extends StatelessWidget {
  const _LoadingPage();

  @override
  Widget build(BuildContext context) =>
      const Center(child: prism.ActivityIndicator.page(semanticLabel: '正在加载'));
}

/// 设置加载失败时的 Prism 错误页（error 态进 PrismApp home 分支）。
final class _ErrorPage extends StatelessWidget {
  const _ErrorPage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(message, textAlign: TextAlign.center, style: prism.AppTextStyle.body.of(context)),
    ),
  );
}
