/// 模型安装面板（引导第 3 步与「设置 → 本机语音模型」共用），版式对齐原型
/// screens-onboard.jsx / screens-settings.jsx：环境 chips 行（.envline）→
/// 档位卡片（.tiers/.tier）→ 下载内容清单（选中档位将下载的文件）→ 下载进度条
/// （.dl-wrap/.dl-line/.dl-bar）→ 操作行（.ob-foot：左 quiet 按钮 + spacer +
/// 右主按钮）。
///
/// 颜色一律取 ColorScheme 语义角色与 EchoColors（DESIGN.md §2.8）：琥珀 = 主动
/// （下载按钮、进度条、推荐 tag、正在下载/校验中的文件行），青瓷 = 确认 / 成功
/// （环境通过、当前档 tag、下载完成、已完成的文件行），整页跟随系统亮暗。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart' show kPseudoLiveAsrOptionId;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';
import '../widgets/split_row.dart';
import 'model_setup_controller.dart';
import 'model_setup_format.dart';

final class ModelSetupPanel extends ConsumerWidget {
  const ModelSetupPanel({super.key, this.leading, this.footer});

  /// 操作行左侧的弱按钮（引导页的「上一步」，原型 ob-foot）。
  final Widget? leading;

  /// 操作行右侧追加的动作（如引导页的「开始使用」）。
  final Widget? footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(modelSetupProvider);
    final controller = ref.read(modelSetupProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _EnvLine(state: state, onRecheck: controller.check),
        const SizedBox(height: 10),
        _TierCards(state: state, onSelect: controller.select),
        const SizedBox(height: 12),
        _ManifestList(state: state),
        _DownloadBlock(state: state),
        _Actions(state: state, controller: controller, leading: leading, footer: footer),
        // 实时字幕模型目录：不随档位内置，用户自选一款下载（见 PRODUCT）。
        if (state.installed != null && state.phase != SetupPhase.downloading) ...[
          const SizedBox(height: 16),
          const _LiveAsrSection(),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 环境 chips（原型 .envline）
// ---------------------------------------------------------------------------

/// 环境一行小胶囊：内存 / 剩余空间 / 下载源，行尾「重新检查」。
final class _EnvLine extends StatelessWidget {
  const _EnvLine({required this.state, required this.onRecheck});

  final ModelSetupState state;
  final VoidCallback onRecheck;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final report = state.report;
    final checking = state.phase == SetupPhase.checking;

    final chips = <Widget>[];
    if (report == null) {
      chips.add(_EnvChip(text: l10n.envChecking, level: null));
    } else {
      final mem = report.totalMemoryBytes;
      final memSize = mem == null ? l10n.envUnknown : formatBytes(mem, binary: true);
      chips.add(
        _EnvChip(
          text: report.memory == CheckLevel.ok
              ? l10n.envMemChipOk(memSize)
              : l10n.envMemChipLow(memSize),
          level: report.memory,
        ),
      );

      final free = report.freeDiskBytes;
      final info = state.selected == null ? null : state.infoOf(state.selected!);
      final diskLevel = state.diskLevel;
      final String diskText;
      if (diskLevel == CheckLevel.blocked && free != null && info != null) {
        diskText = l10n.envDiskBlocked(
          formatBytes(info.downloadBytes + EnvironmentReport.reserveBytes),
          formatBytes(free),
        );
      } else {
        final size = free == null ? l10n.envUnknown : formatBytes(free);
        diskText = diskLevel == CheckLevel.ok
            ? l10n.envDiskChipOk(size)
            : l10n.envDiskChipLow(size);
      }
      chips.add(_EnvChip(text: diskText, level: diskLevel ?? CheckLevel.warning));

      final best = report.bestSource;
      chips.add(
        best == null
            ? _EnvChip(text: l10n.envNetworkDown, level: CheckLevel.blocked)
            : _EnvChip(
                text: l10n.envSourceChip(sourceLabel(best.source, l10n)),
                level: CheckLevel.ok,
              ),
      );
    }
    chips.add(
      TextButton.icon(
        key: const Key('env-recheck'),
        onPressed: checking || state.phase == SetupPhase.downloading ? null : onRecheck,
        icon: const Icon(LucideIcons.refreshCw, size: 14),
        label: Text(l10n.envRecheck),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(0, 32),
        ),
      ),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: chips,
    );
  }
}

/// 一枚环境胶囊：ok = 青瓷对勾、warning = 琥珀警、blocked = 红、null = 检查中 spinner。
final class _EnvChip extends StatelessWidget {
  const _EnvChip({required this.text, required this.level});

