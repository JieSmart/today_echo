/// 「回响 · 极光」模型安装面板：中央渐变光环显示进度 / 速度 / 剩余时间，
/// 质量档位切换（低 / 中 / 高，附体积与说明），环境检查清单，逐文件进度。
///
/// 引导页与设置里的模型页都嵌入它；宽屏时左右分栏（光环 + 档位 | 检查 + 文件），
/// 窄屏时上下堆叠。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import 'aurora.dart';
import 'model_setup_controller.dart';
import 'model_setup_format.dart';

final class ModelSetupPanel extends ConsumerWidget {
  const ModelSetupPanel({super.key, this.footer});

  /// 面板底部额外的操作（如引导页的「开始使用」）。
  final Widget? footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(modelSetupProvider);
    final controller = ref.read(modelSetupProvider.notifier);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 860;
        final ring = _RingBlock(state: state, size: wide ? 340 : 260);
        final tiers = _TierPicker(state: state, onSelect: controller.select);
        final actions = _Actions(state: state, controller: controller, footer: footer);
        final checks = _EnvironmentChecks(state: state, onRecheck: controller.check);
        final files = _FileList(state: state);
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  children: [
                    ring,
                    const SizedBox(height: 28),
                    tiers,
                    const SizedBox(height: 24),
                    actions,
                  ],
                ),
              ),
              const SizedBox(width: 48),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [checks, const SizedBox(height: 28), files],
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: ring),
            const SizedBox(height: 24),
            tiers,
            const SizedBox(height: 20),
            actions,
            const SizedBox(height: 28),
            checks,
            const SizedBox(height: 24),
            files,
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 光环
// ---------------------------------------------------------------------------

final class _RingBlock extends StatelessWidget {
  const _RingBlock({required this.state, required this.size});

  final ModelSetupState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final snap = state.snapshot;
    final verifying = snap?.current?.state == FileState.verifying;
    final (double? progress, String title) = switch (state.phase) {
      SetupPhase.checking => (null, l10n.ringChecking),
      SetupPhase.ready => (0.0, l10n.ringReady),
      SetupPhase.downloading => (
        snap?.fraction ?? 0,
        verifying ? l10n.ringVerifying : l10n.ringDownloading,
      ),
      SetupPhase.paused => (snap?.fraction ?? 0, l10n.ringPaused),
      SetupPhase.done => (1.0, l10n.ringDone),
      SetupPhase.failed => (snap?.fraction ?? 0, l10n.ringFailed),
    };
    final readyInfo = state.phase == SetupPhase.ready && state.selected != null
        ? state.infoOf(state.selected!)
        : null;
    // 未开始下载时中心显示要下载的体积，开始后才显示百分比。
    final percent = progress == null
        ? '…'
        : readyInfo != null
        ? formatBytes(readyInfo.downloadBytes)
        : '${(progress * 100).floor()}%';
    final lines = <String>[];
    if (snap != null && state.phase != SetupPhase.done) {
      lines.add(l10n.ringBytes(formatBytes(snap.receivedBytes), formatBytes(snap.totalBytes)));
      if (state.phase == SetupPhase.downloading) {
        final eta = snap.remaining;
        lines.add(
          eta == null
              ? l10n.ringEtaUnknown
              : l10n.ringSpeed(formatSpeed(snap.bytesPerSecond), formatEta(eta, l10n)),
        );
      }
    }

