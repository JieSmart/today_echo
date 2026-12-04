# NestedPagedSheet

在当前 sheet 中嵌入拥有自己页面栈的分页流程。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/paged_sheet.dart#L162)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`NestedPagedSheet`。

## 参数和退出规则

`builder` 构建根页。返回键优先弹出嵌套页，根页时调用 `onExit` 或关闭外层 sheet。`onDismiss(hasPushedPages)` 可异步接管外部点击关闭，并获知是否有子页。应配合 [`nestedPagedSheetProps`](nested-paged-sheet-props.md) 开启，让外层表面透明。`safeNestedPop` 可从任意内层控件正确回传到该分页 Navigator。
