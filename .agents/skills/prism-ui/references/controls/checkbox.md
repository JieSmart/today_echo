# Checkbox

绘制支持选中、未选中和混合状态的复选框。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/checkbox.dart#L6)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`Checkbox`。

## 状态与交互
`value` 可为 `true`、`false` 或 `null`，其中 `null` 表示混合状态；`onChanged == null` 禁用点击。用户点击时回调 `value != true`，因此未选中或混合态转为选中，选中态转为未选中。`isCircle` 只改变绘制轮廓，默认方角圆润。值由父组件持有，组件通过动画表现变化并设置 checked/mixed/enabled 语义。

```dart
prism.Checkbox(value: agreed, onChanged: (value) => setState(() => agreed = value ?? false))
```

## 导入
与 Material `Checkbox` 同名；用 `prism.Checkbox` 或隐藏 Material 导入的同名标识符。
