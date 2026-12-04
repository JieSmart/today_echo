# Card

为卡片或分组行提供可按压表面、状态样式与子树主题。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/card.dart#L108)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`Card`、`Card.minimumOf`、`Card.paddingOf`。

## 状态与布局

必传 `child`，用 `onPressed` 配置激活。`inert: true` 保持启用配色并抑制卡片的按压响应，适合排序态。`isSelected` 默认为 `false`，开启 `fillsSelection` 后选中态使用主色填充。`isError` 使用错误容器色与错误边框。可将同一个 `statesController` 交给外围组件观察交互状态。

`shape` 优先于 `radius`，默认按 Prism 的中等圆角绘制，`padding` 默认为零。`minimumOf` 返回主题密度调整后的最小视觉约束，`paddingOf` 提供相同的内边距换算。`enterAnimated` 启用首次淡入缩放。`enterActionsOnRight` 允许右方向键进入卡片内可请求焦点的跳过遍历动作，见 [`SkipTraversalFocusNode`](skip-traversal-focus-node.md)。

```dart
prism.Card(
  onPressed: openRecord,
  padding: const EdgeInsets.all(12),
  child: const Text('打开记录'),
)
```
