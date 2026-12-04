# SecretTextFormField

提供带显示/隐藏切换和表单验证的密码输入框。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/input.dart#L14)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SecretTextFormField`。

## 参数与状态
`controller` 必须由调用方传入且由调用方释放。可提供焦点、装饰、行数、最大长度、格式化器、输入动作、提交回调、校验器和自动聚焦设置。隐藏时强制单行；显示明文时使用指定 `maxLines`。最大长度作为 formatter 追加，不显示计数器。显隐布尔值由组件内部持有，眼睛图标含本地化提示。

```dart
final password = TextEditingController();
prism.SecretTextFormField(
  controller: password,
  validator: (value) => (value?.isEmpty ?? true) ? '请输入密码' : null,
)
```

## 前置条件
需要 [`UiLocalizations`](../foundation/ui-localizations.md) 本地化代理，且用于表单时放在 Flutter `Form` 下。`TextEditingController` 是 Flutter widgets 类型，需从 Flutter 导入。
