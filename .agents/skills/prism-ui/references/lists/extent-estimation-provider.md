# ExtentEstimationProvider

定义按条目索引和横向尺寸估算行高的回调类型。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sliver_list/super_sliver_list.dart#L72)

导入：`import 'package:prism_ui/sliver_list/super_sliver_list.dart' as sliver;`

## 回调契约

签名为 `double Function(int? index, double crossAxisExtent)`。`index` 为 `null` 时提供列表级默认估值，返回值应为正数。[`SuperSliverList`](super-sliver-list.md) 用它估算未布局行和远距离跳转，[`SliverPrismList`](sliver-prism-list.md) 会根据固定行高和间距生成实现。
