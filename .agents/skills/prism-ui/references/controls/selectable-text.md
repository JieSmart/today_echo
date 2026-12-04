# SelectableText

提供只读、可复制选择的纯文本或富文本。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/selectable_text.dart#L38)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SelectableText`、`SelectableText.rich`。

## 构造方式
`SelectableText(data, ...)` 接受字符串；`.rich(TextSpan, ...)` 接受富文本。支持样式、对齐、最小/最大行数和编辑文本菜单构建器。内部只读 [`TextField`](text-field.md)，自行持有文本与焦点控制器，不能像编辑框一样输入。数据变化时更新选区文本。

```dart
const prism.SelectableText.rich(
  TextSpan(text: '总计 ', children: [TextSpan(text: '12 条', style: TextStyle(fontWeight: FontWeight.bold))]),
  maxLines: 2,
)
```

## 菜单
默认通过 Prism 的 `TextSelectionMenu.editableText` 构建操作菜单。自定义 `contextMenuBuilder` 可更换它。它与 Material 同名类型区分，建议明确写 `prism.SelectableText`。
