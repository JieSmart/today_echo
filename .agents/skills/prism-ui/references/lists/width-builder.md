# WidthBuilder

按最大可用宽度构建子树并复用高度变化前的构建结果。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/builder.dart#L9)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`WidthBuilder`。

## 复用条件

传入必选的 `builder`。最大宽度和回调身份都相同的情况下，复用缓存的构建组件，适合底部面板拖动时的高度更新。希望跨父组件重建复用时，保持回调身份稳定。回调自己的上下文依赖仍可以触发更新。

```dart
prism.WidthBuilder(
  builder: (_, width) => Text(width >= 480 ? '宽布局' : '窄布局'),
)
```
