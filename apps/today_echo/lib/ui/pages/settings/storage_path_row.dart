/// 设置页「数据存储路径」行（仅 macOS 显示）：显示当前数据根（中段省略），
/// 「更改…」经 file_selector 选目录 → 校验（可写 / 空间）→ 确认对话框
/// （迁移并切换 / 仅切换不迁移 / 取消）→ 迁移进度 → 完成后可立即重启。
///
/// 迁移由 StorageLocationService 完成（停录音 → VACUUM INTO 快照数据库
/// → isolate 复制其余目录 → 校验 → 写指针）；失败绝不写指针，旧数据不动，
/// 应用全程可用（不关库）。切换后需重启生效。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../platform/process_restart.dart';
import '../../../services/storage_location_service.dart';
import '../../providers/providers.dart';
import '../../theme/theme.dart';
import '../../widgets/split_row.dart';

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
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final service = ref.read(storageLocationServiceProvider);
    final l10n = AppLocalizations.of(context)!;
    try {
      final selected = await getDirectoryPath();
      if (!mounted || selected == null) {
        return;
      }
      // 迁移前预检：七项检查全过才进确认对话框（检查细节落日志）。
      final report = await service.preflight(selected);
      if (!mounted) {
        return;
      }
      if (!report.allPassed) {
        final failure = report.firstFailure!;
        echoLog('数据', '存储位置预检未通过：$failure');
        _showInfoSnackBar(messenger, switch (failure.failure!) {
          PreflightFailureKind.pathRelation => l10n.storageTargetInvalid,
          PreflightFailureKind.targetNotEmpty => l10n.storageTargetNotEmpty,
          PreflightFailureKind.notWritable => l10n.storageTargetNotWritable,
          PreflightFailureKind.insufficientSpace => l10n.storageTargetNotEnoughSpace,
          // 目标形态 / 源数据问题：通用文案，细节在日志。
          _ => l10n.storagePreflightFailed,
        });
        return;
      }
      await _confirm(service, selected);
    } catch (error, stackTrace) {
      // 选目录插件异常 / 写指针失败等：兜底提示，不让异常悬空。
      echoLogError('后台错误', '更改存储位置失败', error, stackTrace);
      _showInfoSnackBar(messenger, l10n.storageChangeFailed);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirm(StorageLocationService service, String target) async {
    final l10n = AppLocalizations.of(context)!;
    final choice = await showDialog<_StorageChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.storageMigrateTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _monoText(_ellipsis(target)),
            const SizedBox(height: 10),
            Text(l10n.storageMigrateQuestion),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(l10n.cancel)),
          TextButton(
            key: const Key('storage-confirm-switch'),
            onPressed: () => Navigator.of(dialogContext).pop(_StorageChoice.switchOnly),
            child: Text(l10n.storageSwitchOnly),
          ),
          FilledButton(
            key: const Key('storage-confirm-migrate'),
            onPressed: () => Navigator.of(dialogContext).pop(_StorageChoice.migrate),
            child: Text(l10n.storageMigrateAndSwitch),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) {
      return;
    }
    if (choice == _StorageChoice.switchOnly) {
      await service.switchOnly(targetPath: target);
      if (mounted) {
        await _showDoneDialog();
      }
      return;
    }
    await _migrateWithProgress(service, target);
  }

  /// 迁移并阻断在进度层：各阶段有文案（检查 / 快照 / 复制 / 校验），失败
  /// 弹窗带具体原因。
  Future<void> _migrateWithProgress(StorageLocationService service, String target) async {
    final l10n = AppLocalizations.of(context)!;
    // 弹窗都走根 Navigator（showDialog 默认 useRootNavigator: true）；设置页
    // 在 StatefulShellRoute 的嵌套 Navigator 里，用 Navigator.of(context)
    // 关弹窗会弹掉页面路由、留下进度框（实测发生过）。
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    final progress = ValueNotifier<double?>(null);
    final phase = ValueNotifier<MigrationPhase?>(null);
    final migrating = service.migrate(
      targetPath: target,
      onPhase: (value) => phase.value = value,
      onProgress: (copied, total) {
        progress.value = total == 0 ? 1 : copied / total;
      },
    );
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) =>
            _MigrationProgressDialog(notifier: progress, phaseNotifier: phase),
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
      await _showDoneDialog();
    } else {
      final reason = switch (error) {
        // 预检 / 快照等失败自带中文原因，直接给用户看。
        final StorageMigrationException e => e.reason,
        _ => error.toString(),
      };
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.storageMigrateFailedTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.storageMigrateFailed),
              const SizedBox(height: 10),
              _monoReason(reason),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(l10n.ok)),
          ],
        ),
      );
    }
  }

  /// 完成提示 + 「立即重启」；拉起失败降级为提示手动重启。
  Future<void> _showDoneDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.maybeOf(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.storageMigrateDoneTitle),
        content: Text(l10n.storageMigrateDone),
        actions: [
          FilledButton(
            key: const Key('storage-restart-now'),
            onPressed: () async {
              final restarted = await restartApp();
              if (!restarted && dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
                _showInfoSnackBar(messenger, l10n.storageRestartManually);
              }
            },
            child: Text(l10n.storageRestartNow),
          ),
        ],
      ),
    );
  }

  void _showInfoSnackBar(ScaffoldMessengerState? messenger, String message) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
    style: Theme.of(context).textTheme.labelSmall
        ?.copyWith(fontFamily: EchoFonts.mono, fontFamilyFallback: EchoFonts.monoFallback),
  );

  /// 失败弹窗里的具体原因（mono 小字，可长文本换行）。
  Widget _monoReason(String text) => Text(
    text,
    style: Theme.of(context).textTheme.labelSmall?.copyWith(
      fontFamily: EchoFonts.mono,
      fontFamilyFallback: EchoFonts.monoFallback,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final currentPath = ref.watch(storageLocationServiceProvider).currentRootPath;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.echo.hairline)),
      ),
      child: SplitRow(
        spacing: 14,
        runSpacing: 10,
        leading: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.settingsStoragePath,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 1),
            _monoText(_ellipsis(currentPath)),
          ],
        ),
        trailing: OutlinedButton(
          key: const Key('storage-path-change'),
          onPressed: _busy ? null : _pickAndConfirm,
          child: Text(l10n.settingsStoragePathChange),
        ),
      ),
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
    return AlertDialog(
      title: Text(l10n.storageMigrateProgress),
      content: ValueListenableBuilder<double?>(
        valueListenable: notifier,
        builder: (context, value, _) {
          final progress = value;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 4,
                child: LinearProgressIndicator(
                  // null = 非复制阶段，不定态；有值后为定态。
                  value: progress,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 10),
              ValueListenableBuilder<MigrationPhase?>(
                valueListenable: phaseNotifier,
                builder: (context, phase, _) {
                  final label = phase == null ? '' : _phaseLabel(phase, l10n);
                  return Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  );
                },
              ),
              const SizedBox(height: 4),
              Text(
                progress == null ? '--' : '${(progress * 100).round()}%',
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontFamily: EchoFonts.mono,
                  fontFamilyFallback: EchoFonts.monoFallback,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
