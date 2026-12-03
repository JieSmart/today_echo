/// 版本更新后首次启动展示 GitHub Release notes。
///
/// 启动后（引导已完成）比较「当前版本」与「上次已展示的版本」：不同才拉取
/// 当前 tag 的 release notes 并弹一次窗；关闭后写回已见版本。拉取失败不写，
/// 下次启动再试；release 不存在或 notes 为空则直接写回，避免反复请求。
/// 崩溃提示优先：崩溃检查/弹窗期间不弹，等它结束后再检查。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';
import '../providers/providers.dart';

/// 包住 App home 的更新说明检查器（`TodayEchoApp` 挂在崩溃提示内层）。
final class ChangelogPromptHost extends ConsumerStatefulWidget {
  const ChangelogPromptHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ChangelogPromptHost> createState() => _ChangelogPromptHostState();
}

final class _ChangelogPromptHostState extends ConsumerState<ChangelogPromptHost> {
  bool _checking = false;

  /// 本次启动已完成（或已放弃）检查；引导未完成时不置位，等完成后再触发。
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleCheck());
  }

  @override
  Widget build(BuildContext context) {
    // 引导完成后触发一次（首帧时 settings 通常已就绪，两条路径由 _checked
    // 去重）。
    final onboardingDone = ref.watch(settingsProvider).value?.onboardingDone ?? false;
    if (onboardingDone) _scheduleCheck();

    // 崩溃提示结束后补一次（启动时若它正在检查/展示，本次检查会先跳过）。
    ref.listen<bool>(crashPromptActiveProvider, (previous, next) {
      if (previous == true && !next) _scheduleCheck();
    });
    return widget.child;
  }

  void _scheduleCheck() {
    if (_checked || _checking || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_check());
    });
  }

  Future<void> _check() async {
    if (_checking || _checked || !mounted) return;
    // 崩溃提示优先：正在检查或展示时什么都不做，等它结束的回调再触发。
    if (ref.read(crashPromptActiveProvider)) return;

    final settings = ref.read(settingsProvider).value;
    if (settings == null || !settings.onboardingDone) return;

    _checking = true;
    _checked = true;
    try {
      final localState = ref.read(appLocalStateProvider);
      final version = ref.read(appVersionProvider).version;
      final seen = await localState.readChangelogSeenVersion();
      if (!mounted || seen == version) return;
      EchoLog.debug('启动', '检查版本更新说明：$version');

      final release = await ref.read(updateCheckerProvider).releaseForVersion(version);
      if (!mounted) return;

      // 该版本没有 release 或 notes 为空：记下已处理，下次启动不再请求。
      if (release == null || release.notes.trim().isEmpty) {
        EchoLog.debug('启动', '版本 $version 无更新说明，记下已见');
        await localState.writeChangelogSeenVersion(version);
        return;
      }

      // 拉取期间崩溃提示出现了：本次不弹也不写，下次启动再展示。
      if (ref.read(crashPromptActiveProvider)) return;

      EchoLog.info('启动', '展示版本更新说明（$version）');
      await prism.showFloatingDialog<void>(
        context: context,
        dismissible: false,
        child: _ChangelogDialog(version: version, notes: release.notes),
      );
      if (!mounted) return;
      await localState.writeChangelogSeenVersion(version);
    } catch (error, stackTrace) {
      // 网络/解析异常不写已见版本：下次启动自动重试。
      EchoLog.error('启动', '拉取版本更新说明失败', error, stackTrace);
    } finally {
      _checking = false;
    }
  }
}

/// 更新说明弹窗本体：标题 + 带版本说明 + 可滚动的简化 Markdown 正文。
final class _ChangelogDialog extends StatelessWidget {
  const _ChangelogDialog({required this.version, required this.notes});

  final String version;
  final String notes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final blocks = _parseNotes(_extractChangelogSection(notes));