    final big = TextStyle(
      fontSize: readyInfo != null ? size * 0.17 : size * 0.27,
      height: 1.05,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      label: '$title $percent',
      value: lines.join('，'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AuroraRing(
            progress: progress,
            size: size,
            // 光环内只放标题与百分比；放大字号时整体缩小，不挤出光环。
            child: Padding(
              padding: EdgeInsets.all(size * 0.2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: text.titleMedium?.copyWith(
                        color: Aurora.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AuroraText(percent, style: big),
                  ],
                ),
              ),
            ),
          ),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  color: Aurora.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 档位
// ---------------------------------------------------------------------------

final class _TierPicker extends StatelessWidget {
  const _TierPicker({required this.state, required this.onSelect});

  final ModelSetupState state;
  final ValueChanged<ModelTier> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final locked = state.phase == SetupPhase.downloading;
    final selected = state.selected;
    final info = selected == null ? null : state.infoOf(selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          l10n.qualityLabel,
          style: text.labelLarge?.copyWith(color: Aurora.ink, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final tier in ModelTier.values)
                  _TierPill(
                    key: Key('tier-${tier.name}'),
                    label: tierLabel(tier, l10n),
                    badge: tier == state.installed
                        ? l10n.tierInstalled
                        : tier == state.report?.recommended
                        ? l10n.tierRecommended
                        : null,
                    selected: tier == selected,
                    onTap: locked ? null : () => onSelect(tier),
                  ),
              ],
            ),
          ),
        ),
        if (selected != null && info != null) ...[
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Text(
              tierDescription(selected, l10n),
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: Aurora.ink, height: 1.5),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            [
              l10n.diskSize(formatBytes(info.diskBytes)),
              if (info.supportsGlossary) l10n.tierGlossary,
            ].join(' · '),
            style: text.bodyMedium?.copyWith(
              color: Aurora.muted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

final class _TierPill extends StatelessWidget {
  const _TierPill({super.key, required this.label, required this.selected, this.badge, this.onTap});

  final String label;
  final String? badge;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: badge == null ? label : '$label，$badge',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 48, minWidth: 76),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? Aurora.violet : null,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                label,
                style: text.titleSmall?.copyWith(
                  color: selected ? Colors.white : Aurora.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 8),
                Text(
                  badge!,
                  style: text.labelMedium?.copyWith(
                    color: selected ? Colors.white.withValues(alpha: 0.92) : Aurora.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 操作按钮
// ---------------------------------------------------------------------------

final class _Actions extends StatelessWidget {
  const _Actions({required this.state, required this.controller, this.footer});

  final ModelSetupState state;
  final ModelSetupController controller;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final selected = state.selected;
    final info = selected == null ? null : state.infoOf(selected);
    final size = info == null ? '' : formatBytes(info.downloadBytes);
    final switching = state.installed != null && selected != state.installed;

    final Widget? primary = switch (state.phase) {
      SetupPhase.checking => null,
      SetupPhase.downloading => _AuroraButton(
        key: const Key('model-pause'),
        label: l10n.pauseDownload,
        icon: LucideIcons.pause,
        onPressed: controller.pause,
      ),
      SetupPhase.paused => _AuroraButton(
        key: const Key('model-resume'),
        label: l10n.resumeDownload,
        icon: LucideIcons.play,
        onPressed: state.canStart ? controller.start : null,
      ),
      SetupPhase.failed => _AuroraButton(
        key: const Key('model-retry'),
        label: l10n.retryDownload,
        icon: LucideIcons.rotateCcw,
        onPressed: state.canStart ? controller.start : null,
      ),
      SetupPhase.ready => _AuroraButton(
        key: const Key('model-start'),
        label: switching
            ? l10n.switchTier(tierLabel(selected!, l10n), size)
            : l10n.startDownload(size),
        icon: LucideIcons.download,
        onPressed: state.canStart ? controller.start : null,
      ),
      SetupPhase.done => null,
    };

    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [?primary, ?footer],
        ),
        // 已装档位但缺实时字幕模型（老安装）：提示 + 单独补全按钮
        //（install 会跳过已就绪文件，只下载缺的部分）。
        if (state.liveAsrMissing && state.phase != SetupPhase.downloading) ...[
          const SizedBox(height: 16),
          _LiveAsrRow(state: state, controller: controller),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 12),
          Text(
            state.error!,
            key: const Key('model-error'),
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: Aurora.danger),
          ),
        ],
        if (switching && state.phase != SetupPhase.done) ...[
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              l10n.switchNote,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: Aurora.muted, height: 1.5),
            ),
          ),
        ],
      ],
    );
  }
}

