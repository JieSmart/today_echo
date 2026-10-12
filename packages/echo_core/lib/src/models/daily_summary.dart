/// 每日总结领域模型：某天的 markdown 总结、生成时间与飞书文档链接。
library;

final class DailySummary {
  const DailySummary({
    required this.day,
    required this.markdown,
    required this.createdAt,
    this.feishuUrl,
  });

  /// 总结对应的「天」（本地时区，时分秒为 0）。
  final DateTime day;

  /// markdown 正文。
  final String markdown;

  /// 生成时间。
  final DateTime createdAt;

  /// 推送到飞书后回填的云文档链接；未推送或推送失败时为 null。
  final String? feishuUrl;

  DailySummary copyWith({String? markdown, String? feishuUrl}) => DailySummary(
    day: day,
    markdown: markdown ?? this.markdown,
    createdAt: createdAt,
    feishuUrl: feishuUrl ?? this.feishuUrl,
  );

  @override
  bool operator ==(Object other) =>
      other is DailySummary &&
      other.day == day &&
      other.markdown == markdown &&
      other.createdAt == createdAt &&
      other.feishuUrl == feishuUrl;

  @override
  int get hashCode => Object.hash(day, markdown, createdAt, feishuUrl);

  @override
  String toString() => 'DailySummary($day, feishuUrl: $feishuUrl)';
}
