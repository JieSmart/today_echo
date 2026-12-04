# SheetProps

配置 sheet 背景色和可拖动高度档位。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sheet.dart#L21)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SheetProps`。

## 参数

宽布局的侧边弹层或居中表单接收 `backgroundColor`，为空时由表面主题决定。窄布局的底部弹层接收 `detents`，默认取 [`snapSheetDetents`](snap-sheet-detents.md)，当前版本不会把 `backgroundColor` 传给该分支。

```dart
const prism.SheetProps(detents: [0.55, 0.92])
```
