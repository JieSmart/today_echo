/// 每日总结服务：组装当天文字稿 → 调用大模型 → 存 markdown → 推送飞书 → 系统通知。
///
/// - 输入行格式：`[HH:mm:ss] 说话人 N：文本`（N 从 1 开始；无说话人时省略「说话人 N：」），
///   时间为片段 startedAt + 句子 start；
/// - 当天没有任何文字稿时不调用模型，直接生成「今天没有录到对话」的总结；
/// - markdown 写入 `<dataDir>/summaries/YYYY-MM-DD.md`（通过 [TextFileWriter] 注入，便于测试）；
/// - 开启飞书且提供了 [SummaryPublisher] 时推送并回填链接；推送失败不影响本地保存，
///   仅在系统通知里说明；
/// - 最后通过 [Notifier] 发系统通知。
library;

import 'package:clock/clock.dart';
import 'package:echo_logging/echo_logging.dart';

import '../contracts/control.dart';
import '../contracts/platform.dart';
import '../contracts/storage.dart';
import '../contracts/summary.dart';
import '../models/app_settings.dart';
import '../models/daily_summary.dart';
import 'text_file_writer.dart';

/// 每日总结控制器实现。
final class DailySummaryService implements SummaryController {
  /// 创建每日总结服务。
  ///
  /// [loadSettings] 返回当前设置（术语表、飞书开关）；未提供时使用默认设置。
  /// [publisher] 在飞书未配置时为 null。 [onError] 用于观测推送等非致命异常。
  DailySummaryService({
    required this._recordings,
    required this._transcripts,
    required this._summaries,
    required this._generator,
    required this._dataDir,
    required this._files,
    required this._notifier,
    this._publisher,
    this._loadSettings,
    this._onError,
  });

  final RecordingRepository _recordings;
  final TranscriptRepository _transcripts;
  final SummaryRepository _summaries;
  final SummaryGenerator _generator;
  final String _dataDir;
  final TextFileWriter _files;
  final Notifier _notifier;
  final SummaryPublisher? _publisher;
  final Future<AppSettings> Function()? _loadSettings;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  /// 立即为 [day]（本地时区的某天）生成（或重新生成）总结并按设置推送。
  @override
  Future<DailySummary> generateNow(DateTime day) async {
    final watch = Stopwatch()..start();
    final date = DateTime(day.year, day.month, day.day);
    final dateLabel = formatDayLabel(date);
    EchoLog.verbose(EchoTag.summary, 'generateNow 调用（$dateLabel）');
    final settings = await _currentSettings();

    final buildWatch = Stopwatch()..start();
    final segments = await _buildSegments(date);
    EchoLog.debug(
      EchoTag.summary,
      '$dateLabel 输入组装完成（${segments.length} 段，耗时 ${buildWatch.elapsedMilliseconds}ms）',
    );
    final title = '今日回响 · $dateLabel';

    final String markdown;
    if (segments.isEmpty) {
      EchoLog.info(EchoTag.summary, '今天没有录到对话，直接生成占位总结');
      markdown = '# $title\n\n今天没有录到对话。\n';
    } else {
      final lineCount = segments.fold<int>(0, (sum, segment) => sum + segment.lines.length);
      EchoLog.info(EchoTag.summary, '开始生成 $dateLabel 总结（已确认 ${segments.length} 段、共 $lineCount 行）');
      final generateWatch = Stopwatch()..start();
      final body = await _generator.generate(
        day: date,
        segments: segments,
        glossary: settings.glossary,
      );
      EchoLog.debug(
        EchoTag.summary,
        '$dateLabel 大模型返回（${body.length} 字，耗时 '
        '${(generateWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
      );
      markdown = '# $title\n\n$body\n';
    }

    final filePath = '$_dataDir/summaries/$dateLabel.md';
    var fileError = '';
    String? localPath;
    try {
      final writeWatch = Stopwatch()..start();
      await _files.write(filePath, markdown);
      EchoLog.debug(
        EchoTag.summary,
        '$dateLabel 总结已写入本地（${markdown.length} 字，耗时 ${writeWatch.elapsedMilliseconds}ms）',
      );
      localPath = filePath;
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.summary, '$dateLabel 总结写入本地文件失败', error, stackTrace);
      _reportError(error, stackTrace);
      fileError = '（本地文件写入失败）';
    }

