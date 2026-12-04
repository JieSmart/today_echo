# CardPageRoute

创建 Prism 卡片推入路由，适合移动视图和默认应用页面导航。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigator.dart#L234)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`CardPageRoute`。

## 参数

`builder` 构建页面，`settings` 可传 RouteSettings。路由混合卡片动效和拖动返回能力。

```dart
Navigator.of(context).push(prism.CardPageRoute<void>(builder: (_) => const DetailsPage()));
```
