# HoverTooltip

只对悬停指针呈现提示的包装控件。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text.dart#L92)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`HoverTooltip`。

## 行为
必需 `message` 与 `child`。初始阶段只监听鼠标进入并将提示文字加入语义；首次进入后改用 [`Tooltip`](tooltip.md)。该实现不为触摸长按主动打开提示，以免占用行项目的上下文菜单手势。

```dart
prism.HoverTooltip(message: '移至回收站', child: deleteButton)
```
