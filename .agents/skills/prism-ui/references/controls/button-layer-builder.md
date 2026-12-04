# ButtonLayerBuilder

为按钮内容构造按 WidgetState 变化的背景层。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/common_button.dart#L13)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 回调
回调参数依次为 `BuildContext`、当前状态集合、已填充内边距的子组件（可能为 `null`）。返回覆盖在按钮中的背景 Widget。可用于 `ButtonStyle.backgroundBuilder`，通常应保留并包裹传入的 `child`。

```dart
final style = prism.ButtonStyle(
  backgroundBuilder: (context, states, child) => DecoratedBox(
    decoration: BoxDecoration(color: states.contains(WidgetState.pressed) ? pressed : idle),
    child: child,
  ),
);
```
