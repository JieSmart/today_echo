# BannerHost

包裹页面并承载应用内短暂通知横幅。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/banner.dart#L90)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`BannerHost`、`BannerHost.maybeOf`。

## 参数

`child` 是应用页面，`stacked` 控制单条轮播或最多三条堆叠，`topInset` 指定安全区下额外避让的顶部高度。`maybeOf(context)` 返回宿主 State，宿主不存在时为 null。

```dart
prism.BannerHost(stacked: false, topInset: 56, child: const HomePage())
```

## 通知队列

同一可见文案和级别会合并，队列最多缓冲八条且优先呈现错误。可点击通知至少显示六秒。
