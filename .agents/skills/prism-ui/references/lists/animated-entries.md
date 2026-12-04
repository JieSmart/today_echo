# AnimatedEntries

对一组按键标识的子组件播放增删过渡。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/animated_entries.dart#L163)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`AnimatedEntries`。

## 条目标识

为每个 `children` 元素提供稳定且唯一的 `Key`，组件直接用 `child.key` 判断成员变化。初始条目完整显示，后来加入的条目展开，移除的条目等收拢后才离开组件树。它用 `Column` 构建整组，适合条目数量有限的区段。设 `grouped: true` 可让行读取首行、末行等分组位置。

```dart
prism.AnimatedEntries(
  grouped: true,
  children: [
    for (final name in names)
      prism.DecorationListItem(key: ValueKey(name), title: Text(name)),
  ],
)
```