  final String text;
  final CheckLevel? level;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (IconData? icon, Color color) = switch (level) {
      null => (null, scheme.onSurfaceVariant),
      CheckLevel.ok => (LucideIcons.check, dark ? EchoColors.jade : EchoColors.jadeDeep),
      CheckLevel.warning => (LucideIcons.triangleAlert, scheme.primary),
      CheckLevel.blocked => (LucideIcons.circleX, scheme.error),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon == null)
            const SizedBox.square(dimension: 12, child: CircularProgressIndicator(strokeWidth: 1.6))
          else
            Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          // 大字号下长 chip（如空间结论）允许折行，不横向溢出。
          Flexible(
            child: Text(
              text,
              style: textTheme.bodySmall?.copyWith(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 档位卡片（原型 .tiers/.tier）
// ---------------------------------------------------------------------------

final class _TierCards extends StatelessWidget {
  const _TierCards({required this.state, required this.onSelect});

  final ModelSetupState state;
  final ValueChanged<ModelTier> onSelect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 宽屏三张并排（原型 .tiers 三列网格），窄屏单列。
        final wide = constraints.maxWidth >= 640;
        final cards = [
          for (final tier in ModelTier.values)
            _TierCard(key: Key('tier-${tier.name}'), state: state, tier: tier, onSelect: onSelect),
        ];
        if (wide) {
          // IntrinsicHeight 让三张卡等高（Row 的 stretch 在无界高度里会断言）。
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: cards[i]),
                ],
              ],
            ),
          );
        }
        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              cards[i],
            ],
          ],
        );
      },
    );
  }
}

/// 一张档位卡：档名 + 「已安装 / 推荐」tag + 等宽体积 + 三条卖点；
/// 选中卡 = 青瓷描边 + 淡底，下载中锁定不可切换。
final class _TierCard extends StatelessWidget {
  const _TierCard({super.key, required this.state, required this.tier, required this.onSelect});

  final ModelSetupState state;
  final ModelTier tier;
  final ValueChanged<ModelTier> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;

    final selected = state.selected == tier;
    final installed = state.installed == tier;
    final recommended = state.report?.recommended == tier && !installed;
    final info = state.infoOf(tier);
    final locked = state.phase == SetupPhase.downloading;

    final name = tierFullName(tier, l10n);
    final tag = installed
        ? l10n.tierInstalled
        : recommended
        ? l10n.tierRecommended
        : null;
    final borderColor = selected ? jade.withValues(alpha: 0.45) : scheme.outlineVariant;
    final background = selected
        ? EchoColors.jade.withValues(alpha: 0.08)
        : scheme.surfaceContainerHigh;

