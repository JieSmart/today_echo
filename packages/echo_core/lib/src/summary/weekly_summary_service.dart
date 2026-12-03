/// 每周总结服务：「本周回响」——把一周的每日总结汇成一份 Markdown。
///
/// 模式照抄 [DailySummaryService]：
/// - 输入是本周（周一到周日，[weekStart] 为周一）各天的**每日总结 markdown**
///   （不是片段行）；本周没有任何日总结时不调用模型，直接生成
///   「本周没有总结」的占位；
/// - 落盘 `<dataDir>/summaries/weekly-YYYY-MM-DD.md`（周一日期）；
/// - 开启飞书且提供了 [SummaryPublisher] 时推送并回填链接；推送失败不影响
///   本地保存，仅在系统通知里说明；
/// - 最后通过 [Notifier] 发系统通知；
/// - 周总结不参与每日总结的任何覆盖 / 重生成逻辑，独立存在（重生成只覆盖
///   同周的周总结）。
library;

import 'package:clock/clock.dart';
import 'package:echo_logging/echo_logging.dart';

import '../contracts/control.dart';
import '../contracts/platform.dart';
import '../contracts/storage.dart';
import '../contracts/summary.dart';
import '../models/app_settings.dart';
import '../models/daily_summary.dart';
import 'daily_summary_service.dart';
import 'text_file_writer.dart';

/// 每周总结服务：与 [DailySummaryService] 并列，不实现 [SummaryController]
/// 契约（该契约是 UI 日总结与托盘「总结今天」的入口，周总结单独走
/// weeklySummaryServiceProvider，避免把 UnsupportedError 塞进日总结服务）。
final class WeeklySummaryService {
  /// 创建每周总结服务。
  ///
  /// [dailySummaries] 提供本周各天的每日总结；[weeklySummaries] 存周总结。
  /// [loadSettings] 返回当前设置（术语表、飞书开关）；未提供时使用默认设置。
  /// [publisher] 在飞书未配置时为 null。 [onError] 用于观测推送等非致命异常。
  WeeklySummaryService({
    required this._dailySummaries,
    required this._weeklySummaries,
    required this._generator,
    required this._dataDir,
    required this._files,
    required this._notifier,
    this._publisher,
    this._loadSettings,
    this._onError,
  });

  final SummaryRepository _dailySummaries;
  final WeeklySummaryRepository _weeklySummaries;
  final SummaryGenerator _generator;
  final String _dataDir;
  final TextFileWriter _files;
  final Notifier _notifier;
  final SummaryPublisher? _publisher;
  final Future<AppSettings> Function()? _loadSettings;
  final void Function(Object error, StackTrace stackTrace)? _onError;

  /// 立即为 [weekStart] 所在周（[weekStart] 归一到周一）生成周总结。
  Future<WeeklySummary> generateWeek(DateTime weekStart) async {
    final watch = Stopwatch()..start();
    final week = weekStartOf(weekStart);
    final weekLabel = formatDayLabel(week);
    EchoLog.verbose(EchoTag.summary, 'generateWeek 调用（周一 $weekLabel）');
    final settings = await _currentSettings();

    final collectWatch = Stopwatch()..start();
    final dailyList = await _collectDailySummaries(week);
    EchoLog.debug(
      EchoTag.summary,
      '周总结输入收集完成（${dailyList.length}/7 天有日总结，'
      '耗时 ${collectWatch.elapsedMilliseconds}ms）',
    );
    final title = '本周回响 · ${formatWeekRange(week)}';

    final String markdown;
    if (dailyList.isEmpty) {
      EchoLog.info(EchoTag.summary, '本周没有任何日总结，直接生成占位周总结');
      markdown = '# $title\n\n本周没有总结。\n';
    } else {
      final weeklySegments = _weeklyInputSegments(dailyList);
      final inputLines = weeklySegments.fold<int>(0, (sum, segment) => sum + segment.lines.length);
      EchoLog.info(
        EchoTag.summary,
        '开始生成 $weekLabel 起一周的周总结（${dailyList.length} 天有日总结、共 $inputLines 行输入）',
      );
      final generateWatch = Stopwatch()..start();
      final body = await _generator.generate(
        day: week,
        segments: weeklySegments,
        glossary: settings.glossary,
      );
      EchoLog.debug(
        EchoTag.summary,
        '周总结大模型返回（${body.length} 字，耗时 '
        '${(generateWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
      );
      markdown = '# $title\n\n$body\n';
    }

    final filePath = '$_dataDir/summaries/weekly-$weekLabel.md';
    var fileError = '';
    String? localPath;
    try {
      final writeWatch = Stopwatch()..start();
      await _files.write(filePath, markdown);
      EchoLog.debug(
        EchoTag.summary,
        '周总结已写入本地（$weekLabel，${markdown.length} 字，'
        '耗时 ${writeWatch.elapsedMilliseconds}ms）',
      );
      localPath = filePath;
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.summary, '周总结写入本地文件失败（$weekLabel）', error, stackTrace);
      _reportError(error, stackTrace);
      fileError = '（本地文件写入失败）';
    }