    var summary = DailySummary(
      day: date,
      markdown: markdown,
      createdAt: clock.now(),
      model: segments.isEmpty ? '' : settings.llmModel,
      localPath: localPath,
    );
    await _summaries.save(summary);
    EchoLog.verbose(
      EchoTag.summary,
      '$dateLabel 总结已落库（model=${summary.model.isEmpty ? '无' : summary.model}）',
    );

    var feishuNote = '';
    if (settings.feishuEnabled) {
      final publisher = _publisher;
      if (publisher == null) {
        EchoLog.warning(EchoTag.summary, '已开启飞书推送但未配置发布器，跳过推送');
        feishuNote = '，但未配置飞书推送';
      } else {
        try {
          final publishWatch = Stopwatch()..start();
          EchoLog.info(EchoTag.summary, '推送飞书开始（$dateLabel，${markdown.length} 字）');
          final url = await publisher.publish(title: title, markdown: markdown);
          EchoLog.info(
            EchoTag.summary,
            '飞书推送成功（$dateLabel，${echoLogOrigin(url)}，'
            '耗时 ${(publishWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
          );
          summary = summary.copyWith(feishuUrl: url);
          await _summaries.save(summary);
          feishuNote = '，已推送到飞书';
        } catch (error, stackTrace) {
          EchoLog.error(EchoTag.summary, '飞书推送失败（$dateLabel），本地已保存', error, stackTrace);
          _reportError(error, stackTrace);
          feishuNote = '，飞书推送失败（总结已保存在本地）';
        }
      }
    }

    final bodyText = segments.isEmpty
        ? '今天没有录到对话。$feishuNote$fileError'
        : '$dateLabel 的总结已生成$feishuNote$fileError';
    // 通知失败不能把「已生成、已落库」变成「生成失败」。
    try {
      await _notifier.show(title: title, body: bodyText, payload: filePath);
      EchoLog.verbose(EchoTag.summary, '$dateLabel 总结通知已发出');
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.summary, '$dateLabel 总结通知发送失败（不影响已生成结论）', error, stackTrace);
      _reportError(error, stackTrace);
    }
    EchoLog.info(
      EchoTag.summary,
      '总结完成（$dateLabel，总耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
    );
    EchoLog.verbose(EchoTag.summary, 'generateNow 返回（$dateLabel，${watch.elapsedMilliseconds}ms）');
    return summary;
  }

  /// 组装总结输入：把每个**已确认为正事**的片段（TriageStatus.confirmed）
  /// 的文字稿句子格式化为 `[HH:mm:ss] 说话人 N：文本`。
  /// 产品定稿：总结只收「肯定 + 已确认」，待确认/最近删除不参与。
  Future<List<SummaryInputSegment>> _buildSegments(DateTime date) async {
    final recordings = await _recordings.byDay(date);
    final segments = <SummaryInputSegment>[];
    var lineTotal = 0;
    for (final recording in recordings) {
      if (recording.triage != TriageStatus.confirmed) {
        continue;
      }
      final transcript = await _transcripts.byRecording(recording.id);
      if (transcript == null || transcript.utterances.isEmpty) {
        continue;
      }
      final lines = <String>[];
      for (final utterance in transcript.utterances) {
        final at = recording.startedAt.add(utterance.start);
        final speaker = utterance.speaker;
        final prefix = speaker == null ? '' : '说话人 $speaker：';
        lines.add('[${formatClockLabel(at)}] $prefix${utterance.text}');
      }
      if (lines.isNotEmpty) {
        segments.add(SummaryInputSegment(startedAt: recording.startedAt, lines: lines));
        lineTotal += lines.length;
      }
    }
    EchoLog.debug(
      EchoTag.summary,
      '输入组装：当日 ${recordings.length} 段中 ${segments.length} 段已确认可用，共 $lineTotal 行',
    );
    return segments;
  }

  Future<AppSettings> _currentSettings() async {
    final loader = _loadSettings;
    if (loader == null) {
      return const AppSettings();
    }
    try {
      return await loader();
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.summary, '读取总结设置失败，回退默认设置', error, stackTrace);
      _reportError(error, stackTrace);
      return const AppSettings();
    }
  }

  void _reportError(Object error, StackTrace stackTrace) {
    final handler = _onError;
    if (handler != null) {
      handler(error, stackTrace);
    }
  }
}

/// 日期标签：`YYYY-MM-DD`。
String formatDayLabel(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}'
    '-${date.month.toString().padLeft(2, '0')}'
    '-${date.day.toString().padLeft(2, '0')}';

/// 时间标签：`HH:mm:ss`。
String formatClockLabel(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}:'
    '${time.second.toString().padLeft(2, '0')}';