    Widget buildTag(String label, {required bool amber}) {
      final fg = amber ? scheme.primary : jade;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: fg.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: fg.withValues(alpha: amber ? 0.35 : 0.30)),
        ),
        child: Text(
          label,
          style: textTheme.labelSmall?.copyWith(fontSize: 10, color: fg, height: 1.4),
        ),
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      label: tag == null ? name : '$name，$tag',
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          onTap: locked ? null : () => onSelect(tier),
          customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      name,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (tag != null) buildTag(tag, amber: recommended),
                  ],
                ),
                if (info != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    formatBytes(info.downloadBytes),
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                      fontFamily: EchoFonts.mono,
                      fontFamilyFallback: EchoFonts.monoFallback,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                // max 档的附加说明（桌面推荐等）：环境推荐逻辑不会自动推荐
                // max，这行是唯一的「桌面推荐」标注，不用推荐 tag 的配色语义。
                if (tierDetailLine(tier, l10n) case final detail?) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                for (final point in tierPoints(tier, l10n))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1.5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(LucideIcons.check, size: 11, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            point,
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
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

// ---------------------------------------------------------------------------
// 下载内容清单（选中档位将下载的文件，随下载实时变化）
// ---------------------------------------------------------------------------

/// 选中档位的文件清单小节：标题 + 描边块内行式列表（行间发丝线）。
///
/// 取数规则：下载中（快照属于选中档位）用快照的逐文件实时状态，否则用
/// 控制器按磁盘现状标注的清单。全部已完成（已装档位无需下载）、未选中档位
/// 或清单为空时整节隐藏，不制造噪音；可见时自带与下方进度块的间距。
final class _ManifestList extends StatelessWidget {
  const _ManifestList({required this.state});

  final ModelSetupState state;

  @override
  Widget build(BuildContext context) {
    final snap = state.snapshot;
    final selected = state.selected;
    final files = snap != null && snap.tier == selected ? snap.files : state.manifest;
    if (selected == null || files == null || files.isEmpty) return const SizedBox.shrink();
    if (files.every((f) => f.state == FileState.done)) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            l10n.manifestTitle,
            style: textTheme.titleSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Column(
              children: [
                for (var i = 0; i < files.length; i++)
                  _ManifestRow(
                    key: Key('model-file-$i'),
                    file: files[i],
                    isLast: i == files.length - 1,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// 清单中的一行：左「模型种类 + 文件名小字」，右「状态 + 等宽体积/进度」。
///
/// 状态配色：待下载 = 弱化、正在下载 / 校验中 = 琥珀（主动）、已完成 = 青瓷
/// （确认）。放大字号时左右各占一行折行（Wrap），不横向溢出。
final class _ManifestRow extends StatelessWidget {
  const _ManifestRow({super.key, required this.file, this.isLast = false});

  final FileProgress file;

  /// 是否最后一行（不加底部分隔线）。
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;

    final done = file.state == FileState.done;
    final active = file.state == FileState.downloading || file.state == FileState.verifying;
    final statusColor = done ? jade : (active ? scheme.primary : scheme.onSurfaceVariant);
    final status = switch (file.state) {
      FileState.waiting => l10n.fileStateWaiting,
      FileState.downloading => l10n.fileStateDownloading,
      FileState.verifying => l10n.fileStateVerifying,
      FileState.done => l10n.fileStateDone,
    };

    // 右下的等宽计数：待下载给总量；有断点（.part）给「已收 / 共」；
    // 下载中给实时「已收 / 总量」；校验中 / 已完成给总量。
    final String count;
    if (file.state == FileState.downloading) {
      count = l10n.ringBytes(formatBytes(file.receivedBytes), formatBytes(file.totalBytes));
    } else if (file.state == FileState.waiting && file.receivedBytes > 0) {
      count = l10n.fileResumed(formatBytes(file.receivedBytes), formatBytes(file.totalBytes));
    } else {
      count = formatBytes(file.totalBytes);
    }

    final lineStyle = textTheme.bodySmall?.copyWith(fontSize: 11.5, color: scheme.onSurface);
    final monoStyle = lineStyle?.copyWith(
      color: scheme.onSurfaceVariant,
      fontFamily: EchoFonts.mono,
      fontFamilyFallback: EchoFonts.monoFallback,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: context.echo.hairline)),
      ),
      child: SplitRow(
        spacing: 12,
        runSpacing: 4,
        leading: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              kindLabel(file.kind, l10n),
              style: lineStyle?.copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 1),
            Text(
              file.name,
              style: textTheme.bodySmall?.copyWith(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        trailing: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (done) ...[
                  Icon(LucideIcons.check, size: 12, color: jade),
                  const SizedBox(width: 4),
                ],
                Text(
                  status,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: statusColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 1),
            Text(count, style: monoStyle),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 下载进度（原型 .dl-wrap/.dl-line/.dl-bar）
// ---------------------------------------------------------------------------

/// 描边块内两行 + 5px 细条：聚合进度替代旧光环与逐文件清单。
final class _DownloadBlock extends StatelessWidget {
  const _DownloadBlock({required this.state});

  final ModelSetupState state;

  @override
  Widget build(BuildContext context) {
    final snap = state.snapshot;
    final phase = state.phase;
    if (snap == null || phase == SetupPhase.checking || phase == SetupPhase.ready) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;

    final done = phase == SetupPhase.done;
    final verifying = snap.current?.state == FileState.verifying;
    final tierName = state.selected == null ? '' : tierFullName(state.selected!, l10n);
    // 行 2（速度 · 剩余时间）只在下载中且不在校验时有意义。
    final eta = snap.remaining;
    final speedLine = phase == SetupPhase.downloading && !verifying
        ? eta == null
              ? l10n.ringEtaUnknown
              : l10n.ringSpeed(formatSpeed(snap.bytesPerSecond), formatEta(eta, l10n))
        : null;
    final lineStyle = textTheme.bodySmall?.copyWith(fontSize: 11.5, color: scheme.onSurfaceVariant);
    final monoStyle = lineStyle?.copyWith(
      fontFamily: EchoFonts.mono,
      fontFamilyFallback: EchoFonts.monoFallback,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final String title = switch (phase) {
      SetupPhase.downloading => verifying ? l10n.ringVerifying : l10n.dlDownloading(tierName),
      SetupPhase.paused => l10n.ringPaused,
      SetupPhase.failed => l10n.ringFailed,
      _ => l10n.dlDone,
    };

    Widget line(String left, String right) => Row(
      children: [
        Expanded(child: Text(left, style: lineStyle)),
        const SizedBox(width: 12),
        Text(right, style: monoStyle),
      ],
    );

    return Semantics(
      label: title,
      value: l10n.ringBytes(formatBytes(snap.receivedBytes), formatBytes(snap.totalBytes)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: done
            ? Row(
                children: [
                  Icon(LucideIcons.check, size: 12, color: jade),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.dlDone,
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: jade,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(formatBytes(snap.totalBytes), style: monoStyle),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  line(
                    title,
                    l10n.ringBytes(formatBytes(snap.receivedBytes), formatBytes(snap.totalBytes)),
                  ),
                  const SizedBox(height: 7),
                  _ProgressBar(value: snap.fraction),
                  if (speedLine != null) ...[
                    const SizedBox(height: 6),
                    // 只有「速度 · 剩余时间」做 0.5s 节流（数值变化太快晃眼）；
                    // 进度条、字节计数与百分比仍每个快照实时。
                    Row(
                      children: [
                        Expanded(
                          child: _SpeedLine(text: speedLine, style: lineStyle),
                        ),
                        const SizedBox(width: 12),
                        Text('${(snap.fraction * 100).round()}%', style: monoStyle),
                      ],
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// 「速度 · 剩余时间」行：0.5s 节流上屏。
///
/// 新快照只更新缓存，不立即重绘；一次性 [Timer] 在 500ms 后把最近一次的
/// 值上屏（值没变不重排，因此不会卡住 pumpAndSettle）。首次显示（挂载时）
/// 直接显示当前值，不做节流。
final class _SpeedLine extends StatefulWidget {
  const _SpeedLine({required this.text, required this.style});

  final String text;
  final TextStyle? style;

  @override
  State<_SpeedLine> createState() => _SpeedLineState();
}

final class _SpeedLineState extends State<_SpeedLine> {
  static const _throttle = Duration(milliseconds: 500);

  String _shown = '';
  String? _pending;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _shown = widget.text;
  }

  @override
  void didUpdateWidget(_SpeedLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text == _shown) {
      // 值回到当前显示：取消还没上屏的更新，避免多余重绘。
      _pending = null;
      _timer?.cancel();
      _timer = null;
      return;
    }
    _pending = widget.text;
    _timer ??= Timer(_throttle, _flush);
  }

  void _flush() {
    _timer = null;
    final pending = _pending;
    _pending = null;
    if (pending == null || pending == _shown) return;
    setState(() => _shown = pending);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Text(_shown, style: widget.style, maxLines: 1, overflow: TextOverflow.ellipsis);
}

/// 5px 细进度条：琥珀填充、发丝线轨道（原型 .dl-bar）。
final class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Container(
          height: 5,
          color: scheme.outlineVariant,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            width: constraints.maxWidth * value.clamp(0.0, 1.0),
            color: scheme.primary,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 操作行（原型 .ob-foot）与附加提示
// ---------------------------------------------------------------------------

final class _Actions extends StatelessWidget {
  const _Actions({required this.state, required this.controller, this.leading, this.footer});

  final ModelSetupState state;
  final ModelSetupController controller;
  final Widget? leading;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final selected = state.selected;
    final info = selected == null ? null : state.infoOf(selected);
    final size = info == null ? '' : formatBytes(info.downloadBytes);
    final switching = state.installed != null && selected != null && selected != state.installed;

    final Widget? primary = switch (state.phase) {
      SetupPhase.checking => null,
      SetupPhase.downloading => FilledButton.icon(
        key: const Key('model-pause'),
        onPressed: controller.pause,
        icon: const Icon(LucideIcons.pause, size: 18),
        label: Text(l10n.pauseDownload),
      ),
      SetupPhase.paused => FilledButton.icon(
        key: const Key('model-resume'),
        onPressed: state.canStart ? controller.start : null,
        icon: const Icon(LucideIcons.play, size: 18),
        label: Text(l10n.resumeDownload),
      ),
      SetupPhase.failed => FilledButton.icon(
        key: const Key('model-retry'),
        onPressed: state.canStart ? controller.start : null,
        icon: const Icon(LucideIcons.rotateCcw, size: 18),
        label: Text(l10n.retryDownload),
      ),
      SetupPhase.ready => FilledButton.icon(
        key: const Key('model-start'),
        onPressed: state.canStart ? controller.start : null,
        icon: const Icon(LucideIcons.download, size: 18),
        label: Text(
          switching ? l10n.switchTier(tierLabel(selected, l10n), size) : l10n.startDownload(size),
        ),
      ),
      SetupPhase.done => null,
    };

    final trailing = <Widget>[?primary, ?footer];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (leading != null || trailing.isNotEmpty) ...[
          const SizedBox(height: 12),
          _ActionRow(leading: leading, trailing: trailing),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 12),
          Text(
            state.error!,
            key: const Key('model-error'),
            style: textTheme.bodySmall?.copyWith(color: scheme.error, fontSize: 12, height: 1.5),
          ),
        ],
        if (switching && state.phase != SetupPhase.done) ...[
          const SizedBox(height: 12),
          Text(
            l10n.switchNote,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 11.5,
              height: 1.6,
            ),
          ),
        ],
      ],
    );
  }
}

/// 左 quiet 按钮 + spacer + 右主按钮；放大字号时整行缩放不溢出
///（FittedBox.scaleDown + minWidth，同今日页页头手法，见 AGENTS 踩坑记录）。
final class _ActionRow extends StatelessWidget {
  const _ActionRow({this.leading, this.trailing = const []});

  final Widget? leading;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        child: ConstrainedBox(
          constraints: constraints.maxWidth.isFinite
              ? BoxConstraints(minWidth: constraints.maxWidth)
              : const BoxConstraints(),
          child: Row(
            mainAxisAlignment: leading == null
                ? MainAxisAlignment.end
                : MainAxisAlignment.spaceBetween,
            children: [
              ?leading,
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
      ),
    );
  }
}

/// 实时字幕模型补全行：档位已装但流式识别模型缺文件时提示（体积 + 下载按钮）。
/// 实时字幕模型小节：目录里逐型号一行（体积 / 状态 / 动作），不随档位内置。
final class _LiveAsrSection extends ConsumerWidget {
  const _LiveAsrSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveAsrSetupProvider);
    final controller = ref.read(liveAsrSetupProvider.notifier);
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;
    return Container(
      key: const Key('live-asr-section'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.captions, size: 20, color: jade),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.liveAsrSectionTitle,
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.liveAsrSectionBody,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          for (final option in live.options)
            _LiveAsrOptionRow(option: option, live: live, controller: controller),
          if (live.error != null) ...[
            const SizedBox(height: 8),
            Text(
              live.error!,
              style: textTheme.bodySmall?.copyWith(color: scheme.error, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

/// 目录里一个型号行：左名称与说明，右状态与动作（SplitRow 左右分置）。
final class _LiveAsrOptionRow extends ConsumerWidget {
  const _LiveAsrOptionRow({required this.option, required this.live, required this.controller});

  final LiveAsrOptionInfo option;
  final LiveAsrSetupState live;
  final LiveAsrSetupController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final jade = dark ? EchoColors.jade : EchoColors.jadeDeep;
    final installing = live.downloadingId == option.id;
    final selected = live.selectedId == option.id && !installing;
    final installed = live.installedIds.contains(option.id);
    final progress = installing ? live.progress : null;

    final Widget action;
    if (installing) {
      action = IconButton(
        key: Key('live-asr-pause-${option.id}'),
        tooltip: l10n.pauseDownload,
        onPressed: controller.pause,
        icon: const Icon(LucideIcons.pause, size: 18),
      );
    } else if (selected) {
      action = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.liveAsrInUse,
            style: textTheme.labelMedium?.copyWith(color: jade, fontWeight: FontWeight.w600),
          ),
          IconButton(
            key: Key('live-asr-delete-${option.id}'),
            tooltip: l10n.liveAsrDelete,
            onPressed: () => controller.remove(option.id),
            icon: const Icon(LucideIcons.trash2, size: 16),
            color: scheme.onSurfaceVariant,
          ),
        ],
      );
    } else if (installed) {
      action = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton(
            key: Key('live-asr-select-${option.id}'),
            onPressed: () => controller.select(option.id),
            child: Text(l10n.liveAsrSetUse),
          ),
          IconButton(
            key: Key('live-asr-delete-${option.id}'),
            tooltip: l10n.liveAsrDelete,
            onPressed: () => controller.remove(option.id),
            icon: const Icon(LucideIcons.trash2, size: 16),
            color: scheme.onSurfaceVariant,
          ),
        ],
      );
    } else {
      action = OutlinedButton.icon(
        key: Key('live-asr-install-${option.id}'),
        onPressed: live.downloadingId == null ? () => controller.install(option.id) : null,
        icon: const Icon(LucideIcons.download, size: 18),
        label: Text(l10n.liveAsrDownload(formatBytes(option.downloadBytes))),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SplitRow(
        leading: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _optionName(option.id, l10n),
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              _optionDesc(option.id, l10n),
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            if (progress != null) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: 220,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress.fraction.clamp(0.0, 1.0),
                    minHeight: 4,
                    color: jade,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${(progress.fraction * 100).toStringAsFixed(0)}% · '
                '${formatBytes(progress.receivedBytes)} / ${formatBytes(progress.totalBytes)}',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
        trailing: action,
      ),
    );
  }

  String _optionName(String id, AppLocalizations l10n) => switch (id) {
    'zipformer-xlarge' => l10n.liveAsrOptZipformerXlargeName,
    'zipformer-large' => l10n.liveAsrOptZipformerLargeName,
    'paraformer' => l10n.liveAsrOptParaformerName,
    kPseudoLiveAsrOptionId => l10n.liveAsrOptPseudoName,
    _ => id,
  };

  String _optionDesc(String id, AppLocalizations l10n) => switch (id) {
    'zipformer-xlarge' => l10n.liveAsrOptZipformerXlargeDesc,
    'zipformer-large' => l10n.liveAsrOptZipformerLargeDesc,
    'paraformer' => l10n.liveAsrOptParaformerDesc,
    kPseudoLiveAsrOptionId => l10n.liveAsrOptPseudoDesc,
    _ => '',
  };
}
