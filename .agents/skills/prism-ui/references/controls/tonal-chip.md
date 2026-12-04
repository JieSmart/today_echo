# TonalChip

使用调用方指定颜色呈现紧凑的色调标签。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/chip.dart#L73)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TonalChip`、`TonalChip.widthOf`。

## 参数
`label`、`color`、`foregroundColor` 必需，`onPressed` 可选。没有回调时仅绘制静态标签；有回调时通过 [`PressSurface`](../foundation/press-surface.md) 提供点击反馈。标签最多一行并截断，字体按首字母高度视觉居中。`widthOf(context, label)` 返回按同样字体测量的标签宽度及水平内边距。

```dart
prism.TonalChip(label: '已同步', color: const Color(0xFFD9E7FF), foregroundColor: const Color(0xFF163E73), onPressed: showStatus)
```
