# GlyphPath

从 SVG path data 创建图标网格中的矢量路径

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/icons/glyph.dart#L129)

导入：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`GlyphPath`。

## 参数与约束

传入 path data 字符串，可指定 role 与 `solid`。数据表示描边中心路径而非填充轮廓，首次访问时解析并缓存。
