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

    test('blockquote 展平：引用内的段落与列表直接提升为普通块', () {
      final blocks = converter.convert('> 引用第一段\n>\n> - 引用列表项');
      expect(blocks.map((b) => b['block_type']), [2, 12]);
      expect(runOf(blocks[0])['content'], '引用第一段');
      expect(runOf(blocks[1])['content'], '引用列表项');
    });

    test('三层嵌套列表拍平后顺序正确（先父项，再子项，再孙项）', () {
      final blocks = converter.convert('- 一级\n  - 二级\n    - 三级');
      expect(blocks.map((b) => b['block_type']), everyElement(12));
      expect(blocks.map((b) => runOf(b)['content']), ['一级', '二级', '三级']);
    });

    test('有序嵌无序：两层不同类型列表各自用对应的 block_type', () {
      final blocks = converter.convert('1. 第一步\n   - 细节 A\n   - 细节 B\n2. 第二步');
      expect(blocks.map((b) => b['block_type']), [13, 12, 12, 13]);
      expect(runOf(blocks[1])['content'], '细节 A');
    });

    test('GFM 表格：当前实现丢弃表格块（锁定现状，改实现时更新此断言）', () {
      final blocks = converter.convert('| 列A | 列B |\n| --- | --- |\n| 1 | 2 |');
      // GFM 扩展集能解析出 table，但转换器没有对应 case，走 default 被丢弃。
      // 若未来支持表格，此断言失败即提醒补块类型断言。
      expect(blocks, isEmpty);
    });

    test('无语言标注的代码块 language 为空字符串', () {
      final blocks = converter.convert('```\n裸代码\n```');
      expect(blocks.single['block_type'], 14);
      expect((blocks.single['style'] as Map)['language'], '');
    });

    test('段落内软换行（br）保留为换行 run', () {
      final blocks = converter.convert('第一行  \n第二行');
      final contents = [
        for (final element in elementsOf(blocks.single)) (element['text_run'] as Map)['content'],
      ];
      // markdown 包把行尾两空格解析为 <br>，转换为内容为 '\n' 的 run。
      expect(contents, contains('\n'));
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
