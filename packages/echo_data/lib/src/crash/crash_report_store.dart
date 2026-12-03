/// 崩溃报告的文件存储：数据根 `crashes/<时间戳>-<短id>.json`。
///
/// 容错哲学与 `LlmConfigRepository` 对齐：读不出来 / JSON 损坏 / 字段类型
/// 不符都跳过该文件，绝不因为一条坏报告挡住启动提示或根目录扫描。
/// 所有写入先过 [CrashReport.sanitized]，原子写（`.tmp` + rename）。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';

import '../paths/echo_paths.dart';

final class FileCrashReportStore implements CrashReportStore {
  FileCrashReportStore(this._paths);

  final EchoPaths _paths;

  /// 崩溃报告最多保留条数；超出时只删最旧的**已展示**报告。
  static const int maxStoredReports = 20;

  @override
  Future<void> save(CrashReport report) async {
    final safe = report.sanitized();
    final id = safe.id.isEmpty ? CrashReport.newId(safe.occurredAt) : safe.id;
    final normalized = safe.id.isEmpty ? safe.copyWith(id: id) : safe;
    final file = _fileFor(normalized);
    try {
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(normalized.toJson()), flush: true);
      await tmp.rename(file.path);
      EchoLog.debug('数据', '崩溃报告已保存：${normalized.id}（${normalized.errorType}）');
    } catch (error, stackTrace) {
      EchoLog.error('数据', '崩溃报告保存失败：${normalized.id}（${error.runtimeType}）', null, stackTrace);
      rethrow;
    }
    await _prune();
  }

  /// 只清最旧的已展示报告，未展示（还没提示用户）的一条都不删。
  Future<void> _prune() async {
    try {
      final all = await loadAll();
      if (all.length <= maxStoredReports) return;
      final removable = all.where((report) => report.displayed).toList();
      var removed = 0;
      for (final report in removable) {
        if (all.length - removed <= maxStoredReports) break;
        try {
          final file = _fileFor(report);
          if (await file.exists()) {
            await file.delete();
            removed++;
          }
        } catch (_) {
          // 单条删不掉不影响其余；下次保存再试。
        }
      }
      if (removed > 0) {
        EchoLog.info('数据', '崩溃报告清理：删除 $removed 条旧的已展示报告（保留最新 $maxStoredReports 条）');
      }
    } catch (error) {
      EchoLog.warning('数据', '崩溃报告清理失败：$error');
    }
  }

  @override
  Future<List<CrashReport>> loadAll() async {
    if (!await _paths.crashes.exists()) {
      EchoLog.debug('数据', '崩溃报告目录不存在');
      return const [];
    }
    final reports = <CrashReport>[];
    var skipped = 0;
    await for (final entity in _paths.crashes.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      final report = await _read(entity);
      if (report != null) {
        reports.add(report);
      } else {
        skipped++;
      }
    }
    reports.sort((a, b) {
      final byTime = a.occurredAt.compareTo(b.occurredAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
    EchoLog.debug(
      '数据',
      '崩溃报告加载：${reports.length} 条'
          '${skipped > 0 ? '（跳过 $skipped 个无效文件）' : ''}',
    );
    return reports;
  }

  @override
  Future<CrashReport?> oldestPending() async {
    final all = await loadAll();
    for (final report in all) {
      if (!report.displayed) {
        EchoLog.debug('数据', '待展示崩溃报告：${report.id}');
        return report;
      }
    }
    return null;
  }

  @override
  Future<void> markDisplayed(String id) async {
    final all = await loadAll();
    for (final report in all) {
      if (report.id != id) continue;
      if (report.displayed) return;
      await save(report.copyWith(displayed: true));
      EchoLog.debug('数据', '崩溃报告已标记为已展示：$id');
      return;
    }
    EchoLog.warning('数据', '要标记的崩溃报告不存在：$id');
  }

  File _fileFor(CrashReport report) => File('${_paths.crashes.path}/${_safeStem(report.id)}.json');

  String _safeStem(String id) {
    final cleaned = id.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return cleaned.isEmpty ? CrashReport.formatTimestamp(DateTime.now()) : cleaned;
  }

  Future<CrashReport?> _read(File file) async {
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final report = CrashReport.fromJson(Map<String, Object?>.from(decoded));
      return report.id.isEmpty ? null : report;
    } catch (_) {
      return null;
    }
  }
}
