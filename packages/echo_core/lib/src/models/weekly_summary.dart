/// 每周总结领域模型：某周（周一到周日）的 markdown 总结。
///
/// 输入是本周各天的每日总结（DailySummary.markdown），不是片段行；
/// [weekStart] 恒为该周周一（本地时区，时分秒为 0）。
library;

final class WeeklySummary {
  const WeeklySummary({
    required this.weekStart,
    required this.markdown,
    required this.createdAt,
    this.model = '',
    this.localPath,
    this.feishuUrl,
  });

  /// 该周周一（本地时区，时分秒为 0）。
  final DateTime weekStart;

  /// markdown 正文。
  final String markdown;

  /// 生成时间。
  final DateTime createdAt;

  /// 生成所用的模型名；未调用模型（本周无任何日总结）时为空串。
  final String model;

  /// 本地 markdown 文件路径（`summaries/weekly-YYYY-MM-DD.md`）；未写盘时为 null。
  final String? localPath;

  /// 推送到飞书后回填的云文档链接；未推送或推送失败时为 null。
  final String? feishuUrl;

  WeeklySummary copyWith({String? markdown, String? model, String? localPath, String? feishuUrl}) =>
      WeeklySummary(
        weekStart: weekStart,
        markdown: markdown ?? this.markdown,
        createdAt: createdAt,
        model: model ?? this.model,
        localPath: localPath ?? this.localPath,
        feishuUrl: feishuUrl ?? this.feishuUrl,
      );

  @override
  bool operator ==(Object other) =>
      other is WeeklySummary &&
      other.weekStart == weekStart &&
      other.markdown == markdown &&
      other.createdAt == createdAt &&
      other.model == model &&
      other.localPath == localPath &&
      other.feishuUrl == feishuUrl;

  @override
  int get hashCode => Object.hash(weekStart, markdown, createdAt, model, localPath, feishuUrl);

  @override
  String toString() => 'WeeklySummary($weekStart, model: $model, feishuUrl: $feishuUrl)';
}
