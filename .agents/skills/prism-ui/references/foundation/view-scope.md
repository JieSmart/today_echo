# ViewScope

向子树发布窗口尺寸、移动端标志和标题栏控件占用

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/view_scope.dart#L5)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ViewScope`、`ViewScope.sizeOf`、`ViewScope.isMobileOf`、`ViewScope.windowControlsOf`。

## 参数与读取

必填 `size`、`isMobile` 和 `child`，`windowControls` 默认 `Size.zero`。`sizeOf(context)`、`isMobileOf(context, listen:)` 与 `windowControlsOf(context)` 按维度读取。`isMobileOf` 传 `listen: false` 时不建立依赖，缺少 scope 会在 debug 模式断言。

```dart
prism.ViewScope(
  size: const Size(1024, 768),
  isMobile: false,
  child: app,
)
```
