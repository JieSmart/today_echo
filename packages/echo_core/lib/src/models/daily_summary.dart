/// 每日总结的领域模型。
library;

final class DailySummary {
  const DailySummary({
    required this.day,
    required this.markdown,
    required this.generatedAt,
    this.feishuUrl,
  });

  /// 总结所属的那一天（本地时区的自然日，取当天 0 点）。
  final DateTime day;

  /// Markdown 格式的总结正文。
  final String markdown;

  /// 生成时间。
  final DateTime generatedAt;

  /// 飞书云文档链接，尚未推送时为 null。
  final String? feishuUrl;

  DailySummary copyWith({
    DateTime? day,
    String? markdown,
    DateTime? generatedAt,
    String? feishuUrl,
  }) => DailySummary(
    day: day ?? this.day,
    markdown: markdown ?? this.markdown,
    generatedAt: generatedAt ?? this.generatedAt,
    feishuUrl: feishuUrl ?? this.feishuUrl,
  );

  @override
  bool operator ==(Object other) =>
      other is DailySummary &&
      other.day == day &&
      other.markdown == markdown &&
      other.generatedAt == generatedAt &&
      other.feishuUrl == feishuUrl;

  @override
  int get hashCode => Object.hash(day, markdown, generatedAt, feishuUrl);

  @override
  String toString() => 'DailySummary($day)';
}
