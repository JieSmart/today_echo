# TextFormField

将 Prism 文本输入集成到 Flutter FormField 校验与保存流程。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_field.dart#L1369)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TextFormField`。

## 表单状态
支持 `controller` 或 `initialValue` 初始化，不能同时把控制权误认为由两者同步。无控制器时内部管理文本控制器，有控制器时随其变化同步表单值。`onChanged` 更新 `FormFieldState` 后再触发调用方回调；`validator`、`onSaved`、`errorBuilder` 及 `autovalidateMode` 按表单机制运行。未指定自动校验时默认关闭。

## 字段能力
接收大部分 [`TextField`](text-field.md) 输入、装饰、键盘、焦点、长度、格式器和选择参数。`onFieldSubmitted` 对应底层提交回调。默认仅在同时启用 `obscureText` 与 `readOnly` 时关闭交互选择。智能破折号和引号在隐藏文本时默认关闭，其他情况默认启用。若同时传 `controller` 与 `initialValue`，初值取控制器当前文本。表单重置会把控制器恢复到初始文本并调用 `onChanged`。

```dart
prism.TextFormField(
  initialValue: '',
  decoration: const prism.InputDecoration(hintText: '必填'),
  validator: (value) => (value == null || value.isEmpty) ? '请填写内容' : null,
)
```

## 导入
与 Flutter Material `TextFormField` 同名。使用 Prism 前缀以确保表单字段使用本库的 [`InputDecoration`](input-decoration.md) 与主题。