/// 实时字幕模型补全行：档位已装但流式识别模型缺文件时提示（体积 + 下载按钮）。
final class _LiveAsrRow extends StatelessWidget {
  const _LiveAsrRow({required this.state, required this.controller});

  final ModelSetupState state;
  final ModelSetupController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final selected = state.selected;
    final bytes = selected == null ? null : state.infoOf(selected)?.liveAsrBytes;
    return Container(
      key: const Key('live-asr-row'),
      constraints: const BoxConstraints(maxWidth: 520),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Aurora.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(LucideIcons.captions, size: 20, color: Aurora.cyan),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.liveAsrMissingTitle,
                  style: text.titleSmall?.copyWith(color: Aurora.ink, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.liveAsrMissingBody(bytes == null ? '' : formatBytes(bytes)),
                  style: text.bodyMedium?.copyWith(color: Aurora.muted, height: 1.5),
                ),
                const SizedBox(height: 10),
                AuroraButton(
                  key: const Key('live-asr-install'),
                  label: l10n.liveAsrInstall,
                  icon: LucideIcons.download,
                  outlined: true,
                  onPressed: state.canStart ? controller.start : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 极光风格的按钮：实心为渐变胶囊，outlined 为细边胶囊。
final class AuroraButton extends StatelessWidget {
  const AuroraButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outlined = false,
  });

  final String label;
  final IconData? icon;
  final bool outlined;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) =>
      _AuroraButton(label: label, icon: icon, outlined: outlined, onPressed: onPressed);
}

final class _AuroraButton extends StatelessWidget {
  const _AuroraButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outlined = false,
  });

  final String label;
  final IconData? icon;
  final bool outlined;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final fg = outlined ? Aurora.ink : Aurora.night;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            color: outlined ? Colors.white.withValues(alpha: 0.12) : Colors.white,
            border: outlined ? Border.all(color: Colors.white.withValues(alpha: 0.55)) : null,
            borderRadius: BorderRadius.circular(999),
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(999),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52, minWidth: 160),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 环境检查
// ---------------------------------------------------------------------------

final class _EnvironmentChecks extends StatelessWidget {
  const _EnvironmentChecks({required this.state, required this.onRecheck});

  final ModelSetupState state;
  final VoidCallback onRecheck;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final report = state.report;
    final checking = state.phase == SetupPhase.checking;

    final rows = <_CheckRow>[];
    if (report == null) {
      for (final label in [l10n.envNetwork, l10n.envDisk, l10n.envMemory, l10n.envSystem]) {
        rows.add(_CheckRow(label: label, value: l10n.envChecking, level: null));
      }
    } else {
      final best = report.bestSource;
      rows.add(
        _CheckRow(
          label: l10n.envNetwork,
          value: best == null
              ? l10n.envNetworkDown
              : l10n.envNetworkOk(sourceLabel(best.source, l10n)),
          level: report.network,
          detail: best == null
              ? null
              : [
                  for (final p in report.probes.skip(1))
                    '${sourceLabel(p.source, l10n)} ${p.reachable ? l10n.envNetworkReachable : (p.error ?? '')}',
                ].join(' · '),
        ),
      );
      final free = report.freeDiskBytes;
      final info = state.selected == null ? null : state.infoOf(state.selected!);
      final diskLevel = state.diskLevel;
      rows.add(
        _CheckRow(
          label: l10n.envDisk,
          value: free == null
              ? l10n.envUnknown
              : diskLevel == CheckLevel.blocked && info != null
              ? l10n.envDiskBlocked(
                  formatBytes(info.downloadBytes + EnvironmentReport.reserveBytes),
                  formatBytes(free),
                )
              : l10n.envDiskFree(formatBytes(free)),
          level: diskLevel,
          detail: diskLevel == CheckLevel.warning && free != null ? l10n.envDiskLow : null,
        ),
      );
      final mem = report.totalMemoryBytes;
      rows.add(
        _CheckRow(
          label: l10n.envMemory,
          value: mem == null ? l10n.envUnknown : formatBytes(mem, binary: true),
          level: report.memory,
          detail: report.memory == CheckLevel.warning && mem != null ? l10n.envMemoryLow : null,
        ),
      );
      rows.add(_CheckRow(label: l10n.envSystem, value: report.platformLabel, level: CheckLevel.ok));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.envTitle,
                style: text.titleSmall?.copyWith(color: Aurora.ink, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton.icon(
              key: const Key('env-recheck'),
              onPressed: checking || state.phase == SetupPhase.downloading ? null : onRecheck,
              icon: const Icon(LucideIcons.refreshCw, size: 16),
              label: Text(l10n.envRecheck),
              style: TextButton.styleFrom(foregroundColor: Aurora.ink),
            ),
          ],
        ),
        for (final r in rows) r,
      ],
    );
  }
}

