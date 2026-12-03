/// 设置页「数据存储路径」行（仅 macOS 显示）：显示当前数据根（中段省略），
/// 「更改…」经 file_selector 选目录 → 校验（可写 / 空间）→ 确认对话框
/// （迁移并切换 / 仅切换不迁移 / 取消）→ 迁移进度 → 完成后可立即重启。
///
/// 迁移由 StorageLocationService 完成（停录音 → VACUUM INTO 快照数据库
/// → isolate 复制其余目录 → 校验 → 写指针）；失败绝不写指针，旧数据不动，
/// 应用全程可用（不关库）。切换后需重启生效。
///
/// 环 10（TECH §3.7）：全部弹窗换 `prism.showFloatingDialog` +
/// `prism.AlertDialog`（进度弹窗 `dismissible: false` + `LinearProgressIndicator`）；
/// 轻提示走顶部 `BannerHost`（失败 = error 级）。
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:echo_core/echo_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../../platform/process_restart.dart';
import '../../../services/storage_location_service.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';

/// 确认对话框的三选结果。
enum _StorageChoice { migrate, switchOnly }

/// 「数据存储路径」行。
final class StoragePathRow extends ConsumerStatefulWidget {
  const StoragePathRow({super.key});

  @override
  ConsumerState<StoragePathRow> createState() => _StoragePathRowState();
}

final class _StoragePathRowState extends ConsumerState<StoragePathRow> {
  bool _busy = false;

