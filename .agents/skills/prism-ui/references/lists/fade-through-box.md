# FadeThroughBox

让旧内容先退场，再淡入并略微放大新内容。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/fade_box.dart#L39)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FadeThroughBox`。

## 触发方式

必传 `child`，`alignment` 默认 `Alignment.centerLeft`。用不同的键或组件类型表示替换，过渡遵循减少动态效果设置。需要自行控制方向或层叠布局时可组合 [`PageTransitionSwitcher`](page-transition-switcher.md) 与 [`FadeThroughTransition`](fade-through-transition.md)。

```dart
prism.FadeThroughBox(child: Text(viewTitle, key: ValueKey(viewId)))
```
