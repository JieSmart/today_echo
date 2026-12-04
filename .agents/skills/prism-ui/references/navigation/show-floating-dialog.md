# showFloatingDialog

显示浮动 Prism 弹窗并返回其 pop 结果。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/dialog.dart#L44)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`showFloatingDialog<T>`。

## 用法

`context` 必须在目标 Navigator 内，`child` 是弹窗组件，`dismissible` 默认允许点遮罩关闭。遮罩标签在可关闭时取 `UiLocalizations.close`，故需要注册本地化委托。弹窗使用当前浮动表面主题。

```dart
final accepted = await prism.showFloatingDialog<bool>(
  context: context,
  child: prism.AlertDialog(title: '删除项目？', actions: [cancel, confirm]),
);
```

点遮罩或不带结果 pop 时 Future 返回 null。
