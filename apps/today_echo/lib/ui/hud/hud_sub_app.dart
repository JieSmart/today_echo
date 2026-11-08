/// HUD 独立小窗的子 engine 根（desktop_multi_window）。
///
/// 每个子窗是同进程独立 Flutter engine，重跑 main.dart 时按窗口参数
/// 分流到这里：没有主 app 的装配（无数据库、无录音引擎），ProviderScope
/// overrides 用 [HudWindowBridge] 的契约实现替换 recorderControllerProvider
/// ——LiveHud / LiveWaveform 只依赖契约 provider，零改动复用。
///
/// 视觉永远暗色（DESIGN §4.2.1）：MaterialApp 不给 dark 主题会回落亮色
/// 默认，必须显式 EchoTheme.dark；主色调随创建参数/主题推送跟随设置，
/// Scaffold 透明底让窗口透明区真透出桌面（描边卡片即悬浮块本体）。
library;

import 'dart:async';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../providers/providers.dart';
import '../theme/theme.dart';
import 'hud_window_bridge.dart';
import 'live_hud.dart';

/// HUD 子窗入口：建桥 → 契约 overrides → 跑 UI。
Future<void> runHudSubApp(WindowController controller) async {
  final bridge = HudWindowBridge(controller);
  await bridge.start();
  runApp(
    ProviderScope(
      overrides: [
        // 状态/电平/转写 provider 都从 recorderControllerProvider 派生
        // （providers.dart 里 watch 它），覆盖这一个即全部就位。
        recorderControllerProvider.overrideWithValue(bridge.remoteController),
      ],
      child: HudMaterialApp(bridge: bridge),
    ),
  );
}

/// HUD 窗内容壳：透明 Scaffold + 暗色「灯下誊写」主题 + LiveHud。
final class HudMaterialApp extends StatelessWidget {
  const HudMaterialApp({super.key, required this.bridge});

  final HudWindowBridge bridge;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppThemeVariant>(
      stream: bridge.themeVariant,
      initialData: bridge.initialThemeVariant,
      builder: (context, snapshot) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: EchoTheme.dark(variant: snapshot.data ?? AppThemeVariant.lamp),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            backgroundColor: Colors.transparent,
            body: LiveHud(
              onRestoreMain: () => unawaited(bridge.restoreMainCommand()),
              onStartDrag: () => unawaited(bridge.startDrag()),
            ),
          ),
        );
      },
    );
  }
}
