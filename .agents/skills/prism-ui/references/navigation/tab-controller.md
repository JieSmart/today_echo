# TabController

管理标签页数量、当前索引以及页面滑动动画。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/tab_view.dart#L8)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TabController`。

## 生命周期

构造时传入 `length` 和 `TickerProvider vsync`，可设置 `initialIndex` 与 `animationDuration`。使用结束必须由创建者调用 `dispose`。索引赋值立即切换，`animateTo` 以曲线动画切换。`offset` 表示相邻页面拖动进度且限于 -1 到 1。

```dart
late final tabs = prism.TabController(length: 3, vsync: this);
```

## 状态

`index`、`previousIndex`、`indexIsChanging` 和 `animation` 可供标签栏同步。[`TabBarView`](tab-bar-view.md) 必须使用相同长度的 children。
