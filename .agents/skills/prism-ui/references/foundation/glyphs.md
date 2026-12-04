# Glyphs

提供包内通用导航、编辑和工具图标集合

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/icons/glyphs.dart#L9)

导入：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`Glyphs.sidebar`、`Glyphs.backFor`。

## 图标目录

静态图标包括 `arrowBack`、`chevronBack`、`chevronForward`、`chevronDown`、`picker`、`caretDown`、`close`、`clearField`、`check`、`more`、`dragHandle`、`sort`、`search`、`pin`、`eye`、`eyeOff`、`copy`、`cut`、`paste` 与 `selectAll`。

`sidebar(progress)` 按进度生成侧栏动画图形，`backFor(platform)` 按平台挑选返回符号。

```dart
icons.GlyphIcon(icons.Glyphs.search)
```

图标 barrel 是 `icons/icons.dart`，由独立导入提供这些符号，主 `prism_ui.dart` barrel 不转出该图标 barrel。
