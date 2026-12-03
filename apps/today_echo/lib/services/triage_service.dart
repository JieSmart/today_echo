/// 任务意义三分类的装配层实现：用户动作、链路判定与「最近删除」到期清理。
///
/// - [RecordingTriageActions]：实现 UI 侧的 [TriageActions] 契约，五个动作直接
///   写回 [RecordingRepository]（UI 流会自动刷新）；
/// - [SegmentTriageRunner]：后处理链路完成后的判定环节——把文字稿行发给
///   ClaudeTriageJudge（由注入的 [SegmentTriageRunner.judge] 提供，装配层按当前
///   设置与密钥现组装），把结论写回 Recording；判定失败不外抛，落「待确认」并
///   记附注（宁可慢一步，也不误删）；
/// - [TrashPurgeRunner]：「最近删除」到期清理，挂在 RetentionRunner 的每日节奏上。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_summary/echo_summary.dart';

import '../ui/providers/providers.dart';

/// 「最近删除」的默认保留天数。
///
/// 设置里可调 1–90 天（`AppSettings.trashRetentionDays`），装配层经
/// [RecordingTriageActions.trashDays] 注入读取实现；此常量只作未注入时的兜底。
const defaultTrashRetentionDays = 30;

/// 自动重试的上限：超过后不再自动打接口，等用户手动点「重试判定」。
///
/// 无上限重试会在 API Key 失效 / 额度耗尽时每次启动、每段录完都请求一次，
/// 既浪费也把错误刷满日志。
const maxAutoTriageAttempts = 3;

/// 判定失败附注的前缀，用于跨重启累计失败次数。
const _failureNotePattern = '任务意义判定';

/// 判定失败达到上限后的附注（不再自动重试）。
const triageRetryExhaustedNote = '任务意义判定连续失败，已暂停自动重试；请检查 API Key 与网络后手动重试';

/// 一次判定的函数形态（便于测试替换；生产实现见 app_bootstrap 的接线）。
typedef TriageJudgeFn = Future<TriageDecision> Function({
  required List<String> lines,
  List<String> glossary,
});

/// 从判定失败附注里解析已失败的次数（无附注或格式不符时为 0）。
int parseFailureCount(String? note) {
  if (note == null || !note.contains(_failureNotePattern)) {
    return 0;
  }
  final match = RegExp(r'第\s*(\d+)\s*次').firstMatch(note);
  if (match == null) return 0;
  return int.tryParse(match.group(1)!) ?? 0;
}

/// 附注是否属于「判定自动重试」族（进行中或已达上限暂停）。
/// 区别于「未获得文字稿，请人工确认」这类非重试语义的附注——
/// 界面上只有本族附注才该挂「重试中 / 已暂停重试」徽标（2026-10-19
/// 第 3 轮走查 F3：此前把一切带附注的 pending 都显示成「重试中」）。
bool isTriageRetryNote(String? note) => note != null && note.contains(_failureNotePattern);

/// 判定自动重试是否仍在进行（附注属于重试族且尚未到上限暂停）。
bool isTriageAutoRetrying(String? note) => isTriageRetryNote(note) && !note!.contains('已暂停自动重试');

/// 删除磁盘上的单个文件（尽力而为：文件不存在或删除失败都跳过）。
Future<void> deleteFileQuietly(String? path) async {
  if (path == null || path.isEmpty) {
    return;
  }
  final file = File(path);
  if (!await file.exists()) {
    return;
  }
  try {
    await file.delete();
  } on FileSystemException catch (error) {
    // 删不掉（占用/权限）就留给下次清理，不影响流程。
    EchoLog.warning(EchoTag.triage, '删除音频文件失败，留给下次清理（${error.osError?.message ?? '未知原因'}）');
  }
}

/// 尽力删除一个片段的全部音频文件（raw + denoised）。
Future<void> deleteAudioFiles(Recording recording) async {
  final hasRaw = recording.rawPath.isNotEmpty;
  final hasDenoised = (recording.denoisedPath ?? '').isNotEmpty;
  EchoLog.verbose(
    EchoTag.triage,
    '删除片段 ${echoShortId(recording.id)} 的音频文件（原始=${hasRaw ? '有' : '无'}、'
    '降噪=${hasDenoised ? '有' : '无'}）',
  );
  await deleteFileQuietly(recording.rawPath);
  await deleteFileQuietly(recording.denoisedPath);
}

