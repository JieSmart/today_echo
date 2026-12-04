# ActivateBox

用布尔值控制子树是否接收指针事件。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/activate_box.dart#L3)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ActivateBox`。

## 用法

传入必选的 `child`，通过 `active` 开关控制命中测试，默认关闭。子树照常布局和绘制。此开关作用于指针，键盘焦点和快捷键需由外层分别管理。共享示例前缀 `prism` 指 `package:prism_ui/prism_ui.dart`，需要额外导入的类型在相应条目注明。

```dart
prism.ActivateBox(active: canInteract, child: controls)
```
