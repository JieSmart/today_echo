# isDesktopPlatform

判断当前 Flutter 目标平台是否为桌面指针平台。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_selection_controls.dart#L17)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`isDesktopPlatform`。

## 判定
macOS、Linux、Windows 返回 `true`；Android、iOS、Fuchsia 返回 `false`。读取 Flutter `defaultTargetPlatform`，适合构建期的平台分支。

```dart
if (prism.isDesktopPlatform) showPointerHint();
```