/// [TriageActions] 的真实实现：五个动作直接操作 [RecordingRepository]。
///
/// 状态迁移（与 triage.dart 的流转约定一致）：
/// - confirm：→ confirmed（参与总结）；
/// - reject：→ rejected，并写 trashedAt 与保留天数（进「最近删除」）；
/// - unconfirm / recover：→ pending；recover 额外清掉「最近删除」字段；
/// - deleteNow：删数据库记录 + 尽力删 raw / denoised 音频文件。
final class RecordingTriageActions implements TriageActions {
  RecordingTriageActions({required this._recordings, int Function()? trashDays, this._onError})
    : trashDays = trashDays ?? _defaultTrashDays;

  /// 「最近删除」保留天数的取值回调（当前设置模型无该字段，默认 30 天；
  /// 未来从 SettingsRepository 读取时在装配层注入即可，本类不变）。
  final int Function() trashDays;

  final RecordingRepository _recordings;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  static int _defaultTrashDays() => defaultTrashRetentionDays;

  @override
  Future<void> confirm(String recordingId) async {
    EchoLog.verbose(EchoTag.triage, '用户确认片段 ${echoShortId(recordingId)}');
    final recording = await _recordings.byId(recordingId);
    if (recording == null) {
      EchoLog.warning(EchoTag.triage, '确认失败：片段 ${echoShortId(recordingId)} 不存在');
      return;
    }
    await _recordings.upsert(_rebuild(recording, triage: TriageStatus.confirmed));
    EchoLog.debug(
      EchoTag.triage,
      '片段 ${echoShortId(recordingId)} 归置 ${recording.triage.name}→confirmed',
    );
    EchoLog.info(EchoTag.triage, '用户确认片段 ${echoShortId(recordingId)}');
  }

  @override
  Future<void> reject(String recordingId) async {
    EchoLog.verbose(EchoTag.triage, '用户拒绝片段 ${echoShortId(recordingId)}');
    final recording = await _recordings.byId(recordingId);
    if (recording == null) {
      EchoLog.warning(EchoTag.triage, '拒绝失败：片段 ${echoShortId(recordingId)} 不存在');
      return;
    }
    await _recordings.upsert(
      _rebuild(
        recording,
        triage: TriageStatus.rejected,
        trashedAt: DateTime.now(),
        trashRetentionDays: trashDays(),
      ),
    );
    EchoLog.debug(
      EchoTag.triage,
      '片段 ${echoShortId(recordingId)} 归置 ${recording.triage.name}→rejected'
      '（保留 ${trashDays()} 天）',
    );
    EchoLog.info(EchoTag.triage, '用户拒绝片段 ${echoShortId(recordingId)}（进入最近删除）');
  }

  @override
  Future<void> unconfirm(String recordingId) async {
    EchoLog.verbose(EchoTag.triage, '用户取消确认片段 ${echoShortId(recordingId)}');
    final recording = await _recordings.byId(recordingId);
    if (recording == null) {
      EchoLog.warning(EchoTag.triage, '取消确认失败：片段 ${echoShortId(recordingId)} 不存在');
      return;
    }
    await _recordings.upsert(_rebuild(recording, triage: TriageStatus.pending));
    EchoLog.debug(
      EchoTag.triage,
      '片段 ${echoShortId(recordingId)} 归置 ${recording.triage.name}→pending',
    );
    EchoLog.info(EchoTag.triage, '用户取消确认片段 ${echoShortId(recordingId)}');
  }

  @override
  Future<void> recover(String recordingId) async {
    EchoLog.verbose(EchoTag.triage, '用户恢复片段 ${echoShortId(recordingId)}');
    final recording = await _recordings.byId(recordingId);
    if (recording == null) {
      EchoLog.warning(EchoTag.triage, '恢复失败：片段 ${echoShortId(recordingId)} 不存在');
      return;
    }
    await _recordings.upsert(_rebuild(recording, triage: TriageStatus.pending));
    EchoLog.debug(EchoTag.triage, '片段 ${echoShortId(recordingId)} 从最近删除恢复为 pending');
    EchoLog.info(EchoTag.triage, '用户从最近删除恢复片段 ${echoShortId(recordingId)}');
  }

