/// 把当天文字稿、日期与术语表组装成大模型消息；超长时按字符预算分块（map-reduce）。
///
/// 只处理文字：输入是 [SummaryInputSegment] 已格式化好的行，输出是纯文本提示词，
/// 不会读取或引用任何文件路径。
library;

import 'package:echo_core/echo_core.dart';

/// 一次总结的完整提示词计划。
///
/// - 未超长时只需一次调用：使用 [singleUser]。
/// - 超长时先按 [mapUsers] 逐块生成局部摘要（map），再用 [reduceUser] 合并（reduce）。
final class PromptPlan {
  const PromptPlan({
    required this.system,
    required this.singleUser,
    required this.mapUsers,
    required this.reduceUser,
  });

  /// 通用 system 消息（角色、输出要求、术语表）。
  final String system;

  /// 无需分块时的一次性 user 消息。
  final String singleUser;

  /// 分块 map 阶段每块对应的 user 消息；无需分块时为空。
  final List<String> mapUsers;

  /// 分块 reduce 阶段合并各局部摘要的 user 消息；无需分块时为空。
  final String reduceUser;

  /// 是否需要 map-reduce 两阶段调用。
  bool get needsMapReduce => mapUsers.isNotEmpty;
}

/// 提示词构建器。
class PromptBuilder {
  const PromptBuilder({this.chunkCharBudget = defaultChunkCharBudget});

  /// 单块文字稿的最大字符预算，超过即分块。
  final int chunkCharBudget;

  /// 默认字符预算：约 60k 字符，兼顾大模型上下文与成本。
  static const int defaultChunkCharBudget = 60000;

  /// 构建总结提示词计划。
  PromptPlan plan({
    required DateTime day,
    required List<SummaryInputSegment> segments,
    List<String> glossary = const [],
  }) {
    final system = buildSystemPrompt(glossary: glossary);
    final dateLine = _formatDate(day);
    final chunks = chunkSegments(segments);

    if (chunks.length <= 1) {
      final transcript = chunks.isEmpty ? _emptyTranscriptNote : chunks.single;
      return PromptPlan(
        system: system,
        singleUser: _finalUserPrompt(dateLine: dateLine, transcript: transcript),
        mapUsers: const [],
        reduceUser: '',
      );
    }

    final mapUsers = [
      for (final chunk in chunks) _mapUserPrompt(dateLine: dateLine, transcript: chunk),
    ];
    return PromptPlan(system: system, singleUser: '', mapUsers: mapUsers, reduceUser: '');
  }

  /// 构建 reduce 阶段的 user 消息：把各局部摘要合并为最终总结。
  String buildReduceUserPrompt({required DateTime day, required List<String> partialSummaries}) {
    final buffer = StringBuffer()
      ..writeln(
        '以下是 ${_formatDate(day)} 当天文字稿各片段的局部总结，请去重合并，'
        '输出一份完整的最终总结，结构与要求同 system 中说明：',
      );
    for (var i = 0; i < partialSummaries.length; i++) {
      buffer
        ..writeln()
        ..writeln('--- 片段 ${i + 1} 的局部总结 ---')
        ..writeln(partialSummaries[i]);
    }
    return buffer.toString().trimRight();
  }

  /// 构建 system 消息：角色、总结目标、输出结构与术语表。
  String buildSystemPrompt({List<String> glossary = const []}) {
    final buffer = StringBuffer()
      ..writeln('你是「今日回响」的每日总结助手，总结目标：记录我今天干了什么。')
      ..writeln(
        '请根据给出的当天文字稿（带时间戳与说话人），输出中文 Markdown 总结，'
        '不要编造文字稿中没有的内容；文字稿由语音转写而来，可能有错别字，'
        '专有名词请按下方的术语表纠正。',
      )
      ..writeln('输出结构：')
      ..writeln('1. 一句话概览；')
      ..writeln('2. 按时间段列出的事件与会议：参与者以「说话人 N」称呼，写清讨论要点与结论；')
      ..writeln('3. 待办事项：对候选任务做三级判别后输出——')
      ..writeln('   -【肯定】明确承诺或明确安排了要做的（如「我下午发给你」「记得三点开会」），')
      ..writeln('     每条以「【肯定】」开头，写清是谁、要做什么；')
      ..writeln('   -【疑似】像任务但不确定是否真的要做（如「这个可能得再看看」），')
      ..writeln('     每条以「【疑似】」开头，同样写清是谁、要做什么；')
      ..writeln('   -【非任务】闲聊、纯描述、提及但并无行动含义的内容，直接丢弃，不得出现在待办事项里；')
      ..writeln('   判别拿不准时归入【疑似】；何时做未明确提到就不要写。')
      ..writeln('4. 值得记住的信息。')
      ..writeln('只输出 Markdown 正文，不要输出额外解释。');
    if (glossary.isNotEmpty) {
      buffer
        ..writeln('术语表（转写中出现的同音或错别写法应纠正为以下写法）：')
        ..writeAll(glossary.map((term) => '- $term'), '\n')
        ..writeln();
    }
    return buffer.toString().trimRight();
  }

  /// 把片段列表按 [chunkCharBudget] 切成文字稿块。
  ///
  /// 优先在片段边界切分；单个片段超长时再按行切，单行超长时该行独占一块。
  List<String> chunkSegments(List<SummaryInputSegment> segments) {
    final chunks = <String>[];
    final current = StringBuffer();

    void flush() {
      if (current.isNotEmpty) {
        chunks.add(current.toString().trimRight());
        current.clear();
      }
    }

    for (final segment in segments) {
      final lines = segment.lines;
      final segmentLength =
          lines.fold<int>(0, (sum, line) => sum + line.length) +
          (lines.length <= 1 ? 0 : lines.length - 1); // 换行符
      if (segmentLength <= chunkCharBudget) {
        if (current.isNotEmpty && current.length + segmentLength + 1 > chunkCharBudget) {
          flush();
        }
        for (final line in lines) {
          if (current.isNotEmpty) current.writeln();
          current.write(line);
        }
        continue;
      }

      // 片段超长：先结算当前块，再按行切。
      flush();
      final lineBuffer = StringBuffer();
      for (final line in lines) {
        if (line.length > chunkCharBudget) {
          if (lineBuffer.isNotEmpty) {
            chunks.add(lineBuffer.toString().trimRight());
            lineBuffer.clear();
          }
          chunks.add(line);
          continue;
        }
        if (lineBuffer.isNotEmpty && lineBuffer.length + line.length + 1 > chunkCharBudget) {
          chunks.add(lineBuffer.toString().trimRight());
          lineBuffer.clear();
        }
        if (lineBuffer.isNotEmpty) lineBuffer.writeln();
        lineBuffer.write(line);
      }
      if (lineBuffer.isNotEmpty) {
        chunks.add(lineBuffer.toString().trimRight());
      }
    }
    flush();
    return chunks;
  }

  String _finalUserPrompt({required String dateLine, required String transcript}) =>
      '以下是 $dateLine 的当天文字稿，请输出最终总结：\n\n$transcript';

  String _mapUserPrompt({required String dateLine, required String transcript}) =>
      '以下是 $dateLine 的当天文字稿的一个片段。请输出该片段的局部总结，'
      '用与最终总结相同的 Markdown 结构，保留时间、说话人与具体结论：\n\n$transcript';

  String _formatDate(DateTime day) {
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    return '${day.year} 年 ${day.month} 月 ${day.day} 日（星期${weekdays[day.weekday - 1]}）';
  }

  static const String _emptyTranscriptNote = '（今天没有可总结的文字稿内容，请输出「今天没有记录到任何对话。」）';
}
