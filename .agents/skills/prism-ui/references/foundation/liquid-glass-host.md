# LiquidGlassHost

捕获子树后方图层并向内部玻璃 pane 提供采样图

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/liquid_glass_capture.dart#L45)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

声明位于 Dart `part` 文件 `liquid_glass_capture.dart`。使用上面的导入路径，不要直接导入该文件。

公开入口：`LiquidGlassHost`、`LiquidGlassHost.debugHeldCaptures`。

## 参数与约束

必填 `enabled` 与 `child`，devicePixelRatio 和质量从环境读取。玻璃 pane 必须位于 Host 子树中才能采样后方内容，Host 关闭时不做捕获。一个 host 不应包住另一个已属于同一次捕获的 pane，测试也覆盖了嵌套 host 的归属边界。

捕获在合成层回放，超大区域会缩小采样尺度。捕获图层属于所在渲染树的合成过程，需在同一 UI isolate 的帧合成中使用。设备不支持 shader filter 时仍可显示 pane 的平面霜化回退。

```dart
prism.LiquidGlassHost(enabled: glassEnabled, child: page)
```