  @override
  Future<void> deleteNow(String recordingId) async {
    EchoLog.verbose(EchoTag.triage, '用户彻底删除片段 ${echoShortId(recordingId)}');
    final recording = await _recordings.byId(recordingId);
    if (recording == null) {
      EchoLog.warning(EchoTag.triage, '彻底删除失败：片段 ${echoShortId(recordingId)} 不存在');
      return;
    }
    await _recordings.delete(recordingId);
    EchoLog.info(EchoTag.triage, '用户彻底删除片段 ${echoShortId(recordingId)}');
    try {
      await deleteAudioFiles(recording);
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.triage, '删除片段 ${echoShortId(recordingId)} 的音频文件失败', error, stackTrace);
      _onError?.call(error, stackTrace);
    }
  }

  @override
  Future<void> retryTriage(String recordingId) async {
    EchoLog.verbose(EchoTag.triage, '用户手动重试判定 ${echoShortId(recordingId)}');
    final recording = await _recordings.byId(recordingId);
    if (recording == null || recording.triage != TriageStatus.pending) {
      EchoLog.warning(
        EchoTag.triage,
        '忽略重试判定：片段 ${echoShortId(recordingId)} '
        '${recording == null ? '不存在' : '当前为 ${recording.triage.name}'}',
      );
      return;
    }
    EchoLog.info(EchoTag.triage, '用户手动重试判定 ${echoShortId(recordingId)}');
    // 清掉「已暂停自动重试」附注：processCompleted 会重新把它当成待判定。
    await _recordings.upsert(
      recording.copyWith(triage: TriageStatus.processing, clearTriageMeta: true),
    );
    EchoLog.debug(EchoTag.triage, '片段 ${echoShortId(recordingId)} 归置 pending→processing（等待判定）');
  }

  /// 重建一条 Recording：迁移归置状态并清掉附注与「最近删除」字段
  /// （Recording.copyWith 的 trashedAt / trashRetentionDays / title 无法置空，
  /// 涉及清除时用全量构造）。
  static Recording _rebuild(
    Recording recording, {
    required TriageStatus triage,
    DateTime? trashedAt,
    int? trashRetentionDays,
  }) => Recording(
    id: recording.id,
    startedAt: recording.startedAt,
    duration: recording.duration,
    rawPath: recording.rawPath,
    denoisedPath: recording.denoisedPath,
    status: recording.status,
    error: recording.error,
    triage: triage,
    triageNote: null,
    trashedAt: trashedAt,
    trashRetentionDays: trashRetentionDays,
    title: recording.title,
  );
}

/// 后处理链路完成后的判定环节：把 completed 片段的文字稿行发给判定器，
/// 把 [TriageDecision] 写回 Recording。
///
/// 链路位置：降噪 → 转写 → 说话人分离 → 落库（PostProcessor，echo_core）→
/// **判定（本类）**，由 PipelineOrchestrator 在后处理完成后作为后续步骤调用
/// （见 pipeline_orchestrator.dart 的 followUps）。
///
/// 失败策略（产品定稿：宁可慢一步，也不误删）：
/// - 判定器抛 [SummaryException]（网络/鉴权等）或返回未定论：落 pending（疑似），
///   附注「任务意义判定第 N 次请求失败，自动重试中 · 未定论前按「疑似」暂存」，
///   N 从既有附注解析累计（跨重启有效），不外抛；
/// - 已有归置结论（用户手改）的片段不重复判定；判定失败暂存的 pending
///   （带失败附注）会被自动重试。
final class SegmentTriageRunner {
  SegmentTriageRunner({
    required this._recordings,
    required this._transcripts,
    required this._judge,
    this._loadSettings,
    int Function()? trashDays,
    this._onError,
  }) : _trashDays = trashDays ?? _defaultTrashDays;

  final RecordingRepository _recordings;
  final TranscriptRepository _transcripts;
  final TriageJudgeFn _judge;
  final Future<AppSettings> Function()? _loadSettings;
  final int Function() _trashDays;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  static int _defaultTrashDays() => defaultTrashRetentionDays;

