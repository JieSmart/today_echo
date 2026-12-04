# CardRouteMixin

将 ModalRoute 转换为 Prism 卡片式推入和返回动效。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/page_transition.dart#L115)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用途

用于自定义路由时，可覆盖 `cardRadiusOf`、`settledFillOf`、开闭弹簧和速度、`recedesCovered` 等扩展点。`barItems` 提供栏项目状态。常见页面直接用 [`CardPageRoute`](card-page-route.md)，表单页面使用 [`PagedSheetRoute`](paged-sheet-route.md)。
