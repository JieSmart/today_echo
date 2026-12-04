# CaretPopupLayout

根据插入点矩形和安全边距测量并定位编辑器弹出菜单。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/caret_popup.dart#L13)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`CaretPopupLayout`。

## 参数

`caretRect` 与布局 delegate 坐标系一致，`padding` 表示覆盖区域要避开的内边距。弹层优先放到插入点下方，放不下且上方空间更多时移至上方。宽高分别最多 400，边缘预留 8。

```dart
CustomSingleChildLayout(
  delegate: prism.CaretPopupLayout(caretRect: caretRect, padding: safeInsets),
  child: const SelectionActions(),
)
```