  /// 扫描全部「处理完成但未定论」的片段并逐个判定（单段失败不阻断其余）。
  ///
  /// 覆盖两类：triage=processing（链路刚完成）、triage=pending 且带失败附注
  /// （上次判定失败，自动重试）。用户主动置为 pending / confirmed / rejected
  /// 的片段不在扫描范围（保护用户手改）。
  Future<void> processCompleted() async {
    final watch = Stopwatch()..start();
    final items = await _recordings.byTriage({TriageStatus.processing, TriageStatus.pending});
    EchoLog.verbose(EchoTag.triage, '判定扫描开始：候选 ${items.length} 段');
    var judged = 0;
    var skipped = 0;
    for (final recording in items) {
      if (recording.status != ProcessingStatus.completed) {
        skipped++;
        continue; // 还在链路里（recorded/denoised/failed），等下次。
      }
      final attempts = parseFailureCount(recording.triageNote);
      final retrying = recording.triage == TriageStatus.pending && attempts > 0;
      if (recording.triage != TriageStatus.processing && !retrying) {
        skipped++;
        continue;
      }
      if (attempts >= maxAutoTriageAttempts) {
        skipped++;
        EchoLog.debug(EchoTag.triage, '片段 ${echoShortId(recording.id)} 已达自动重试上限（$attempts），跳过');
        continue;
      }
      judged++;
      await process(recording.id);
    }
    EchoLog.verbose(
      EchoTag.triage,
      '判定扫描结束：判定 $judged/${items.length} 段（跳过 $skipped，'
      '${watch.elapsedMilliseconds}ms）',
    );
    if (judged > 0) {
      EchoLog.info(EchoTag.triage, '判定扫描完成，本轮判定 $judged 段待判定片段');
    }
  }

  /// 判定单个片段并写回。异常只经 [onError] 观测，不外抛。
  Future<void> process(String recordingId) async {
    final watch = Stopwatch()..start();
    final shortId = echoShortId(recordingId);
    EchoLog.verbose(EchoTag.triage, '开始判定片段 $shortId');
    try {
      final recording = await _recordings.byId(recordingId);
      if (recording == null) {
        EchoLog.warning(EchoTag.triage, '判定失败：片段 $shortId 不存在');
        return;
      }
      // 已有归置结论（含用户手改）的不覆盖；唯一例外是带失败附注的 pending
      //（判定失败暂存），允许自动重试。
      final retrying =
          recording.triage == TriageStatus.pending && parseFailureCount(recording.triageNote) > 0;
      if (recording.triage != TriageStatus.processing && !retrying) {
        EchoLog.debug(EchoTag.triage, '跳过判定片段 $shortId（当前归置 ${recording.triage.name}，非待判定）');
        return;
      }
      final transcript = await _transcripts.byRecording(recordingId);
      final utterances = transcript?.utterances ?? const [];
      if (utterances.isEmpty) {
        // 没有文字稿就没法判定：按「疑似」暂存，等人工确认。
        EchoLog.warning(EchoTag.triage, '$shortId 无文字稿，按疑似暂存，等人工确认');
        await _recordings.upsert(
          recording.copyWith(
            triage: TriageVerdict.unknown.status,
            triageNote: '未获得文字稿，无法自动判定，请人工确认',
          ),
        );
        return;
      }

      final lines = [
        for (final utterance in utterances) _formatLine(recording.startedAt, utterance),
      ];
      final glossary = await _currentGlossary();
      EchoLog.info(EchoTag.triage, '开始判定 $shortId（${lines.length} 行）');

      final TriageDecision decision;
      final judgeWatch = Stopwatch()..start();
      try {
        decision = await _judge(lines: lines, glossary: glossary);
        EchoLog.debug(
          EchoTag.triage,
          '判定请求返回 $shortId（${judgeWatch.elapsedMilliseconds}ms、'
          '结论 ${decision.verdict.name}）',
        );
      } on SummaryException catch (error, stackTrace) {
        EchoLog.error(
          EchoTag.triage,
          '判定请求失败 $shortId（${judgeWatch.elapsedMilliseconds}ms）',
          error,
          stackTrace,
        );
        _reportError(error, stackTrace);
        await _parkUndecided(recording);
        return;
      }
      await _apply(recording, decision);
      EchoLog.verbose(EchoTag.triage, '判定结束 $shortId（总 ${watch.elapsedMilliseconds}ms）');
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.triage, '判定片段 $shortId 异常', error, stackTrace);
      _reportError(error, stackTrace);
    }
  }

  /// 把判定结论写回：
  /// - yes → confirmed；maybe → pending；no → rejected（进「最近删除」）；
  /// - unknown（解析失败等未定论）→ pending + 失败附注。
  Future<void> _apply(Recording recording, TriageDecision decision) async {
    final status = decision.verdict.status;
    EchoLog.debug(
      EchoTag.triage,
      '写回判定 ${echoShortId(recording.id)}：${recording.triage.name}→${status.name}',
    );
    if (decision.verdict == TriageVerdict.unknown) {
      await _parkUndecided(recording);
      return;
    }
    EchoLog.info(
      EchoTag.triage,
      '${echoShortId(recording.id)} 判定结论：${decision.verdict.name}'
      '（${decision.title == null ? '无标题' : '已生成标题'}）',
    );
    if (status == TriageStatus.rejected) {
      await _recordings.upsert(
        Recording(
          id: recording.id,
          startedAt: recording.startedAt,
          duration: recording.duration,
          rawPath: recording.rawPath,
          denoisedPath: recording.denoisedPath,
          status: recording.status,
          error: recording.error,
          triage: TriageStatus.rejected,
          trashedAt: DateTime.now(),
          trashRetentionDays: _trashDays(),
          title: decision.title,
        ),
      );
      return;
    }
    await _recordings.upsert(
      recording.copyWith(triage: status, title: decision.title, clearTriageMeta: true),
    );
  }

  /// 未定论：落 pending（疑似）并累计失败附注；达到上限后写明「已暂停自动重试」。
  Future<void> _parkUndecided(Recording recording) async {
    final attempts = parseFailureCount(recording.triageNote) + 1;
    final note = attempts >= maxAutoTriageAttempts
        ? triageRetryExhaustedNote
        : '$_failureNotePattern第 $attempts 次请求失败，自动重试中 · 未定论前按「疑似」暂存';
    EchoLog.warning(
      EchoTag.triage,
      '${echoShortId(recording.id)} 判定未定论（第 $attempts 次'
      '${attempts >= maxAutoTriageAttempts ? '，已暂停自动重试' : '，自动重试中'}）',
    );
    await _recordings.upsert(recording.copyWith(triage: TriageStatus.pending, triageNote: note));
    EchoLog.debug(
      EchoTag.triage,
      '片段 ${echoShortId(recording.id)} 归置 ${recording.triage.name}→pending（暂存待重试）',
    );
  }

  /// 文字稿行格式：`[HH:mm:ss] 说话人 N：文本`（与每日总结的组行方式一致）。
  static String _formatLine(DateTime startedAt, Utterance utterance) {
    final at = startedAt.add(utterance.start);
    final speaker = utterance.speaker;
    final prefix = speaker == null ? '' : '说话人 $speaker：';
    return '[${formatClockLabel(at)}] $prefix${utterance.text}';
  }

  Future<List<String>> _currentGlossary() async {
    final loader = _loadSettings;
    if (loader == null) {
      return const [];
    }
    try {
      return (await loader()).glossary;
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.triage, '读取判定术语表失败，按空术语表继续', error, stackTrace);
      _reportError(error, stackTrace);
      return const [];
    }
  }

  void _reportError(Object error, StackTrace stackTrace) {
    _onError?.call(error, stackTrace);
  }
}

