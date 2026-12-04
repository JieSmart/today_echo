# Switch

提供可点击、可拖动且带动画反馈的双态开关。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/switch.dart#L15)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`Switch`。

## 状态与操作
`value` 和 `onChanged` 必需，值由父级控制。`onChanged == null` 时禁用；点击报告相反值，水平拖动依据拇指位置决定是否切换。方向适配 RTL。`semanticLabel` 可提供读屏标签。轨道为 52×32，触控目标依据主题 `tapTargetSize` 调整，焦点状态绘制焦点环。

```dart
prism.Switch(
  value: enabled,
  semanticLabel: '启用通知',
  onChanged: (value) => setState(() => enabled = value),
)
```

## 动画
内部管理切换和按压动画，监听外部 `value` 更新后向目标状态播放。液态玻璃作用域中，按压拇指显示镜片效果。

## 导入
与 Material `Switch` 同名，使用 `prism.Switch`。
