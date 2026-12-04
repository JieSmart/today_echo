# keepLeaving

将退出中的旧条目合并进新顺序供过渡渲染。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/animated_entries.dart#L109)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`keepLeaving<T>`。

## 合并顺序

将 `previous`、`next` 和稳定的 `keyOf` 传入。旧列表中相邻的删除项会移到它们后方第一个仍保留的键前，末尾的删除项附在结果末尾。结果中的保留项取自 `next`。退出完成后的移除由调用方负责，参见 `EntryTransitions.sync`。

```dart
final visible = prism.keepLeaving(['甲', '乙', '丙'], ['丙', '丁'], (s) => s);
```
