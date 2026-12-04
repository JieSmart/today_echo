# PopupMenu

呈现支持分组、勾选、子菜单和滚动的 popup 菜单。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/popup.dart#L1861)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PopupMenu`。

## 参数与行为

`items` 定义菜单结构。`maxVisibleItems` 限定可见行数并启用按需构建，要求菜单行高度一致。按需列表默认最多显示七项。项目回调后关闭当前 popup，`keepsOpen` 项目仅在菜单内更新勾选状态。支持 Escape 和返回键逐级回退子菜单。

```dart
prism.PopupMenu(items: const [
  prism.PopupMenuItem(label: '编辑', onPressed: edit),
  prism.PopupMenuItem(label: '删除', danger: true, onPressed: remove),
])
```