    var summary = WeeklySummary(
      weekStart: week,
      markdown: markdown,
      createdAt: clock.now(),
      model: dailyList.isEmpty ? '' : settings.llmModel,
      localPath: localPath,
    );
    await _weeklySummaries.save(summary);
    EchoLog.verbose(
      EchoTag.summary,
      '周总结已落库（$weekLabel，model=${summary.model.isEmpty ? '无' : summary.model}）',
    );

    var feishuNote = '';
    if (settings.feishuEnabled) {
      final publisher = _publisher;
      if (publisher == null) {
        EchoLog.warning(EchoTag.summary, '已开启飞书推送但未配置发布器，跳过周总结推送');
        feishuNote = '，但未配置飞书推送';
      } else {
        try {
          final publishWatch = Stopwatch()..start();
          EchoLog.info(EchoTag.summary, '周总结推送飞书开始（$weekLabel，${markdown.length} 字）');
          final url = await publisher.publish(title: title, markdown: markdown);
          EchoLog.info(
            EchoTag.summary,
            '周总结飞书推送成功（$weekLabel，${echoLogOrigin(url)}，'
            '耗时 ${(publishWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
          );
          summary = summary.copyWith(feishuUrl: url);
          await _weeklySummaries.save(summary);
          feishuNote = '，已推送到飞书';
        } catch (error, stackTrace) {
          EchoLog.error(EchoTag.summary, '周总结飞书推送失败（$weekLabel），本地已保存', error, stackTrace);
          _reportError(error, stackTrace);
          feishuNote = '，飞书推送失败（周总结已保存在本地）';
        }
      }
    }

    final bodyText = dailyList.isEmpty
        ? '本周没有总结。$feishuNote$fileError'
        : '本周（${formatWeekRange(week)}）的回响已生成$feishuNote$fileError';
    // 通知失败不能把「已生成、已落库」变成「生成失败」。
    try {
      await _notifier.show(title: title, body: bodyText, payload: filePath);
      EchoLog.verbose(EchoTag.summary, '周总结通知已发出（$weekLabel）');
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.summary, '周总结通知发送失败（$weekLabel，不影响已生成结论）', error, stackTrace);
      _reportError(error, stackTrace);
    }
    EchoLog.info(
      EchoTag.summary,
      '周总结完成（$weekLabel，总耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
    );
    EchoLog.verbose(EchoTag.summary, 'generateWeek 返回（$weekLabel，${watch.elapsedMilliseconds}ms）');
    return summary;
  }

  /// 取本周（周一到周日）各天的每日总结，按日期升序。
  Future<List<DailySummary>> _collectDailySummaries(DateTime week) async {
    final result = <DailySummary>[];
    for (var i = 0; i < 7; i++) {
      final day = week.add(Duration(days: i));
      final daily = await _dailySummaries.byDay(day);
      if (daily != null && daily.markdown.isNotEmpty) {
        result.add(daily);
      }
    }
    return result;
  }

  /// 把各天日总结转成总结输入：一天一段，行 = 日期标题 + 日总结正文行。
  List<SummaryInputSegment> _weeklyInputSegments(List<DailySummary> dailyList) => [
    for (final daily in dailyList)
      SummaryInputSegment(
        startedAt: daily.day,
        lines: [
          '## ${formatDayLabel(daily.day)} 的每日总结',
          ...daily.markdown.split('\n').map((line) => line.trim()).where((line) => line.isNotEmpty),
        ],
      ),
  ];

  Future<AppSettings> _currentSettings() async {
    final loader = _loadSettings;
    if (loader == null) {
      return const AppSettings();
    }
    try {
      return await loader();
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.summary, '读取周总结设置失败，回退默认设置', error, stackTrace);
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

/// 把任意一天归一到所在周的周一（本地时区，时分秒为 0）。
DateTime weekStartOf(DateTime day) {
  final local = DateTime(day.year, day.month, day.day);
  // DateTime.weekday：周一 = 1 … 周日 = 7。
  return local.subtract(Duration(days: local.weekday - 1));
}

/// 周范围标签：`M月D日—M月D日`（周一到周日）。
String formatWeekRange(DateTime weekStart) {
  final end = weekStart.add(const Duration(days: 6));
  return '${weekStart.month}月${weekStart.day}日—${end.month}月${end.day}日';
}
