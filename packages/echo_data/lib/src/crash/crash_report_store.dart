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

  @override
  Future<void> save(CrashReport report) async {
    final safe = report.sanitized();
    final id = safe.id.isEmpty ? CrashReport.newId(safe.occurredAt) : safe.id;
    final normalized = safe.id.isEmpty ? safe.copyWith(id: id) : safe;
    final file = _fileFor(normalized);
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(normalized.toJson()), flush: true);
    await tmp.rename(file.path);
  }

  @override
  Future<List<CrashReport>> loadAll() async {
    if (!await _paths.crashes.exists()) return const [];
    final reports = <CrashReport>[];
    await for (final entity in _paths.crashes.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      final report = await _read(entity);
      if (report != null) reports.add(report);
    }
    reports.sort((a, b) {
      final byTime = a.occurredAt.compareTo(b.occurredAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
    return reports;
  }

  @override
  Future<CrashReport?> oldestPending() async {
    final all = await loadAll();
    for (final report in all) {
      if (!report.displayed) return report;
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
      return;
    }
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
