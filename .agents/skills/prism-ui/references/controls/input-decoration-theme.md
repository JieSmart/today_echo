# InputDecorationTheme

通过继承作用域向后代输入装饰提供默认值。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_field.dart#L308)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`InputDecorationTheme`、`InputDecorationTheme.of`。

## 用法
必需 `data` 与 `child`。`of(context)` 查找最近实例，无祖先时返回默认 [`InputDecorationThemeData`](input-decoration-theme-data.md)。用于局部字段组统一边框或填充。

```dart
prism.InputDecorationTheme(
  data: const prism.InputDecorationThemeData(filled: true),
  child: prism.TextField(decoration: const prism.InputDecoration(hintText: '标题')),
)
```
