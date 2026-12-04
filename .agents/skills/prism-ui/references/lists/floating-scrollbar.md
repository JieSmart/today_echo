# FloatingScrollbar

在滚动条旁显示随拇指位置移动的内容提示胶囊。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll.dart#L429)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FloatingScrollbar`。

## 提示回调

必传 `controller`、`hintBuilder` 和 `child`。`hintBuilder` 接收当前滚动范围中的 `0` 到 `1` 分数并返回提示文字。组件内部组合 [`Scrollbar`](scrollbar.md)，触摸平台会给提示胶囊留出更大的指尖间距。拇指释放后提示延迟约 500 毫秒收起，避免再次抓取时闪烁。控制器必须与子滚动视图绑定。

```dart
prism.FloatingScrollbar(
  controller: controller,
  hintBuilder: (fraction) => '${(fraction * 100).round()}%',
  child: prism.PrismListView(
    controller: controller,
    itemCount: count,
    itemBuilder: buildRow,
  ),
)
```
