# SortHandle

提供指针、键盘和遥控器都可用的排序把手。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sortable.dart#L159)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SortHandle`。

## 交互

`index` 必传。指针可拖动行，焦点状态下按空格或远程选择键抬起行，再用上、下方向键调用列表的 `onReorderItem`。Escape 取消抬起状态，移动后组件会用 `Scrollable.ensureVisible` 保证新位置可见。把手有抓取光标、排序语义和焦点高亮。

```dart
prism.SortHandle(index: index)
```
