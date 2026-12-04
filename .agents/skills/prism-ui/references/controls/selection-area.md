# SelectionArea

允许用户跨越子树中的多个文本组件选择文字。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/selectable_text.dart#L10)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SelectionArea`。

## 参数与平台行为
`child` 必需，可传入焦点节点、选择变化回调和 `SelectableRegionContextMenuBuilder`。默认菜单使用 `TextSelectionMenu.selectableRegion`。组件按当前平台选择 Prism 指针或触控手柄，并配置 Prism 放大镜。适用于普通 `Text` 子树；单独一段可选择文字可用 [`SelectableText`](selectable-text.md)。

```dart
prism.SelectionArea(
  onSelectionChanged: (content) => selectedText = content?.plainText,
  child: const Column(children: [Text('第一段'), Text('第二段')]),
)
```

## 前置条件
文字选区菜单通过最近导航器呈现。使用默认菜单时需要 Prism 本地化和导航器。
