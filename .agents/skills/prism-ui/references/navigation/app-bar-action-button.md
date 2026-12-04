# AppBarActionButton

以应用栏图标按钮呈现 IconButtonData，并在异步动作期间显示活动指示器。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scaffold.dart#L404)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`AppBarActionButton`。

## 参数

`data` 提供 glyph、tooltip、选中态、加载态和回调。`icon` 可用自定义图标替代数据中的 glyph。加载时按钮禁用。

```dart
prism.AppBarActionButton(data: action, icon: const icons.GlyphIcon(icons.Glyphs.check))
```
