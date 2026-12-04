# KeyboardInsetHold

页面被覆盖或处于非活动标签时冻结键盘底部 inset

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/keyboard_inset_hold.dart#L11)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`KeyboardInsetHold`。

## 用法与边界

包裹需保持布局稳定的页面。页面不可见且焦点不在其内部时，它保持之前显示的 `viewInsets.bottom` 与底部 padding，直到键盘退回或焦点进入该页面。依赖 `ModalRoute` 和 [`PageActivityScope`](page-activity-scope.md) 判定可见状态。

```dart
prism.KeyboardInsetHold(child: const EditorPage())
```