  Future<void> _pickAndConfirm() async {
    if (_busy) {
      return;
    }
    EchoLog.info('界面', '设置页点击「更改存储位置」');
    setState(() => _busy = true);
    final service = ref.read(storageLocationServiceProvider);
    final l10n = AppLocalizations.of(context)!;
    try {
      final selected = await getDirectoryPath();
      if (!mounted || selected == null) {
        EchoLog.debug('界面', '存储位置选择取消');
        return;
      }
      EchoLog.debug('界面', '存储位置已选中（目录末级=${_lastSegment(selected)}）');
      // 迁移前预检：七项检查全过才进确认对话框（检查细节落日志）。
      final report = await service.preflight(selected);
      if (!mounted) {
        return;
      }
      if (!report.allPassed) {
        final failure = report.firstFailure!;
        EchoLog.warning('数据', '存储位置预检未通过：$failure');
        _showBanner(context, switch (failure.failure!) {
          PreflightFailureKind.pathRelation => l10n.storageTargetInvalid,
          PreflightFailureKind.targetNotEmpty => l10n.storageTargetNotEmpty,
          PreflightFailureKind.notWritable => l10n.storageTargetNotWritable,
          PreflightFailureKind.insufficientSpace => l10n.storageTargetNotEnoughSpace,
          // 目标形态 / 源数据问题：通用文案，细节在日志。
          _ => l10n.storagePreflightFailed,
        });
        return;
      }
      EchoLog.info('数据', '存储位置预检通过（目录末级=${_lastSegment(selected)}）');
      await _confirm(service, selected);
    } catch (error, stackTrace) {
      // 选目录插件异常 / 写指针失败等：兜底提示，不让异常悬空。
      EchoLog.error('后台错误', '更改存储位置失败', error, stackTrace);
      if (mounted) {
        _showBanner(context, l10n.storageChangeFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// 日志只露目录末级，不打印完整本地路径。
  static String _lastSegment(String path) {
    final parts = path.split(Platform.pathSeparator).where((p) => p.isNotEmpty).toList();
    return parts.isEmpty ? '（根）' : parts.last;
  }

  Future<void> _confirm(StorageLocationService service, String target) async {
    final l10n = AppLocalizations.of(context)!;
    final choice = await prism.showFloatingDialog<_StorageChoice>(
      context: context,
      child: prism.AlertDialog(
        title: l10n.storageMigrateTitle,
        actions: [
          prism.TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
          prism.TextButton(
            key: const Key('storage-confirm-switch'),
            onPressed: () => Navigator.of(context).pop(_StorageChoice.switchOnly),
            child: Text(l10n.storageSwitchOnly),
          ),
          prism.FilledButton(
            key: const Key('storage-confirm-migrate'),
            onPressed: () => Navigator.of(context).pop(_StorageChoice.migrate),
            child: Text(l10n.storageMigrateAndSwitch),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _monoText(_ellipsis(target)),
            const SizedBox(height: 10),
            Text(l10n.storageMigrateQuestion),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) {
      return;
    }
    if (choice == _StorageChoice.switchOnly) {
      EchoLog.info('数据', '存储位置选择「仅切换不迁移」');
      await service.switchOnly(targetPath: target);
      if (mounted) {
        await _showDoneDialog();
      }
      return;
    }
    EchoLog.info('数据', '存储位置选择「迁移并切换」');
    await _migrateWithProgress(service, target);
  }

  /// 迁移并阻断在进度层：各阶段有文案（检查 / 快照 / 复制 / 校验），失败
  /// 弹窗带具体原因。
  Future<void> _migrateWithProgress(StorageLocationService service, String target) async {
    final l10n = AppLocalizations.of(context)!;
    // 弹窗都走根 Navigator（环 3 起主壳为单 Navigator：PrismApp 的
    // WidgetsApp Navigator + IndexedStack，无嵌套 Navigator——旧 StatefulShellRoute
    // 陷阱已随环 3 重写消失；rootNavigator 取法保持，单 Navigator 下即同一
    // 实例，pop 关闭进度框不会弹掉页面路由）。
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    final progress = ValueNotifier<double?>(null);
    final phase = ValueNotifier<MigrationPhase?>(null);
    final migrating = service.migrate(
      targetPath: target,
      onPhase: (value) {
        EchoLog.debug('数据', '存储迁移阶段：${value.name}');
        phase.value = value;
      },
      onProgress: (copied, total) {
        progress.value = total == 0 ? 1 : copied / total;
      },
    );
    unawaited(
      prism.showFloatingDialog<void>(
        context: context,
        // 迁移进行中不可点外关闭（避免进度框被关、后台仍迁移的错位）。
        dismissible: false,
        child: _MigrationProgressDialog(notifier: progress, phaseNotifier: phase),
      ),
    );
    Object? error;
    try {
      await migrating;
    } catch (caught) {
      error = caught;
    }
    if (rootNavigator.canPop()) {
      rootNavigator.pop();
    }
    if (!mounted) {
      return;
    }
    if (error == null) {
      EchoLog.info('数据', '存储位置迁移完成');
      await _showDoneDialog();
    } else {
      EchoLog.error('数据', '存储位置迁移失败', error);
      final reason = switch (error) {
        // 预检 / 快照等失败自带中文原因，直接给用户看。
        final StorageMigrationException e => e.reason,
        _ => error.toString(),
      };
      await prism.showFloatingDialog<void>(
        context: context,
        child: prism.AlertDialog(
          title: l10n.storageMigrateFailedTitle,
          actions: [
            prism.TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.ok)),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.storageMigrateFailed),
              const SizedBox(height: 10),
              _monoReason(reason),
            ],
          ),
        ),
      );
    }
  }

  /// 完成提示 + 「立即重启」；拉起失败降级为提示手动重启。
  Future<void> _showDoneDialog() async {
    final l10n = AppLocalizations.of(context)!;
    await prism.showFloatingDialog<void>(
      context: context,
      child: prism.AlertDialog(
        title: l10n.storageMigrateDoneTitle,
        actions: [
          prism.FilledButton(
            key: const Key('storage-restart-now'),
            onPressed: () async {
              final restarted = await restartApp();
              if (!restarted && mounted) {
                Navigator.of(context).pop();
                _showBanner(context, l10n.storageRestartManually);
              }
            },
            child: Text(l10n.storageRestartNow),
          ),
        ],
        child: Text(l10n.storageMigrateDone),
      ),
    );
  }

  /// 轻提示：失败一律 error 级（UI.md §2.2a——成功/处理中才 info 中性，
  /// 本行全部是失败提示）。顶部 Banner 由 PrismApp 的 BannerHost 承载。
  void _showBanner(BuildContext context, String message) {
    prism.BannerHost.maybeOf(context)?.show(message, level: prism.BannerLevel.error);
  }

  /// 路径中段省略：留头部与尾部，中间一长串截断。
  static String _ellipsis(String path, {int head = 26, int tail = 18}) {
    if (path.length <= head + tail + 1) {
      return path;
    }
    return '${path.substring(0, head)}…${path.substring(path.length - tail)}';
  }

  Widget _monoText(String text) => Text(
    text,
    style: prism.AppTextStyle.caption1
        .of(context)
        .copyWith(fontFamily: EchoFonts.mono, fontFamilyFallback: EchoFonts.monoFallback),
  );

  /// 失败弹窗里的具体原因（mono 小字，可长文本换行）。
  Widget _monoReason(String text) => Text(
    text,
    style: prism.AppTextStyle.caption1
        .of(context)
        .copyWith(
          fontFamily: EchoFonts.mono,
          fontFamilyFallback: EchoFonts.monoFallback,
          color: prism.ColorScheme.of(context).onSurfaceVariant,
        ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentPath = ref.watch(storageLocationServiceProvider).currentRootPath;
    return Column(
      children: [
        prism.ListRow(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.settingsStoragePath,
                style: prism.AppTextStyle.body.of(context, emphasized: true),
              ),
              const SizedBox(height: 1),
              _monoText(_ellipsis(currentPath)),
            ],
          ),
          trailing: prism.OutlinedButton(
            key: const Key('storage-path-change'),
            onPressed: _busy ? null : _pickAndConfirm,
            child: Text(l10n.settingsStoragePathChange),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        ),
        prism.Divider(height: 1, thickness: 1),
      ],
    );
  }
}

/// 迁移进度对话框（不可点外关闭）：阶段文案 + 细进度带 + mono 百分数。
/// 复制阶段有百分比；其余阶段不定态进度带 + 阶段文案。
final class _MigrationProgressDialog extends StatelessWidget {
  const _MigrationProgressDialog({required this.notifier, required this.phaseNotifier});

  final ValueNotifier<double?> notifier;
  final ValueNotifier<MigrationPhase?> phaseNotifier;

  /// 阶段文案（复制阶段由百分数自明，不再叠加文案）。
  static String _phaseLabel(MigrationPhase phase, AppLocalizations l10n) => switch (phase) {
    MigrationPhase.preflight => l10n.storagePhasePreflight,
    MigrationPhase.stopRecording => l10n.storagePhaseStopRecording,
    MigrationPhase.snapshot => l10n.storagePhaseSnapshot,
    MigrationPhase.verify => l10n.storagePhaseVerify,
    MigrationPhase.pointer => l10n.storagePhasePointer,
    MigrationPhase.copy => '',
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = prism.ColorScheme.of(context);
    return prism.AlertDialog(
      title: l10n.storageMigrateProgress,
      child: ValueListenableBuilder<double?>(
        valueListenable: notifier,
        builder: (context, value, _) {
          final progress = value;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // null = 非复制阶段，不定态；有值后为定态（prism 版自带圆角）。
              prism.LinearProgressIndicator(value: progress),
              const SizedBox(height: 10),
              ValueListenableBuilder<MigrationPhase?>(
                valueListenable: phaseNotifier,
                builder: (context, phase, _) {
                  final label = phase == null ? '' : _phaseLabel(phase, l10n);
                  return Text(
                    label,
                    style: prism.AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: scheme.onSurfaceVariant),
                  );
                },
              ),
              const SizedBox(height: 4),
              Text(
                progress == null ? '--' : '${(progress * 100).round()}%',
                textAlign: TextAlign.end,
                style: prism.AppTextStyle.caption1
                    .of(context)
                    .copyWith(
                      fontFamily: EchoFonts.mono,
                      fontFamilyFallback: EchoFonts.monoFallback,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          );
        },
      ),
    );
  }
}
