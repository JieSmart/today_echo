# ColorSchemeExtension

添加纯黑模式、系统遮罩和成功警告语义色

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/color.dart#L304)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用法

`toPureBlack(true)` 仅对深色方案生效，将基础表面压至黑色并按色调差调整更高层级。`modalScrim` 等于 `alertScrim`，遮罩 alpha 随明暗模式变化。`destructive`、`success`、`onSuccess`、`successContainer`、`onSuccessContainer`、`warning`、`onWarning`、`warningContainer`、`onWarningContainer` 提供状态色角色。

```dart
final oledScheme = scheme.toPureBlack(true);
final statusText = oledScheme.onSuccessContainer;
```
