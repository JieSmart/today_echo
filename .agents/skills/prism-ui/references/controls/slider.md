# Slider

在数值区间内通过拖动、点击或方向键调整数值。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/slider.dart#L31)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`Slider`。

## 值与回调
`value`、`onChanged` 必需；值由父级控制。`min`/`max` 默认为 0/1，`divisions` 非空时将结果吸附到等分位置。拖动开始时立即报告所到值，变化时调用 `onChanged`，结束或取消时若已有拖动值调用 `onChangeEnd`。左右方向键按阅读方向调整；默认键盘步距为范围的十分之一，分段模式步距为一格。组件为读屏器提供百分比语义和增减动作。

```dart
prism.Slider(
  value: volume,
  min: 0,
  max: 100,
  divisions: 20,
  label: '${volume.round()}%',
  onChanged: (value) => setState(() => volume = value),
)
```

## 标签限制
标签只在 `divisions` 非空时呈现，并在拇指激活期间显示。`min`、`max` 和 `divisions` 应构成有效范围；区间为零时归一化值取零。测试验证水平滑动由滑块处理，不会误触页面的返回拖动。

## 导入
与 Material `Slider` 同名，需用 `prism.Slider` 选择此实现。
