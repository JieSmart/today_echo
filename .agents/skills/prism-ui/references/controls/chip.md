# Chip

显示可选、可操作或可删除的胶囊标签。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/chip.dart#L13)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`Chip`。

## 行为
`label` 必需，长文本单行省略。`onPressed` 使标签可操作，`selected` 控制选中外观。提供 `onDeleted` 时显示关闭图标并将点击交给删除回调；删除操作优先于 `onPressed`。无操作回调时呈惰性外观。选中填色仅在不可删除时应用。

```dart
prism.Chip(label: '语音备忘', selected: active, onPressed: select)
```

## 导入
与 Material `Chip` 同名，请使用 `prism.Chip` 明确所需控件。
