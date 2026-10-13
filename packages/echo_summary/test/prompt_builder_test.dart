/// PromptBuilder 测试：术语表与日期、行顺序、无文件路径、分块边界。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_summary/src/prompt/prompt_builder.dart';
import 'package:test/test.dart';

SummaryInputSegment segment(int hour, List<String> lines) =>
    SummaryInputSegment(startedAt: DateTime(2026, 10, 12, hour), lines: lines);

void main() {
  const builder = PromptBuilder();
  final day = DateTime(2026, 10, 12);

  group('buildSystemPrompt', () {
    test('包含总结目标与输出结构', () {
      final system = builder.buildSystemPrompt();
      expect(system, contains('记录我今天干了什么'));
      expect(system, contains('说话人'));
      expect(system, contains('待办'));
    });

    test('待办事项要求三级判别，非任务直接丢弃', () {
      final system = builder.buildSystemPrompt();
      expect(system, contains('三级判别'));
      expect(system, contains('【肯定】'));
      expect(system, contains('【疑似】'));
      expect(system, contains('【非任务】'));
      expect(system, contains('丢弃'));
      expect(system, contains('拿不准时归入【疑似】'));
    });

    test('包含术语表', () {
      final system = builder.buildSystemPrompt(glossary: ['EchoCore', 'sherpa-onnx']);
      expect(system, contains('EchoCore'));
      expect(system, contains('sherpa-onnx'));
    });

    test('无术语表时不出现术语表段落', () {
      // 正文会提到「术语表」，但列表头「术语表（」只在有术语表时出现。
      expect(builder.buildSystemPrompt(), isNot(contains('术语表（')));
      expect(builder.buildSystemPrompt(glossary: ['EchoCore']), contains('术语表（'));
    });
  });

  group('plan（未分块）', () {
    test('user 消息包含日期与按顺序的文字稿行', () {
      final plan = builder.plan(
        day: day,
        segments: [
          segment(9, ['[09:30:15] 说话人 1：早上好']),
          segment(10, ['[10:00:00] 说话人 2：开会了', '[10:01:00] 说话人 1：好']),
        ],
      );
      expect(plan.needsMapReduce, isFalse);
      expect(plan.singleUser, contains('2026 年 10 月 12 日'));
      final index1 = plan.singleUser.indexOf('早上好');
      final index2 = plan.singleUser.indexOf('开会了');
      final index3 = plan.singleUser.indexOf('[10:01:00]');
      expect(index1, lessThan(index2));
      expect(index2, lessThan(index3));
    });

    test('不包含任何文件路径（只发文字）', () {
      final plan = builder.plan(
        day: day,
        segments: [
          segment(9, ['[09:30:15] 说话人 1：正常文字']),
        ],
      );
      final pathPattern = RegExp(r'(/[A-Za-z0-9._-]+){2,}|[A-Za-z]:\\');
      expect(pathPattern.hasMatch(plan.system), isFalse, reason: plan.system);
      expect(pathPattern.hasMatch(plan.singleUser), isFalse, reason: plan.singleUser);
    });

    test('空输入仍给出一次性 user 消息', () {
      final plan = builder.plan(day: day, segments: const []);
      expect(plan.needsMapReduce, isFalse);
      expect(plan.singleUser, contains('2026 年 10 月 12 日'));
      expect(plan.singleUser, contains('没有可总结'));
    });
  });

  group('chunkSegments 分块边界', () {
    test('恰好等于预算时不分块', () {
      final line = 'a' * 20;
      final chunks = builder.chunkSegments([
        segment(9, [line]),
      ]);
      expect(chunks, hasLength(1));
      expect(chunks.single, line);
    });

    test('两段合计超预算时按片段边界分成两块', () {
      final lineA = 'a' * 19;
      final lineB = 'b' * 19;
      // 两段各 19 字符，合计 39 > 预算 20：各自成块。
      final chunks = const PromptBuilder(chunkCharBudget: 20).chunkSegments([
        segment(9, [lineA]),
        segment(10, [lineB]),
      ]);
      expect(chunks, hasLength(2));
      expect(chunks[0], lineA);
      expect(chunks[1], lineB);
    });

    test('单片段超长时按行切分', () {
      // 每行 15 字符，预算 40：每块约 2 行。
      final lines = List.generate(6, (i) => 'line-$i xxxxxxxxx');
      final chunks = const PromptBuilder(chunkCharBudget: 40).chunkSegments([segment(9, lines)]);
      expect(chunks, hasLength(3));
      expect(chunks[0], contains('line-0'));
      expect(chunks[0], contains('line-1'));
      expect(chunks[2], contains('line-5'));
    });

    test('单行超过预算时该行独占一块', () {
      final longLine = 'z' * 50;
      final chunks = const PromptBuilder(chunkCharBudget: 10).chunkSegments([
        segment(9, [longLine, 'short line here']),
      ]);
      expect(chunks, hasLength(2));
      expect(chunks.first, longLine);
    });

    test('空输入返回空列表', () {
      expect(builder.chunkSegments(const []), isEmpty);
    });

    test('分块不丢行、保持顺序', () {
      final lines = List.generate(30, (i) => '第 $i 句话');
      final chunks = const PromptBuilder(chunkCharBudget: 30).chunkSegments([segment(9, lines)]);
      expect(chunks.join('\n'), lines.join('\n'));
    });
  });

  group('map-reduce 提示词', () {
    test('超长输入生成多块 map 消息', () {
      final plan = const PromptBuilder(chunkCharBudget: 20).plan(
        day: day,
        segments: [
          segment(9, ['a' * 15]),
          segment(10, ['b' * 15]),
        ],
      );
      expect(plan.needsMapReduce, isTrue);
      expect(plan.mapUsers, hasLength(2));
      expect(plan.mapUsers[0], contains('a' * 15));
      expect(plan.mapUsers[1], contains('b' * 15));
      expect(plan.mapUsers[0], contains('2026 年 10 月 12 日'));
      expect(plan.mapUsers[0], contains('局部总结'));
    });

    test('buildReduceUserPrompt 拼接全部局部摘要', () {
      final prompt = builder.buildReduceUserPrompt(day: day, partialSummaries: ['上午开了会', '下午写了代码']);
      expect(prompt, contains('2026 年 10 月 12 日'));
      expect(prompt, contains('上午开了会'));
      expect(prompt, contains('下午写了代码'));
      expect(prompt, contains('片段 1'));
      expect(prompt, contains('片段 2'));
    });
  });
}
