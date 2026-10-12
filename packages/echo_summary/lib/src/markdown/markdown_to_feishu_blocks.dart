/// 把总结 Markdown 解析并转换为飞书云文档 docx 的 block JSON 列表。
///
/// 支持标题（1~3 级，更高级别归为 3 级）、段落、无序/有序列表、加粗、
/// 斜体、行内代码、删除线、链接、代码块与分割线；块编号与字段名遵循
/// 飞书 docx「创建嵌套块」接口的约定。
library;

import 'package:markdown/markdown.dart' as md;

/// Markdown 到飞书 blocks 的转换器。
class MarkdownToFeishuBlocks {
  const MarkdownToFeishuBlocks({this.document});

  /// 可注入的 [md.Document]，默认使用 GitHub Flavored 语法集（测试可复用）。
  final md.Document? document;

  /// 飞书 block_type 编号。
  static const int blockText = 2;
  static const int blockHeading1 = 3;
  static const int blockHeading2 = 4;
  static const int blockHeading3 = 5;
  static const int blockBullet = 12;
  static const int blockOrdered = 13;
  static const int blockCode = 14;
  static const int blockDivider = 22;

  /// 转换 Markdown 文本为飞书 blocks（顶层块，不含 page 根块）。
  List<Map<String, dynamic>> convert(String markdown) {
    final doc =
        document ?? md.Document(extensionSet: md.ExtensionSet.gitHubFlavored, encodeHtml: false);
    final blocks = <Map<String, dynamic>>[];
    for (final node in doc.parse(markdown)) {
      blocks.addAll(_convertBlock(node));
    }
    return blocks;
  }

  List<Map<String, dynamic>> _convertBlock(md.Node node) {
    if (node is! md.Element) return const [];
    switch (node.tag) {
      case 'h1':
        return [_headingBlock(blockHeading1, node)];
      case 'h2':
        return [_headingBlock(blockHeading2, node)];
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        // 飞书只保留 1~3 级标题，更深的级别归入 3 级。
        return [_headingBlock(blockHeading3, node)];
      case 'p':
        return [_textBlock(blockText, _inlineRuns(node.children))];
      case 'ul' || 'ol':
        return _convertList(node);
      case 'blockquote':
        return [for (final child in node.children ?? const <md.Node>[]) ..._convertBlock(child)];
      case 'pre':
        return [_codeBlock(node)];
      case 'hr':
        return [
          const <String, dynamic>{'block_type': blockDivider},
        ];
      default:
        return [];
    }
  }

  /// 列表：每个列表项生成一个 bullet/ordered 块；嵌套列表拍平到父项之后。
  List<Map<String, dynamic>> _convertList(md.Element list) {
    final type = list.tag == 'ol' ? blockOrdered : blockBullet;
    final blocks = <Map<String, dynamic>>[];
    for (final item in list.children ?? const <md.Node>[]) {
      if (item is! md.Element || item.tag != 'li') continue;
      final runs = <Map<String, dynamic>>[];
      final nested = <Map<String, dynamic>>[];
      for (final child in item.children ?? const <md.Node>[]) {
        if (child is md.Element && (child.tag == 'ul' || child.tag == 'ol')) {
          nested.addAll(_convertList(child));
          continue;
        }
        runs.addAll(_inlineRuns([child]));
      }
      if (runs.isNotEmpty) {
        blocks.add(_textBlock(type, runs));
      }
      blocks.addAll(nested);
    }
    return blocks;
  }

  Map<String, dynamic> _headingBlock(int blockType, md.Element node) => <String, dynamic>{
    'block_type': blockType,
    'text': <String, dynamic>{
      'elements': _inlineRuns(node.children),
      'style': const <String, dynamic>{},
    },
  };

  Map<String, dynamic> _textBlock(int blockType, List<Map<String, dynamic>> elements) =>
      <String, dynamic>{
        'block_type': blockType,
        'text': <String, dynamic>{'elements': elements, 'style': const <String, dynamic>{}},
      };

