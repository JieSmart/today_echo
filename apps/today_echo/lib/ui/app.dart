/// App 根组件：主题、多语言、路由与首次启动引导的整体切换。
/// main.dart（演示或装配层）只负责 ProviderScope + overrides。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'hud/live_hud.dart';
import 'pages/onboarding/onboarding_page.dart';
import 'providers/providers.dart';
import 'router.dart';
import 'theme/theme.dart';

/// go_router 实例（保持单例，避免重建丢失导航状态）。
final appRouterProvider = Provider<GoRouterHolder>((ref) => GoRouterHolder());

/// 持有 [GoRouter] 的简单容器（go_router 本身非 Riverpod 资源）。
final class GoRouterHolder {
  final router = buildRouter();
}

/// App 根组件。
///
/// [themeMode] 控制亮/暗主题（默认跟随系统）。注意 AppSettings 目前没有
/// 主题字段，因此由入口（main_demo、测试等）显式传入。
/// [locale] 显式指定界面语言（如演示入口强制中文）；不传时按
/// AppSettings.followSystemLocale 决定跟随系统还是用用户选择的语言。
final class TodayEchoApp extends ConsumerWidget {
  const TodayEchoApp({super.key, this.themeMode = ThemeMode.system, this.locale});

  final ThemeMode themeMode;
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);
    final router = ref.watch(appRouterProvider).router;
    final hudController = ref.watch(hudWindowControllerProvider);
    final hudActive = ref.watch(hudActiveProvider).value ?? false;

    return settingsAsync.when(
      loading: () => MaterialApp(
        theme: EchoTheme.light(),
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      error: (error, _) => MaterialApp(
        theme: EchoTheme.light(),
        home: Scaffold(body: Center(child: Text('$error'))),
      ),
      data: (settings) {
        final delegates = const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ];
        final supportedLocales = const [Locale('zh'), Locale('en')];
        final locale =
            this.locale ??
            (settings.followSystemLocale ? null : Locale(settings.languageTag));

        // HUD 模式：主窗口已收成小窗，根组件整体换成 LiveHud（无路由）。
        // 恢复主窗口后此分支退出，router 实例由 GoRouterHolder 持有，
        // 导航状态不丢失。
        if (settings.onboardingDone && hudController != null && hudActive) {
          return MaterialApp(
            theme: EchoTheme.light(),
            darkTheme: EchoTheme.dark(),
            themeMode: themeMode,
            locale: locale,
            supportedLocales: supportedLocales,
            localizationsDelegates: delegates,
            onGenerateTitle: (context) => _appTitle(context),
            home: Scaffold(
              body: LiveHud(onRestoreMain: () => hudController.exitHud()),
            ),
          );
        }

        if (!settings.onboardingDone) {
          return MaterialApp(
            theme: EchoTheme.light(),
            darkTheme: EchoTheme.dark(),
            themeMode: themeMode,
            locale: locale,
            supportedLocales: supportedLocales,
            localizationsDelegates: delegates,
            onGenerateTitle: (context) => _appTitle(context),
            home: OnboardingPage(),
          );
        }

        return MaterialApp.router(
          theme: EchoTheme.light(),
          darkTheme: EchoTheme.dark(),
          themeMode: themeMode,
          locale: locale,
          supportedLocales: supportedLocales,
          localizationsDelegates: delegates,
          onGenerateTitle: (context) => _appTitle(context),
          routerConfig: router,
        );
      },
    );
  }

  /// 产品名来自 AppIdentity（不进 ARB）。
  String _appTitle(BuildContext context) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    return isEn ? AppIdentity.nameEn : AppIdentity.nameZh;
  }
}
