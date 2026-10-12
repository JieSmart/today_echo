/// 每日总结领域模型：某天的 markdown 总结、生成时间、所用模型、本地文件与飞书文档链接。
library;

final class DailySummary {
  const DailySummary({
    required this.day,
    required this.markdown,
    required this.createdAt,
    this.model = '',
    this.localPath,
    this.feishuUrl,
  });

  /// 总结对应的「天」（本地时区，时分秒为 0）。
  final DateTime day;

  /// markdown 正文。
  final String markdown;

  /// 生成时间。
  final DateTime createdAt;

  /// 生成所用的模型名，如 `glm-4.7`；未调用模型（当天无内容）时为空串。
  final String model;

  /// 本地 markdown 文件路径；未写盘时为 null。
  final String? localPath;

  /// 推送到飞书后回填的云文档链接；未推送或推送失败时为 null。
  final String? feishuUrl;

  DailySummary copyWith({String? markdown, String? model, String? localPath, String? feishuUrl}) =>
      DailySummary(
        day: day,
        markdown: markdown ?? this.markdown,
        createdAt: createdAt,
        model: model ?? this.model,
        localPath: localPath ?? this.localPath,
        feishuUrl: feishuUrl ?? this.feishuUrl,
      );

  @override
  bool operator ==(Object other) =>
      other is DailySummary &&
      other.day == day &&
      other.markdown == markdown &&
      other.createdAt == createdAt &&
      other.model == model &&
      other.localPath == localPath &&
      other.feishuUrl == feishuUrl;

  @override
  int get hashCode => Object.hash(day, markdown, createdAt, model, localPath, feishuUrl);

  @override
  String toString() => 'DailySummary($day, model: $model, feishuUrl: $feishuUrl)';
}
