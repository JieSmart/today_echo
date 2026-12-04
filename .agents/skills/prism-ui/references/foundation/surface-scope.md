# SurfaceScope

将当前 SurfaceLevel 发布给后代组件

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/surface.dart#L37)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SurfaceScope`、`SurfaceScope.of`。

## 参数与读取

用 `level` 与 `child` 包装区域。`of(context)` 返回最近层级，树中没有 scope 时默认为 `page`。
