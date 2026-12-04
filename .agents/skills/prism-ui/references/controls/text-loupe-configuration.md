# textLoupeConfiguration

提供 Prism 触控平台的文字放大镜配置。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_loupe.dart#L23)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 平台行为
其 `magnifierBuilder` 在桌面平台返回空结果，在移动平台创建 [`TextLoupe`](text-loupe.md)。供需要自行配置 Flutter `TextMagnifierConfiguration` 的可编辑或可选择文本控件使用。Prism [`TextField`](text-field.md) 和 [`SelectionArea`](selection-area.md) 已默认应用它。

```dart
EditableText(
  controller: controller,
  focusNode: focusNode,
  magnifierConfiguration: prism.textLoupeConfiguration,
  // 其余必需参数依 Flutter EditableText API 提供
)
```
