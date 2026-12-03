/// 设置「关于」分组：版本展示、检查更新、下载与安装。
///
/// 自包含 ConsumerWidget：直接观察 `updateControllerProvider`，不向
/// `buildSettingsSection` 增加新回调参数；桌面弹窗与全屏设置页共用。
library;

import 'dart:io' show Platform;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../../services/update_controller.dart';
import '../../providers/providers.dart';
import 'settings_widgets.dart';

/// 构建「关于」分组（与其它分组的构建函数同签名）。
Widget buildAboutSection(BuildContext context, {required bool showSectionTitle}) {
  return _AboutSection(showSectionTitle: showSectionTitle);
}

final class _AboutSection extends ConsumerWidget {
  const _AboutSection({required this.showSectionTitle});

  final bool showSectionTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final version = ref.watch(appVersionProvider);
    final state = ref.watch(updateControllerProvider);
    final scheme = prism.ColorScheme.of(context);
    final captionStyle = prism.AppTextStyle.caption1
        .of(context)
        .copyWith(color: scheme.onSurfaceVariant);
    final controller = ref.read(updateControllerProvider.notifier);

    String? desc;
    Widget trailing;
    if (state is UpdateChecking) {
      desc = l10n.aboutChecking;
      trailing = prism.ActivityIndicator(size: 14, semanticLabel: l10n.aboutChecking);
    } else if (state is UpdateUpToDate) {
      desc = l10n.aboutUpToDate;
      trailing = prism.OutlinedButton(
        key: const Key('about-check-update'),
        onPressed: () {
          EchoLog.info('界面', '关于页点击「检查更新」');
          controller.check();
        },
        child: Text(l10n.aboutCheckUpdate),
      );
    } else if (state is UpdateAvailable) {
      desc = l10n.aboutUpdateAvailable(state.result.latest?.version ?? '');
      trailing = prism.OutlinedButton(
        key: const Key('about-download'),
        onPressed: () {
          EchoLog.info('界面', '关于页点击「下载并安装」');
          controller.download();
        },
        child: Text(l10n.aboutDownloadInstall),
      );
    } else if (state is UpdateDownloading) {
      final progress = state.progress;
      desc = progress == null
          ? l10n.aboutDownloading
          : l10n.aboutDownloadingPercent((progress * 100).floor());
      trailing = prism.TextButton(
        key: const Key('about-cancel-download'),
        onPressed: () {
          EchoLog.info('界面', '关于页取消下载更新');
          controller.cancelDownload();
        },
        child: Text(l10n.aboutCancel),
      );
    } else if (state is UpdateReady) {
      desc = Platform.isAndroid ? l10n.aboutInstallHintAndroid : l10n.aboutInstallHintMac;
      trailing = prism.OutlinedButton(
        key: const Key('about-install'),
        onPressed: () => _install(context, ref, l10n),
        child: Text(l10n.aboutInstall),
      );
    } else if (state is UpdateFailed) {
      desc = state.message;
      trailing = prism.OutlinedButton(
        key: const Key('about-retry'),
        onPressed: () {
          EchoLog.info('界面', '关于页重试检查更新');
          controller.reset();
          controller.check();
        },
        child: Text(l10n.aboutRetry),
      );
    } else {
      trailing = prism.OutlinedButton(
        key: const Key('about-check-update'),
        onPressed: () {
          EchoLog.info('界面', '关于页点击「检查更新」');
          controller.check();
        },
        child: Text(l10n.aboutCheckUpdate),
      );
    }

    return SettingsSection(
      title: l10n.sectionAbout,
      showTitle: showSectionTitle,
      desc: l10n.aboutPrivacyNote,
      children: [
        SettingsRow(
          title: l10n.aboutVersion,
          trailing: Text(version.display, style: captionStyle),
        ),
        SettingsRow(
          key: const Key('about-github'),
          title: l10n.aboutGithub,
          trailing: Text('github.com/${AppIdentity.githubRepository}', style: captionStyle),
          onTap: () async {
            EchoLog.info('界面', '关于页打开 GitHub 主页');
            try {
              await ref.read(externalUrlOpenerProvider).open(AppIdentity.githubUrl);
            } catch (error, stackTrace) {
              EchoLog.error('后台错误', '打开 GitHub 主页失败', error, stackTrace);
            }
          },
        ),
        SettingsRow(title: l10n.aboutCheckUpdate, desc: desc, trailing: trailing, isLast: true),
      ],
    );
  }

  /// 安装前先确认「未知来源」权限（Android）；macOS 直接打开 dmg。
  Future<void> _install(BuildContext context, WidgetRef ref, AppLocalizations l10n) async {
    EchoLog.info('界面', '关于页点击「安装更新」');
    final installer = ref.read(updateInstallerProvider);
    if (!await installer.canInstall()) {
      EchoLog.warning('界面', '未获安装权限，跳转系统设置');
      await installer.openInstallPermissionSettings();
      if (context.mounted) {
        prism.BannerHost.maybeOf(context)?.show(l10n.aboutAllowUnknownSources);
      }
      return;
    }
    await ref.read(updateControllerProvider.notifier).install();
  }
}
