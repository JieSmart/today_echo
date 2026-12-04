# FocusMovedByKey

追踪最近一次焦点移动是否来自键盘或遥控器

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/focus_moved_by_key.dart#L4)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

声明位于 Dart `part` 文件 `focus_moved_by_key.dart`。使用上面的导入路径，不要直接导入该文件。

## 用法

这是单例 `FocusMovedByKey.instance`，实现 `ValueListenable<bool>`。只有 [`RemoteFocusAdapter`](remote-focus-adapter.md) 存在时才挂接全局键盘和指针监听。Tab、确认键或非文本编辑中的方向键会标记为键盘移动，指针按下会清除。可用于决定是否显示键盘焦点环。

```dart
final movedByKey = prism.FocusMovedByKey.instance;
```
