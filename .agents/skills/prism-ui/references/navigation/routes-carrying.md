# routesCarrying

遍历当前页面及承载它的 sheet 路由。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigator.dart#L76)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`routesCarrying`。

## 示例

```dart
for (final route in prism.routesCarrying(context)) {
  debugPrint(route.settings.name);
}
```
