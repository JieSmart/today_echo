# SheetOverhangScope

发布 sheet 当前 detent 下方的遮挡量

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L174)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SheetOverhangScope`、`SheetOverhangScope.of`、`SheetOverhangScope.fillsDetentOf`。

## 参数与读取

`overhang` 是 `ValueListenable<double>`，`fitsContent` 默认 false。`of(context)` 返回监听对象，`fillsDetentOf(context)` 在存在 scope 且内容不按内容高度适配时为 true。
