/// MarkdownToFeishuBlocks 测试：标题、段落、行内样式、列表、代码块、分割线。
library;

import 'package:echo_summary/src/markdown/markdown_to_feishu_blocks.dart';
import 'package:test/test.dart';

void main() {
  const converter = MarkdownToFeishuBlocks();

  /// 取块的 text 对象。
  Map<String, dynamic> textOf(Map<String, dynamic> block) => block['text'] as Map<String, dynamic>;

  /// 取块的行内元素列表。
  List<Map<String, dynamic>> elementsOf(Map<String, dynamic> block) =>
      (textOf(block)['elements'] as List).cast<Map<String, dynamic>>();

  /// 取块唯一的 text_run。
  Map<String, dynamic> runOf(Map<String, dynamic> block) =>
      elementsOf(block).single['text_run'] as Map<String, dynamic>;

  /// 取块中唯一带样式的 text_run（用于混排行测试）。
  Map<String, dynamic> styledRunOf(Map<String, dynamic> block) =>
      elementsOf(block)
              .where(
                (element) => ((element['text_run'] as Map)['text_element_style'] as Map).isNotEmpty,
              )
              .single['text_run']
          as Map<String, dynamic>;

  group('块级元素', () {
    test('一级到三级标题对应 block_type 3/4/5', () {
      final blocks = converter.convert('# 标题一\n## 标题二\n### 标题三');
      expect(blocks.map((b) => b['block_type']), [3, 4, 5]);
      expect(runOf(blocks[0])['content'], '标题一');
    });

    test('四级及以上标题归入三级', () {
      final blocks = converter.convert('#### 深层标题');
      expect(blocks.single['block_type'], 5);
    });

    test('普通段落 block_type 2', () {
      final blocks = converter.convert('这是段落。');
      expect(blocks.single['block_type'], 2);
      expect(textOf(blocks.single)['style'], isEmpty);
    });

    test('无序列表每项一个 bullet 块（12）', () {
      final blocks = converter.convert('- 第一项\n- 第二项');
      expect(blocks.map((b) => b['block_type']), everyElement(12));
      expect(blocks, hasLength(2));
    });

    test('有序列表每项一个 ordered 块（13）', () {
      final blocks = converter.convert('1. 甲\n2. 乙');
      expect(blocks.map((b) => b['block_type']), everyElement(13));
    });

    test('嵌套列表拍平为多个块', () {
      final blocks = converter.convert('- 上级\n  - 下级');
      expect(blocks, hasLength(2));
      expect(blocks.map((b) => b['block_type']), everyElement(12));
      expect(runOf(blocks[0])['content'], '上级');
      expect(runOf(blocks[1])['content'], '下级');
    });

    test('代码块 block_type 14，内容为纯文本', () {
      final blocks = converter.convert('```dart\nvoid main() {}\n```');
      expect(blocks.single['block_type'], 14);
      final code = blocks.single['code'] as Map<String, dynamic>;
      expect(code['language'], 1);
      final run =
          (code['elements'] as List).cast<Map<String, dynamic>>().single['text_run']
              as Map<String, dynamic>;
      expect(run['content'], contains('void main() {}'));
    });

    test('分割线 block_type 22', () {
      final blocks = converter.convert('---');
      expect(blocks.single, {'block_type': 22});
    });

    test('空输入返回空列表', () {
      expect(converter.convert(''), isEmpty);
      expect(converter.convert('\n\n'), isEmpty);
    });
  });

  group('行内元素', () {
    test('加粗 **bold**', () {
      final run = styledRunOf(converter.convert('前缀 **重点** 后缀').single);
      expect(run['content'], '重点');
      expect((run['text_element_style'] as Map)['bold'], isTrue);
    });

    test('加粗段落拆成三个 text_run 并保持顺序', () {
      final blocks = converter.convert('前缀 **重点** 后缀');
      final contents = [
        for (final element in elementsOf(blocks.single)) (element['text_run'] as Map)['content'],
      ];
      expect(contents, ['前缀 ', '重点', ' 后缀']);
      expect((elementsOf(blocks.single).first['text_run'] as Map)['text_element_style'], isEmpty);
    });

    test('行内代码 `code`', () {
      final run = styledRunOf(converter.convert('用 `dart run` 执行').single);
      expect(run['content'], 'dart run');
      expect((run['text_element_style'] as Map)['inline_code'], isTrue);
    });

    test('链接转成带 link 样式的 run', () {
      final run = runOf(converter.convert('[飞书](https://feishu.cn)').single);
      expect(run['content'], '飞书');
      expect(((run['text_element_style'] as Map)['link'] as Map)['url'], 'https://feishu.cn');
    });

    test('删除线 ~~内容~~', () {
      final run = styledRunOf(converter.convert('~~作废~~').single);
      expect((run['text_element_style'] as Map)['strikethrough'], isTrue);
    });

    test('斜体 *内容*', () {
      final run = styledRunOf(converter.convert('这个 *很* 重要').single);
      expect(run['content'], '很');
      expect((run['text_element_style'] as Map)['italic'], isTrue);
    });
  });

  group('完整文档', () {
    test('多种元素混合时的块顺序', () {
      final markdown = '''
# 今日总结

一句话概览。

## 上午

- 开了例会
- 写了代码

---

```text
配置片段
```
''';
      final blocks = converter.convert(markdown);
      expect(blocks.map((b) => b['block_type']), [3, 2, 4, 12, 12, 22, 14]);
    });
  });
}
