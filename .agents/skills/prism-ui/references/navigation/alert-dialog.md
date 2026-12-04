# AlertDialog

构建符合系统弹窗布局的标题、滚动内容和操作按钮。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/dialog.dart#L381)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`AlertDialog`。

## 参数

`title` 必填，`trailing` 可放标题尾部控件，`child` 是正文，`actions` 是操作按钮列表，`padding` 覆盖正文边距。`hasFields` 为真时使用表单文字层级和输入控件主题，`destructive` 将最后一个操作标记为危险动作。默认最后一个 action 是主操作，action 个数和文字宽度决定横排或纵排。

```dart
prism.AlertDialog(
  title: '确认删除',
  child: const Text('此操作不可撤销'),
  actions: [cancelButton, deleteButton],
  destructive: true,
)
```
