# FilledInputTheme

为独立输入框设置填充表面和聚焦边框。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/input.dart#L242)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FilledInputTheme`。

## 参数
必需 `child`，可设置边框圆角、内容内边距和填充色。未指定 `fillColor` 时取当前抬高表面色。内部合并而非覆盖周围 [`InputDecorationTheme`](input-decoration-theme.md)：禁用边框和普通边框无描边，聚焦时主色描边，聚焦错误时错误色描边。

```dart
prism.FilledInputTheme(
  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
  child: prism.TextField(decoration: const prism.InputDecoration(hintText: '搜索')),
)
```
