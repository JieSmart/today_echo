# InputDialog

显示有校验、重置和提交操作的输入对话框。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/input.dart#L90)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`InputDialog`。

## 返回值与参数
必需 `title`、初始 `value`，可选标签、后缀、提示、重置值、校验器、自动校验模式、密码模式、最大长度、格式器、键盘类型及 `selectAll`。提交时先校验，通过后以 `Navigator.pop<String>` 返回编辑文本；验证失败时保持对话框打开。取消返回空结果；重置值按钮返回 `resetValue`。`selectAll` 会选中初值并启用自动聚焦。

```dart
await prism.showFloatingDialog<String>(
  context: context,
  child: prism.InputDialog(title: '名称', value: currentName),
);
```

## 前置条件
使用 [`showFloatingDialog`](../navigation/show-floating-dialog.md) 展示时，返回值是路由结果。需要 [`UiLocalizations`](../foundation/ui-localizations.md)、Prism 主题和导航器。对话框拥有并释放自己的编辑控制器。
