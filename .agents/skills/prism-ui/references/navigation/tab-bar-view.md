# TabBarView

用可滑动分页视图呈现受 TabController 控制的标签页面。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/tab_view.dart#L99)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TabBarView`。

## 参数

`children` 数量必须等于 `controller.length`。可选 `physics`、`dragStartBehavior`、`viewportFraction` 与 `clipBehavior` 沿用分页滚动配置。手势滑动会同步更新 controller 的索引和偏移。

```dart
prism.TabBarView(controller: tabs, children: const [Overview(), Activity(), Account()])
```
