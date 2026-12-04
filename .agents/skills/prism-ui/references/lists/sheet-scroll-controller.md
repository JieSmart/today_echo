# SheetScrollController

为底部面板滚动控制器暴露面板是否已完全打开的监听值。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll_behavior.dart#L223)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 接口

混入自定义 `ScrollController`，实现 `ValueListenable<bool> get sheetOpen`。[`Scrollbar`](scrollbar.md) 会识别该接口，在面板未打开时隐藏滚动条，拇指正在拖动时保留当前拖动。

```dart
class SheetController extends ScrollController with prism.SheetScrollController {
  @override
  final ValueNotifier<bool> sheetOpen = ValueNotifier(false);
}
```