    return prism.AlertDialog(
      title: l10n.changelogTitle,
      actions: [
        prism.FilledButton(
          key: const Key('changelog-dismiss'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.changelogDismiss),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.changelogIntro(version)),
          if (blocks.isNotEmpty) ...[
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [for (final block in blocks) _NoteBlockView(block: block)],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

enum _NoteKind { heading, bullet, paragraph }

/// 一行解析结果；不保留原始 Markdown 记号。
final class _NoteBlock {
  const _NoteBlock(this.kind, this.text);

  final _NoteKind kind;
  final String text;
}

/// 只取 Release notes 的「本次更新」段落：从标题行（`#` ~ `###`）开始，
/// 到下一个同级或更高级标题为止，安装说明、数据目录等尾部段落不进入正文。
/// 找不到该标题时回退整段 notes（兼容旧 release 只有安装说明的情况）。
String _extractChangelogSection(String notes) {
  final lines = notes.split('\n');
  final headingPattern = RegExp(r'^(#{1,3})\s+本次更新\s*$');
  final anyHeadingPattern = RegExp(r'^(#{1,6})\s+');

  var start = -1;
  var level = 0;
  for (var i = 0; i < lines.length; i++) {
    final match = headingPattern.firstMatch(lines[i].trim());
    if (match != null) {
      start = i;
      level = match.group(1)!.length;
      break;
    }
  }
  if (start < 0) return notes;

  final section = <String>[lines[start]];
  for (var i = start + 1; i < lines.length; i++) {
    final match = anyHeadingPattern.firstMatch(lines[i].trim());
    if (match != null && match.group(1)!.length <= level) break;
    section.add(lines[i]);
  }
  return section.join('\n');
}

/// 极简 Release notes 行解析：`#` 标题、`-` / `*` 列表项、空行；其余行按
/// 普通段落展示。行内粗体 / 代码标记会剥掉，避免星号直接糊在界面上。
List<_NoteBlock> _parseNotes(String notes) {
  final blocks = <_NoteBlock>[];
  for (final raw in notes.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    // 分隔线（--- / *** / ___）没有信息量。
    if (RegExp(r'^([-*_]\s*){3,}$').hasMatch(line)) continue;

    final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(line);
    if (heading != null) {
      final text = _stripInlineMarkdown(heading.group(2)!);
      if (text.isNotEmpty) blocks.add(_NoteBlock(_NoteKind.heading, text));
      continue;
    }

    final bullet = RegExp(r'^[-*+]\s+(.*)$').firstMatch(line);
    if (bullet != null) {
      final text = _stripInlineMarkdown(bullet.group(1)!);
      if (text.isNotEmpty) blocks.add(_NoteBlock(_NoteKind.bullet, text));
      continue;
    }

    final text = _stripInlineMarkdown(line);
    if (text.isNotEmpty) blocks.add(_NoteBlock(_NoteKind.paragraph, text));
  }
  return blocks;
}

/// 去掉行内 Markdown 强调/代码记号；链接保留「文字（地址）」可读形式。
String _stripInlineMarkdown(String text) {
  var result = text
      .replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
        (match) => '${match.group(1)} (${match.group(2)})',
      )
      .replaceAll('**', '')
      .replaceAll('__', '')
      .replaceAll('`', '');
  result = result.replaceAll(RegExp(r'\s+'), ' ').trim();
  return result;
}

final class _NoteBlockView extends StatelessWidget {
  const _NoteBlockView({required this.block});

  final _NoteBlock block;

  @override
  Widget build(BuildContext context) {
    switch (block.kind) {
      case _NoteKind.heading:
        return Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Text(block.text, style: prism.AppTextStyle.body.of(context, emphasized: true)),
        );
      case _NoteKind.bullet:
        return Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 16, child: Text('•', style: prism.AppTextStyle.body.of(context))),
              Expanded(child: Text(block.text, style: prism.AppTextStyle.body.of(context))),
            ],
          ),
        );
      case _NoteKind.paragraph:
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(block.text, style: prism.AppTextStyle.body.of(context)),
        );
    }
  }
}
