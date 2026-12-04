# textSelectionControlsFor

按目标平台返回 Prism 文字选择手柄控制器。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_selection_controls.dart#L26)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`textSelectionControlsFor`。

## 行为
Android、iOS、Fuchsia 使用触控手柄；macOS、Linux、Windows 使用不绘制手柄的指针控制器，同时保留上下文菜单构建能力。作为 `EditableText.selectionControls` 或 `SelectableRegion.selectionControls` 使用。平台参数为 Flutter `TargetPlatform`。

```dart
SelectableRegion(
  selectionControls: prism.textSelectionControlsFor(defaultTargetPlatform),
  child: const Text('可选择内容'),
)
```
