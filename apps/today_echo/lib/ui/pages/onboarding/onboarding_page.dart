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
import '../../theme/theme.dart';
import '../../widgets/privacy_flow.dart';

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
      0 => _PrivacyStep(onNext: () => setState(() => _step = 1)),
      1 => _PermissionsStep(
        micGranted: _micGranted,
        notificationsGranted: _notificationsGranted,
        onMicGranted: (granted) => setState(() => _micGranted = granted),
        onNotificationsGranted: (granted) => setState(() => _notificationsGranted = granted),
        onNext: () => setState(() => _step = 2),
        onBack: () => setState(() => _step = 0),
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
                        color: i <= current ? Aurora.violet : Colors.white.withValues(alpha: 0.24),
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

/// 第 0 步：隐私说明（原型 ob Step 0）。App 名 + 副标语 + 隐私流向图 +
/// 最近删除/保留策略说明 + 「我知道了，继续」。
final class _PrivacyStep extends StatelessWidget {
  const _PrivacyStep({required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final narrow = MediaQuery.sizeOf(context).width < 640;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.onboardingPrivacyTitle,
          style: text.bodySmall?.copyWith(color: Aurora.faint),
        ),
        const SizedBox(height: 8),
        Text(
          AppIdentity.nameZh,
          style: text.headlineMedium?.copyWith(
            color: Aurora.ink,
            fontWeight: FontWeight.w600,
            fontFamily: EchoFonts.serif,
            fontFamilyFallback: EchoFonts.serifFallback,
          ),
        ),
        const SizedBox(height: 10),
        Text(l10n.onboardingAppTagline, style: text.bodyMedium?.copyWith(color: Aurora.muted)),
        const SizedBox(height: 20),
        // 深色底上的隐私流向图（窄屏纵向）。
        Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              surfaceContainerLow: Colors.white.withValues(alpha: 0.06),
              surfaceContainerHigh: Colors.white.withValues(alpha: 0.10),
              outlineVariant: Aurora.hairline,
              onSurface: Aurora.ink,
              onSurfaceVariant: Aurora.muted,
            ),
          ),
          child: PrivacyFlowWidget(compact: narrow),
        ),
        const SizedBox(height: 20),
        Text(l10n.onboardingTrashNote, style: text.bodySmall?.copyWith(color: Aurora.muted, height: 1.7)),
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.onboardingTimeHint,
                style: text.bodySmall?.copyWith(color: Aurora.faint),
              ),
            ),
            AuroraButton(
              key: const Key('onboarding-next'),
              label: l10n.onboardingIKnow,
              icon: LucideIcons.arrowRight,
              onPressed: onNext,
            ),
          ],
        ),
      ],
    );
  }
}

/// 第 1 步：两项授权（原型 ob Step 1 的 perm-row）。麦克风必选，通知可跳过。
final class _PermissionsStep extends ConsumerWidget {
  const _PermissionsStep({
    required this.micGranted,
    required this.notificationsGranted,
    required this.onMicGranted,
    required this.onNotificationsGranted,
    required this.onNext,
    required this.onBack,
    this.error,
  });

  final bool micGranted;
  final bool notificationsGranted;
  final ValueChanged<bool> onMicGranted;
  final ValueChanged<bool> onNotificationsGranted;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final String? error;

  Future<void> _request(WidgetRef ref, bool mic, {bool alsoNotifications = false}) async {
    final gateway = ref.read(permissionGatewayProvider);
    try {
      if (mic) {
        onMicGranted(await gateway.requestMicrophone());
      } else {
        onNotificationsGranted(await gateway.requestNotifications());
      }
      if (alsoNotifications && !notificationsGranted) {
        onNotificationsGranted(await gateway.requestNotifications());
      }
    } catch (_) {
      // 权限申请失败不阻塞引导；按钮保持可重试。
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.onboardingMicTitle,
          style: text.headlineMedium?.copyWith(color: Aurora.ink, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Text(l10n.onboardingPermIntro, style: text.bodyMedium?.copyWith(color: Aurora.muted)),
        const SizedBox(height: 18),
        _PermRow(
          icon: LucideIcons.mic,
          title: l10n.onboardingRequestMic,
          desc: l10n.onboardingPermMicDesc,
          granted: micGranted,
          onGrant: () => _request(ref, true, alsoNotifications: true),
          isMic: true,
        ),
        _PermRow(
          icon: LucideIcons.bell,
          title: l10n.onboardingPermNotifButton,
          desc: l10n.onboardingPermNotifDesc,
          granted: notificationsGranted,
          onGrant: () => _request(ref, false),
        ),
        const SizedBox(height: 14),
        Text(l10n.onboardingWindowNote, style: text.bodySmall?.copyWith(color: Aurora.faint, fontSize: 12, height: 1.6)),
        const SizedBox(height: 28),
        Row(
          children: [
            // 「上一步」在页头（_StepHeader 返回箭头），正文不再重复放一个。
            const Spacer(),
            // 未授权麦克风时按钮仍渲染但禁用（key 不变，旧测试断言
            // 「授权前找不到可点的下一步」靠 onPressed=null 表达）。
            AuroraButton(
              key: const Key('onboarding-next'),
              // 麦克风必选；通知可跳过（原型 disabled={!perm.mic}）。
              label: l10n.onboardingNext,
              icon: LucideIcons.arrowRight,
              onPressed: micGranted ? onNext : null,
            ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!, style: text.bodyMedium?.copyWith(color: Aurora.danger)),
        ],
      ],
    );
  }
}

/// 一项授权行（原型 .perm-row）：图标 + 标题/描述 + 右侧授权按钮。
final class _PermRow extends ConsumerWidget {
  const _PermRow({
    required this.icon,
    required this.title,
    required this.desc,
    required this.granted,
    required this.onGrant,
    this.isMic = false,
  });

  final IconData icon;
  final String title;
  final String desc;
  final bool granted;
  final VoidCallback onGrant;

  /// 麦克风行（必选授权）用 request-mic key（旧测试锚点）。
  final bool isMic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Aurora.ink),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.bodyMedium?.copyWith(color: Aurora.ink, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(desc, style: text.bodySmall?.copyWith(color: Aurora.muted, height: 1.5)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          granted
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.circleCheck, size: 14, color: Aurora.cyan),
                    const SizedBox(width: 6),
                    Text(l10n.onboardingMicGranted, style: text.bodySmall?.copyWith(color: Aurora.cyan)),
                  ],
                )
              : AuroraButton(
                key: isMic ? const Key('request-mic') : const Key('request-notif'),
                label: isMic ? l10n.onboardingRequestMic : title,
                onPressed: onGrant,
                outlined: true,
              ),
        ],
      ),
    );
  }
}
