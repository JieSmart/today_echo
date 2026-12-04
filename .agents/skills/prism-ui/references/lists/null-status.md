# NullStatus

显示带插画、标题、说明和操作的空状态页面。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/null_status.dart#L165)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`NullStatus`。

## 内容

`illustration` 必传，`label`、`description` 和 `action` 可省略。内容置于可滚动且最大宽度 320 的列中，屏幕高度小于 560 时使用较小插画和较紧的间距。进入动画会按插画、标题、说明、操作逐步错开，路由到达或减少动态效果时直接落在最终状态。

```dart
prism.NullStatus(
  illustration: prism.Illustration.search,
  label: '没有搜索结果',
  description: '尝试换一个关键词',
  action: prism.TextButton(onPressed: clear, child: const Text('清除搜索')),
)
```
