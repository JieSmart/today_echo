/// 首次启动引导：隐私说明 → 麦克风与通知权限 → 本机语音模型（环境检查 + 档位 + 下载）；
/// 完成后写 settings.onboardingDone = true。
///
/// 版式对齐原型 screens-onboard.jsx（.ob-steps / .ob-body / .ob-foot）：页头只有
/// 三步指示（已完成 = 青瓷对勾、当前 = 蓝数字），「上一步」在正文底部的
/// ob-foot 里；整页跟随系统亮暗的 Prism 主题（环 13 清零：本页已全 Prism，
/// 无 Material 壳）。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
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

  @override
  void initState() {
    super.initState();
    EchoLog.debug('页面', '进入「首次引导」页');
  }

  @override
  void dispose() {
    EchoLog.debug('页面', '离开「首次引导」页');
    super.dispose();
  }

  void _goStep(int step) {
    EchoLog.info('界面', '引导页切换到第 ${step + 1} 步');
    setState(() => _step = step);
  }

  Future<void> _finish() async {
    EchoLog.info('界面', '引导页点击「开始使用」，完成引导');
    final repo = ref.read(settingsRepositoryProvider);
    final settings = await repo.load();
    await repo.save(settings.copyWith(onboardingDone: true));
    // 用户没有手动选实时字幕型号时补默认（offline-pseudo，零下载），
    // 否则录制没有字幕。补默认失败不阻断引导与监听，只记日志。
    try {
      await ref.read(modelManagerProvider).ensureLiveAsrDefault();
    } catch (error) {
      EchoLog.warning('语音', '引导完成时补默认实时字幕失败（忽略）：$error');
    }
    // 产品承诺「全天自动听」：引导完成即开始监听，不要求用户再找按钮。
    // 授权已在这一步之前拿到；失败（如系统拒绝）会由状态卡显示原因。
    unawaited(ref.read(recorderControllerProvider).startListening());
    widget.onFinished?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final setup = ref.watch(modelSetupProvider);
    final steps = [l10n.onboardingStepPrivacy, l10n.onboardingStepAuth, l10n.onboardingStepModel];

    final Widget body = switch (_step) {
      0 => _PrivacyStep(onNext: () => _goStep(1)),
      1 => _PermissionsStep(
        micGranted: _micGranted,
        notificationsGranted: _notificationsGranted,
        onMicGranted: (granted) {
          EchoLog.info('界面', '引导页麦克风授权：${granted ? '已允许' : '被拒绝'}');
          setState(() => _micGranted = granted);
        },
        onNotificationsGranted: (granted) {
          EchoLog.info('界面', '引导页通知授权：${granted ? '已允许' : '被拒绝'}');
          setState(() => _notificationsGranted = granted);
        },
        onNext: () => _goStep(2),
        onBack: () => _goStep(0),
        onError: (message) => setState(() => _error = message),
        error: _error,
      ),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.onboardingModelHeadline, style: _titleStyle(context)),
          const SizedBox(height: 6),
          Text(l10n.onboardingModelLead, style: _leadStyle(context)),
          const SizedBox(height: 24),
          ModelSetupPanel(
            leading: prism.TextButton(
              onPressed: () => _goStep(1),
              child: Text(l10n.onboardingBack),
            ),
            footer: setup.installed != null
                ? prism.FilledButton.icon(
                    key: const Key('onboarding-finish'),
                    onPressed: _finish,
                    icon: const Icon(LucideIcons.arrowRight, size: 18),
                    label: Text(l10n.onboardingStart),
                  )
                : null,
          ),
        ],
      ),
    };

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 16, 32, 16),
            child: _StepHeader(steps: steps, current: _step),
          ),
          Expanded(
            // 内容不足一屏时垂直居中，超出时可滚动。
            child: LayoutBuilder(
              builder: (context, viewport) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 40),
                child: ConstrainedBox(
                  // 减去页头步骤指示（16 + 20 + 16）后的可用高度。
                  constraints: BoxConstraints(minHeight: viewport.maxHeight - 52),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        switchInCurve: Curves.easeOutCubic,
                        // 步切换的过渡帧里 Stack 给新子级的约束是松的，
                        // 撑满可用宽，避免行式内容（perm-row 等）按窄约束布局。
                        child: KeyedSubtree(
                          key: ValueKey(_step),
                          child: SizedBox(width: double.infinity, child: body),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 原型 .ob-body h1：衬线 24px w600，亮暗同用 onSurface（Prism pageTitle 档）。
TextStyle _titleStyle(BuildContext context) => prism.AppTextStyle.pageTitle
    .of(context)
    .copyWith(
      color: prism.ColorScheme.of(context).onSurface,
      fontFamily: EchoFonts.serif,
      fontFamilyFallback: EchoFonts.serifFallback,
      fontWeight: FontWeight.w600,
    );

/// 原型 .ob-body .lead：次要文字一行。
TextStyle _leadStyle(BuildContext context) => prism.AppTextStyle.body
    .of(context)
    .copyWith(color: prism.ColorScheme.of(context).onSurfaceVariant);

/// 页头步骤指示（原型 .ob-steps）：20px 圆圈 + 步骤名，步骤间 1px 发丝线；
/// 已完成 = 青瓷对勾 + 淡底，当前 = 蓝描边数字，未来 = 灰。
///
/// 行结构同今日页页头：ConstrainedBox(minWidth) + spaceBetween 让步骤撑满整行，
/// FittedBox.scaleDown 在内容超宽（textScaler 2.0 / 长语言文案）时整体收缩
/// 不溢出；不能用 Expanded 连接线（FittedBox 子级约束无界，flex 会断言）。
final class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.steps, required this.current});

  final List<String> steps;
  final int current;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;
    return Semantics(
      label: '${current + 1} / ${steps.length}：${steps[current]}',
      child: LayoutBuilder(
        builder: (context, constraints) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: constraints.maxWidth.isFinite
                ? BoxConstraints(minWidth: constraints.maxWidth)
                : const BoxConstraints(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  // 步骤间的 1px 发丝线（原型 .bar）。
                  if (i > 0) Container(width: 40, height: 1, color: scheme.outlineVariant),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: i < current
                                ? jade
                                : (i == current ? scheme.primary : scheme.outlineVariant),
                            width: 1.2,
                          ),
                          color: i < current ? EchoColors.jade.withValues(alpha: 0.12) : null,
                        ),
                        child: Center(
                          child: i < current
                              ? Icon(LucideIcons.check, size: 12, color: jade)
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    // 当前步骤数字 = 蓝文本：亮色走
                                    // recordingInk 档（§2.4#6；scheme.
                                    // primary 对暖纸 3.18:1 不达正文 AA）。
                                    color: i == current
                                        ? (dark ? EchoColors.recording : EchoColors.recordingInk)
                                        : scheme.onSurfaceVariant,
                                    fontFamily: EchoFonts.mono,
                                    fontFamilyFallback: EchoFonts.monoFallback,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        steps[i],
                        style: prism.AppTextStyle.caption1
                            .of(context)
                            .copyWith(
                              color: i == current ? scheme.onSurface : scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 原型 .ob-foot：左 quiet 按钮 / 弱提示 + spacer + 右主按钮；
/// 放大字号时整行缩放不溢出（FittedBox.scaleDown + minWidth，同今日页页头手法）。
final class _ObFoot extends StatelessWidget {
  const _ObFoot({this.leading, this.hint, this.trailing = const []});

  final Widget? leading;
  final Widget? hint;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final left = leading ?? hint;
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: constraints.maxWidth.isFinite
                ? BoxConstraints(minWidth: constraints.maxWidth)
                : const BoxConstraints(),
            child: Row(
              mainAxisAlignment: left == null
                  ? MainAxisAlignment.end
                  : MainAxisAlignment.spaceBetween,
              children: [
                ?left,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < trailing.length; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      trailing[i],
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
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
    final scheme = prism.ColorScheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.onboardingPrivacyTitle,
          style: prism.AppTextStyle.caption1.of(context).copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Text(AppIdentity.nameZh, style: _titleStyle(context)),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingAppTagline,
          style: prism.AppTextStyle.body.of(context).copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        const PrivacyFlowWidget(),
        const SizedBox(height: 20),
        Text(
          l10n.onboardingTrashNote,
          style: prism.AppTextStyle.caption1
              .of(context)
              .copyWith(color: scheme.onSurfaceVariant, height: 1.7),
        ),
        const SizedBox(height: 28),
        _ObFoot(
          hint: Text(
            l10n.onboardingTimeHint,
            style: prism.AppTextStyle.caption1.of(context).copyWith(color: scheme.onSurfaceVariant),
          ),
          trailing: [
            prism.FilledButton.icon(
              key: const Key('onboarding-next'),
              onPressed: onNext,
              icon: const Icon(LucideIcons.arrowRight, size: 18),
              label: Text(l10n.onboardingIKnow),
            ),
          ],
        ),
      ],
    );
  }
}

/// 第 1 步：两项授权（原型 ob Step 1 的 perm-row）。麦克风必选，通知可跳过；
/// 底部 ob-foot：左「上一步」+ 右「下一步」。
final class _PermissionsStep extends ConsumerWidget {
  const _PermissionsStep({
    required this.micGranted,
    required this.notificationsGranted,
    required this.onMicGranted,
    required this.onNotificationsGranted,
    required this.onNext,
    required this.onBack,
    required this.onError,
    this.error,
  });

  final bool micGranted;
  final bool notificationsGranted;
  final ValueChanged<bool> onMicGranted;
  final ValueChanged<bool> onNotificationsGranted;
  final VoidCallback onNext;
  final VoidCallback onBack;

  /// 授权失败 / 被拒时写回提示（也可清空）。
  final ValueChanged<String?> onError;
  final String? error;

  Future<void> _request(WidgetRef ref, bool mic, {bool alsoNotifications = false}) async {
    final gateway = ref.read(permissionGatewayProvider);
    EchoLog.info('界面', '引导页请求${mic ? '麦克风' : '通知'}权限');
    try {
      if (mic) {
        final granted = await gateway.requestMicrophone();
        onMicGranted(granted);
        if (!granted) {
          // 拒绝后系统不会再弹窗：给出「去系统设置」出口，而不是把用户
          // 永远留在禁用的「下一步」上。
          onError(
            '麦克风未授权。请到系统设置里允许「${AppIdentity.nameZh}」使用麦克风，'
            '再回来点「授权麦克风」。',
          );
        } else {
          onError(null);
        }
      } else {
        onNotificationsGranted(await gateway.requestNotifications());
      }
      if (alsoNotifications && !notificationsGranted) {
        onNotificationsGranted(await gateway.requestNotifications());
      }
    } catch (error, stackTrace) {
      EchoLog.error('页面', '引导页申请权限失败', error, stackTrace);
      onError('无法申请麦克风权限：$error。请到系统设置里手动允许。');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.onboardingMicTitle, style: _titleStyle(context)),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingPermIntro,
          style: prism.AppTextStyle.body.of(context).copyWith(color: scheme.onSurfaceVariant),
        ),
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
        Text(
          l10n.onboardingWindowNote,
          style: prism.AppTextStyle.caption1
              .of(context)
              .copyWith(color: scheme.onSurfaceVariant, fontSize: 12, height: 1.6),
        ),
        const SizedBox(height: 28),
        _ObFoot(
          leading: prism.TextButton(onPressed: onBack, child: Text(l10n.onboardingBack)),
          trailing: [
            // 未授权麦克风时按钮仍渲染但禁用（key 不变，旧测试断言
            // 「授权前找不到可点的下一步」靠 onPressed=null 表达）。
            prism.FilledButton.icon(
              key: const Key('onboarding-next'),
              // 麦克风必选；通知可跳过（原型 disabled={!perm.mic}）。
              onPressed: micGranted ? onNext : null,
              icon: const Icon(LucideIcons.arrowRight, size: 18),
              label: Text(l10n.onboardingNext),
            ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!, style: prism.AppTextStyle.body.of(context).copyWith(color: scheme.error)),
        ],
      ],
    );
  }
}

/// 一项授权行（原型 .perm-row）：图标 + 标题/描述 + 右侧授权按钮。
final class _PermRow extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: prism.AppTextStyle.body
                      .of(context)
                      .copyWith(color: scheme.onSurface, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: prism.AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: scheme.onSurfaceVariant, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // 大字号 + 长语言文案时按钮/已授权标记可能比剩余空间宽，
          // Flexible 允许其收缩（标签省略），避免整行溢出。
          Flexible(
            child: granted
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.circleCheck, size: 14, color: jade),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          l10n.onboardingMicGranted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: prism.AppTextStyle.caption1.of(context).copyWith(color: jade),
                        ),
                      ),
                    ],
                  )
                : prism.OutlinedButton(
                    key: isMic ? const Key('request-mic') : const Key('request-notif'),
                    onPressed: onGrant,
                    child: Text(
                      isMic ? l10n.onboardingRequestMic : title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