final class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.label, required this.value, required this.level, this.detail});

  final String label;
  final String value;
  final CheckLevel? level;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (IconData icon, Color color) = switch (level) {
      null => (LucideIcons.loaderCircle, Aurora.faint),
      CheckLevel.ok => (LucideIcons.circleCheck, Aurora.cyan),
      CheckLevel.warning => (LucideIcons.triangleAlert, Aurora.warn),
      CheckLevel.blocked => (LucideIcons.circleX, Aurora.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Aurora.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 72,
            child: Text(label, style: text.bodyMedium?.copyWith(color: Aurora.muted)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  textAlign: TextAlign.end,
                  style: text.bodyMedium?.copyWith(
                    color: level == CheckLevel.blocked ? Aurora.danger : Aurora.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (detail != null && detail!.isNotEmpty)
                  Text(
                    detail!,
                    textAlign: TextAlign.end,
                    style: text.bodySmall?.copyWith(color: Aurora.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 文件清单
// ---------------------------------------------------------------------------

final class _FileList extends StatelessWidget {
  const _FileList({required this.state});

  final ModelSetupState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final files = state.snapshot?.files;
    if (files == null || files.isEmpty) return const _PrivacyNote();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.filesTitle,
          style: text.titleSmall?.copyWith(color: Aurora.ink, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        for (final f in files) _FileRow(file: f),
      ],
    );
  }
}

/// 尚未开始下载时，右栏下方说明模型与录音都留在本机。
final class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Aurora.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(LucideIcons.shieldCheck, size: 20, color: Aurora.cyan),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.modelsPrivacy,
                  style: text.titleSmall?.copyWith(color: Aurora.ink, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.modelsSubtitle,
                  style: text.bodyMedium?.copyWith(color: Aurora.muted, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _FileRow extends StatelessWidget {
  const _FileRow({required this.file});

  final FileProgress file;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final active = file.state == FileState.downloading || file.state == FileState.verifying;
    final done = file.state == FileState.done;
    final color = done ? Aurora.muted : (active ? Aurora.ink : Aurora.muted);
    final size = done || file.state == FileState.waiting
        ? formatBytes(file.totalBytes)
        : '${formatBytes(file.receivedBytes)} / ${formatBytes(file.totalBytes)}';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Aurora.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: kindLabel(file.kind, l10n)),
                      TextSpan(
                        text: '  ${file.name}',
                        style: text.bodySmall?.copyWith(color: Aurora.faint),
                      ),
                    ],
                  ),
                  style: text.bodyMedium?.copyWith(color: color),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                size,
                style: text.bodyMedium?.copyWith(
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 18,
                child: done
                    ? const Icon(LucideIcons.check, size: 16, color: Aurora.cyan)
                    : file.state == FileState.verifying
                    ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Aurora.violet),
                      )
                    : null,
              ),
            ],
          ),
          if (active && file.state == FileState.downloading) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: file.totalBytes == 0 ? null : file.receivedBytes / file.totalBytes,
                minHeight: 3,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                valueColor: const AlwaysStoppedAnimation(Aurora.violet),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
