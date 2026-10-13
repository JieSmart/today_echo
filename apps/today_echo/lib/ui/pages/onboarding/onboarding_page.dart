/// 首次启动引导：隐私说明 → 麦克风与通知权限 → 本机语音模型（环境检查 + 档位 + 下载）；
/// 完成后写 settings.onboardingDone = true。
///
/// 整个引导用「回响 · 极光」的深夜底色，最后一步嵌入与设置页相同的模型安装面板。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../models/aurora.dart';
import '../../models/model_setup_controller.dart';
import '../../models/model_setup_panel.dart';
import '../../providers/providers.dart';

final class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key, this.onFinished});

  /// 完成后的回调（演示入口里用于切换到主界面；App 内由 settings 变化驱动）。
  final VoidCallback? onFinished;

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

final class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  int _step = 0;
  bool _micGranted = false;
  bool _notificationsGranted = false;
  String? _error;

  Future<void> _requestPermissions() async {
    final gateway = ref.read(permissionGatewayProvider);
    try {
      final mic = await gateway.requestMicrophone();
      final notifications = await gateway.requestNotifications();
      if (mounted) {
        setState(() {
          _micGranted = mic;
          _notificationsGranted = notifications;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _finish() async {
    final repo = ref.read(settingsRepositoryProvider);
    final settings = await repo.load();
    await repo.save(settings.copyWith(onboardingDone: true));
    widget.onFinished?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final setup = ref.watch(modelSetupProvider);
    final steps = [l10n.onboardingPrivacyTitle, l10n.onboardingMicTitle, l10n.modelsTitle];

    final Widget body = switch (_step) {
      0 => _IntroStep(
        icon: LucideIcons.shieldCheck,
        title: l10n.onboardingPrivacyTitle,
        body: l10n.onboardingPrivacyBody,
        action: AuroraButton(
          key: const Key('onboarding-next'),
          label: l10n.onboardingNext,
          onPressed: () => setState(() => _step = 1),
        ),
      ),
      1 => _IntroStep(
        icon: LucideIcons.mic,
        title: l10n.onboardingMicTitle,
        body: l10n.onboardingMicBody,
        status: [
          if (_micGranted) l10n.onboardingMicGranted,
          if (_notificationsGranted) l10n.onboardingNotificationGranted,
        ],
        action: _micGranted
            ? AuroraButton(
                key: const Key('onboarding-next'),
                label: l10n.onboardingNext,
                onPressed: () => setState(() => _step = 2),
              )
            : AuroraButton(
                key: const Key('request-mic'),
                label: l10n.onboardingRequestMic,
                icon: LucideIcons.mic,
                onPressed: _requestPermissions,
              ),
        error: _error,
      ),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.modelsTitle,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: Aurora.ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.modelsSubtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Aurora.muted),
          ),
          const SizedBox(height: 28),
          ModelSetupPanel(
            footer: setup.installed != null
                ? AuroraButton(
                    key: const Key('onboarding-finish'),
                    label: l10n.onboardingStart,
                    icon: LucideIcons.arrowRight,
                    onPressed: _finish,
                  )
                : null,
          ),
        ],
      ),
    };

    return Theme(
      data: Aurora.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: Aurora.night,
        body: AuroraBackground(
          child: SafeArea(
            child: Column(
              children: [
                _StepHeader(
                  steps: steps,
                  current: _step,
                  onBack: _step == 0 ? null : () => setState(() => _step -= 1),
                ),
                Expanded(
                  // 内容不足一屏时垂直居中，超出时可滚动。
                  child: LayoutBuilder(
                    builder: (context, viewport) => SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(32, 8, 32, 40),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: viewport.maxHeight - 48),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1100),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              switchInCurve: Curves.easeOutCubic,
                              child: KeyedSubtree(key: ValueKey(_step), child: body),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 顶部：步骤进度（三段细条 + 当前步骤名）与返回按钮。
final class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.steps, required this.current, this.onBack});

  final List<String> steps;
  final int current;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 32, 12),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: onBack == null
                ? null
                : IconButton(
                    tooltip: l10n.onboardingBack,
                    onPressed: onBack,
                    icon: const Icon(LucideIcons.arrowLeft, color: Aurora.ink),
                  ),
          ),
          const SizedBox(width: 8),
          Text(
            AppIdentity.nameZh,
            style: text.titleSmall?.copyWith(color: Aurora.ink, fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          Semantics(
            label: '${current + 1} / ${steps.length}：${steps[current]}',
            child: Row(
              children: [
                for (var i = 0; i < steps.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: i == current ? 44 : 24,
                      height: 6,
                      decoration: BoxDecoration(
                        gradient: i <= current ? Aurora.gradient : null,
                        color: i <= current ? null : Colors.white.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 前两步：大图标 + 标题 + 说明 + 一个操作。
final class _IntroStep extends StatelessWidget {
  const _IntroStep({
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
    this.status = const [],
    this.error,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget action;
  final List<String> status;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          AuroraRing(progress: 1, size: 200, child: Icon(icon, size: 56, color: Aurora.ink)),
          const SizedBox(height: 40),
          Text(
            title,
            textAlign: TextAlign.center,
            style: text.headlineMedium?.copyWith(color: Aurora.ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(
              body,
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(
                color: Aurora.ink.withValues(alpha: 0.82),
                height: 1.7,
              ),
            ),
          ),
          for (final s in status) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(LucideIcons.circleCheck, size: 18, color: Aurora.cyan),
                const SizedBox(width: 8),
                Text(s, style: text.bodyMedium?.copyWith(color: Aurora.ink)),
              ],
            ),
          ],
          const SizedBox(height: 40),
          action,
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error!, style: text.bodyMedium?.copyWith(color: Aurora.danger)),
          ],
        ],
      ),
    );
  }
}
