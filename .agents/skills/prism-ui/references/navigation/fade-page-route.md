# FadePageRoute

创建带淡入淡出和拖动返回能力的页面路由。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigator.dart#L185)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FadePageRoute`。

## 参数

`builder` 接收该路由的 BuildContext 并返回页面。路由持续 200 毫秒，页面外层保留键盘 inset。

```dart
Navigator.of(context).push(prism.FadePageRoute<void>(builder: (_) => const SettingsPage()));
```
