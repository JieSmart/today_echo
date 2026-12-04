# ArrivalCacheExtentBuilder

在 route 稳定前将列表预缓存范围设为零

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/route_motion_hold.dart#L185)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ArrivalCacheExtentBuilder`。

## 参数与用法

`builder` 接收可空 `ScrollCacheExtent` 并返回 widget。转场及动画结束后传 null，表示恢复滚动组件默认缓存范围。
