/// `TranscriptRepository` 的 drift 实现：文字稿覆盖保存与全文检索。
library;

import 'package:drift/drift.dart';
import 'package:echo_core/echo_core.dart';

import '../db/echo_database.dart';
import '../db/search.dart';

/// 文字稿仓储。检索策略：
///
/// - 查询不足 [minTrigramChars] 个字符（中文 1~2 字）时，FTS5 trigram 无法命中，
///   回退为 `LIKE '%q%'`（转义 `%` `_`，参数绑定防注入）；
/// - 3 个字符及以上走 FTS MATCH，输入整体加引号成短语，特殊字符按字面量匹配。
class DriftTranscriptRepository implements TranscriptRepository {
  /// 绑定数据库实例。
  DriftTranscriptRepository(this._db);

  final EchoDatabase _db;

  /// 检索共用的 SELECT 主体：句子联录音片段，按片段开始时间倒序、句内序号倒序。
  /// `{match}` 由调用方按 LIKE / FTS 分支替换；`{trashFilter}` 按是否包含
  /// 最近删除替换；`?` 依次绑定匹配串与 limit / offset。
  static const String _baseSql = '''
SELECT u.recording_id AS recording_id, u.idx AS idx,
       u.start_ms AS start_ms, u.end_ms AS end_ms,
       u.body AS body, u.speaker AS speaker
FROM utterances u
JOIN recordings r ON r.id = u.recording_id
WHERE {match}{trashFilter}
ORDER BY r.started_at_ms DESC, u.idx DESC
LIMIT ? OFFSET ?''';

  @override
  Future<void> save(Transcript transcript) async {
    try {
      await _db.transaction(() async {
        final deleteOld = _db.delete<$UtterancesTable, UtteranceRow>(_db.utterances)
          ..where((t) => t.recordingId.equals(transcript.recordingId));
        await deleteOld.go();
        if (transcript.utterances.isEmpty) {
          return;
        }
        await _db.batch((b) {
          for (final (idx, u) in transcript.utterances.indexed) {
            b.insert<$UtterancesTable, UtteranceRow>(
              _db.utterances,
              UtterancesCompanion.insert(
                recordingId: transcript.recordingId,
                idx: idx,
                startMs: u.start.inMilliseconds,
                endMs: u.end.inMilliseconds,
                body: u.text,
                speaker: Value(u.speaker),
              ),
            );
          }
        });
      });
      EchoLog.debug('数据', '文字稿已保存：片段 ${transcript.recordingId}，${transcript.utterances.length} 句');
    } catch (error, stackTrace) {
      EchoLog.error(
        '数据',
        '文字稿保存失败：片段 ${transcript.recordingId}，${transcript.utterances.length} 句',
        error,
        stackTrace,
      );
      rethrow;
    }
  }

  @override
  Future<Transcript?> byRecording(String recordingId) async {
    final query = _db.select<$UtterancesTable, UtteranceRow>(_db.utterances)
      ..where((t) => t.recordingId.equals(recordingId))
      ..orderBy([(t) => OrderingTerm.asc(t.idx)]);
    final rows = await query.get();
    if (rows.isEmpty) {
      EchoLog.debug('数据', '文字稿查询：片段 $recordingId 无内容');
      return null;
    }
    // 读取时把说话人簇 id 重排为连续 1..K：旧数据落库时未重排（真机实测
    // 出现 {1,10,11}，全库最大 192），在读取口统一治疗，界面、判定请求与
    // 总结请求拿到的都是连续编号（2026-10-19 第 3 轮走查发现）。
    final mapped = rows.map(_mapUtterance).toList();
    final renumbered = renumberUtteranceSpeakers(mapped);
    EchoLog.debug('数据', '文字稿查询：片段 $recordingId，${renumbered.length} 句');
    return Transcript(recordingId: recordingId, utterances: renumbered);
  }

  @override
  Future<List<TranscriptHit>> search(
    String query, {
    int limit = 50,
    int offset = 0,
    bool includeTrashed = false,
  }) async {
    final q = query.trim();
    if (q.isEmpty || limit <= 0 || offset < 0) {
      return const [];
    }
    final watch = Stopwatch()..start();
    final trashFilter = includeTrashed ? '' : ' AND r.trashed_at_ms IS NULL';
    if (supportsTrigram(q)) {
      try {
        final hits = await _runQuery(q, trashFilter, limit, offset, useFts: true);
        EchoLog.debug(
          '数据',
          '全文检索（FTS）：${hits.length} 条，查询 ${q.runes.length} 字，'
              'offset $offset，${watch.elapsedMilliseconds}ms',
        );
        return hits;
      } catch (error, stackTrace) {
        // FTS 索引缺失/损坏（旧库迁移失败、索引表被删）时降级 LIKE，
        // 不让「能搜到」这件事依赖索引是否健在。
        echoLogError('数据', 'FTS 查询失败，回退 LIKE 检索', error, stackTrace);
      }
    }
    try {
      final hits = await _runQuery(q, trashFilter, limit, offset, useFts: false);
      EchoLog.debug(
        '数据',
        '全文检索（LIKE）：${hits.length} 条，查询 ${q.runes.length} 字，'
            'offset $offset，${watch.elapsedMilliseconds}ms',
      );
      return hits;
    } catch (error, stackTrace) {
      EchoLog.error('数据', '全文检索失败（LIKE）', error, stackTrace);
      rethrow;
    }
  }

  Future<List<TranscriptHit>> _runQuery(
    String query,
    String trashFilter,
    int limit,
    int offset, {
    required bool useFts,
  }) async {
    var sql = _baseSql.replaceFirst('{trashFilter}', trashFilter);
    final String matchParam;
    if (useFts) {
      sql = sql.replaceFirst(
        '{match}',
        'u.rowid IN (SELECT rowid FROM $utterancesFtsName '
            'WHERE $utterancesFtsName MATCH ?)',
      );
      matchParam = ftsPhrase(query);
    } else {
      sql = sql.replaceFirst('{match}', "u.body LIKE ? ESCAPE '$likeEscapeChar'");
      matchParam = likePattern(query);
    }

    final rows = await _db
        .customSelect(
          sql,
          variables: [Variable<String>(matchParam), Variable<int>(limit), Variable<int>(offset)],
          readsFrom: {_db.utterances, _db.recordings},
        )
        .get();

    return rows.map(_mapHit).toList();
  }

  Utterance _mapUtterance(UtteranceRow row) => Utterance(
    start: Duration(milliseconds: row.startMs),
    end: Duration(milliseconds: row.endMs),
    text: row.body,
    speaker: row.speaker,
  );

  TranscriptHit _mapHit(QueryRow row) {
    final utterance = Utterance(
      start: Duration(milliseconds: row.read<int>('start_ms')),
      end: Duration(milliseconds: row.read<int>('end_ms')),
      text: row.read<String>('body'),
      speaker: row.readNullable<int>('speaker'),
    );
    return TranscriptHit(recordingId: row.read<String>('recording_id'), utterance: utterance);
  }
}