/// 「最近删除」到期清理：逐个彻底删除已到期片段（数据库记录 + 音频文件）。
///
/// 挂在 RetentionRunner 的每日节奏上（启动跑一次 + 每 24 小时一次），
/// 复用 [deleteAudioFiles] 与 [RecordingTriageActions.deleteNow] 同一套删除逻辑。
final class TrashPurgeRunner {
  TrashPurgeRunner({required this._recordings, this._onError});

  final RecordingRepository _recordings;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  /// 扫描全部到期片段并彻底删除（单个失败不阻断其余）。
  Future<void> scanAll() async {
    final watch = Stopwatch()..start();
    final List<Recording> expired;
    try {
      expired = await _recordings.expiredTrash();
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.retention, '查询最近删除到期片段失败', error, stackTrace);
      _reportError(error, stackTrace);
      return;
    }
    if (expired.isEmpty) {
      EchoLog.verbose(EchoTag.retention, '最近删除没有到期片段（${watch.elapsedMilliseconds}ms）');
      return;
    }
    EchoLog.info(EchoTag.retention, '最近删除到期 ${expired.length} 段，开始清理');
    var deleted = 0;
    for (final recording in expired) {
      try {
        await _recordings.delete(recording.id);
        await deleteAudioFiles(recording);
        deleted++;
      } catch (error, stackTrace) {
        EchoLog.error(
          EchoTag.retention,
          '彻底删除到期片段 ${echoShortId(recording.id)} 失败',
          error,
          stackTrace,
        );
        _reportError(error, stackTrace);
      }
    }
    EchoLog.info(
      EchoTag.retention,
      '最近删除清理完成：删除 $deleted/${expired.length} 段（${watch.elapsedMilliseconds}ms）',
    );
  }

  void _reportError(Object error, StackTrace stackTrace) {
    _onError?.call(error, stackTrace);
  }
}
