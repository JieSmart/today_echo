# PagedSheetRoute

在 sheet 内创建可随当前页面内容调整尺寸的页面路由。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/paged_sheet.dart#L21)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PagedSheetRoute`。

## 参数

`builder` 构建子页。`onPopFirst` 可接管第一页的 pop 并获得结果，此时 route 保留打开。route 会用 sheet 的滚动控制器包装主滚动内容。

```dart
Navigator.of(context).push(prism.PagedSheetRoute<void>(builder: (_) => const DetailPage()));
```
