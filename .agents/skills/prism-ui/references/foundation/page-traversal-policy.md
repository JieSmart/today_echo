# PageTraversalPolicy

让页面焦点在本页无目标时按屏幕位置跨 scope 移动

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/focus_traversal.dart#L7)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

声明位于 Dart `part` 文件 `focus_traversal.dart`。使用上面的导入路径，不要直接导入该文件。

## 用法

可作为 `FocusTraversalGroup` 的 policy。方向遍历优先在当前页面按阅读顺序查找，找不到时从当前焦点矩形向外层导航或侧栏寻找未遮挡的最近节点。作为 `focus.dart` 的 part 实现，名称通过 `package:prism_ui/focus.dart` 访问。

```dart
FocusTraversalGroup(
  policy: prism.PageTraversalPolicy(),
  child: const PageControls(),
)
```