  Map<String, dynamic> _codeBlock(md.Element pre) {
    final code = pre.children?.firstOrNull;
    var language = '';
    if (code is md.Element && code.tag == 'code') {
      final info = code.attributes['class'] ?? '';
      // markdown 包把语言放在 class="language-dart" 里。
      final match = RegExp(r'language-([\w-]+)').firstMatch(info);
      language = match?.group(1) ?? '';
    }
    return <String, dynamic>{
      'block_type': blockCode,
      'code': <String, dynamic>{
        // 飞书代码块 language 为数字枚举，未知语言统一 1（纯文本）。
        'language': 1,
        'elements': [
          <String, dynamic>{
            'text_run': <String, dynamic>{
              'content': _plainText(pre.children),
              'text_element_style': const <String, dynamic>{},
            },
          },
        ],
      },
      'style': <String, dynamic>{'language': language},
    };
  }

  /// 把行内节点递归转换为 text_run 元素，合并样式（加粗/行内代码等）。
  List<Map<String, dynamic>> _inlineRuns(
    List<md.Node>? nodes, {
    _InlineStyle style = const _InlineStyle(),
  }) {
    if (nodes == null || nodes.isEmpty) return const [];
    final runs = <Map<String, dynamic>>[];
    for (final node in nodes) {
      if (node is md.Text) {
        if (node.text.isEmpty) continue;
        runs.add(_textRun(node.text, style));
      } else if (node is md.Element) {
        switch (node.tag) {
          case 'strong':
            runs.addAll(_inlineRuns(node.children, style: style.withBold()));
          case 'em':
            runs.addAll(_inlineRuns(node.children, style: style.withItalic()));
          case 'del':
            runs.addAll(_inlineRuns(node.children, style: style.withStrikethrough()));
          case 'code':
            final text = _plainText(node.children);
            if (text.isNotEmpty) runs.add(_textRun(text, style.withInlineCode()));
          case 'a':
            final url = node.attributes['href'] ?? '';
            runs.addAll(_inlineRuns(node.children, style: style.withLink(url)));
          case 'br':
            runs.add(_textRun('\n', style));
          default:
            runs.addAll(_inlineRuns(node.children, style: style));
        }
      }
    }
    return runs;
  }

  Map<String, dynamic> _textRun(String content, _InlineStyle style) => <String, dynamic>{
    'text_run': <String, dynamic>{'content': content, 'text_element_style': style.toMap()},
  };

  String _plainText(List<md.Node>? nodes) {
    if (nodes == null) return '';
    return nodes
        .map(
          (node) => switch (node) {
            md.Text() => node.text,
            md.Element() => _plainText(node.children),
            _ => '',
          },
        )
        .join();
  }
}

/// 行内样式累加器。
class _InlineStyle {
  const _InlineStyle({
    this.bold = false,
    this.italic = false,
    this.inlineCode = false,
    this.strikethrough = false,
    this.link,
  });

  final bool bold;
  final bool italic;
  final bool inlineCode;
  final bool strikethrough;
  final String? link;

  _InlineStyle withBold() => _copy(bold: true);
  _InlineStyle withItalic() => _copy(italic: true);
  _InlineStyle withInlineCode() => _copy(inlineCode: true);
  _InlineStyle withStrikethrough() => _copy(strikethrough: true);
  _InlineStyle withLink(String url) => _copy(link: url);

  _InlineStyle _copy({
    bool? bold,
    bool? italic,
    bool? inlineCode,
    bool? strikethrough,
    String? link,
  }) => _InlineStyle(
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    inlineCode: inlineCode ?? this.inlineCode,
    strikethrough: strikethrough ?? this.strikethrough,
    link: link ?? this.link,
  );

  Map<String, dynamic> toMap() => <String, dynamic>{
    if (bold) 'bold': true,
    if (italic) 'italic': true,
    if (inlineCode) 'inline_code': true,
    if (strikethrough) 'strikethrough': true,
    if (link != null && link!.isNotEmpty) 'link': <String, String>{'url': link!},
  };
}
