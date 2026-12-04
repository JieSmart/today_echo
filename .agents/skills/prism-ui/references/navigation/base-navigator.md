# BaseNavigator

根据移动或桌面视图选择页面路由并推入新页面。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigator.dart#L14)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`BaseNavigator.push<T>`。

## 用途

`BaseNavigator.push<T>(context, child)` 在移动视图采用卡片路由，在桌面视图采用淡入路由。桌面页在窗口切换到移动布局时会重新打开移动形式，原始 opener 仍在。

```dart
final result = await prism.BaseNavigator.push<bool>(context, const DetailsPage());
```

关闭页面通过 Navigator.pop(result) 传回结果，普通关闭结果为 null。
