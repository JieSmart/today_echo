# OpenContainer

将列表或卡片入口与其详情页连接，并可在两种页面间执行共享容器动画。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/open_container.dart#L37)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`OpenContainer`。

## 参数与返回值

`closedBuilder(context, open)` 构建入口，`openBuilder(context, close)` 构建页面。打开页调用 `close(returnValue: value)` 返回结果。`transition` 可选 push 或 zoom，`closedShape` 设关闭态圆角形状，`clipBehavior` 控制裁切，`onClosed` 接收可空结果。Future 未附值关闭时 `onClosed` 收到 null。

```dart
prism.OpenContainer<String>(
  transition: prism.OpenContainerTransition.zoom,
  closedBuilder: (_, open) => prism.TextButton(onPressed: open, child: const Text('查看')),
  openBuilder: (_, close) => prism.TextButton(
    onPressed: () => close(returnValue: '完成'),
    child: const Text('返回'),
  ),
  onClosed: (value) => debugPrint('$value'),
)
```
