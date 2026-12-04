# TooltipText

文本被最大行数截断时，长按显示其完整字符串。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text.dart#L7)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TooltipText`。

## 参数
接收一个 `Text` 而不是字符串，以保留其样式和截断配置。仅当渲染文本报告超出最大行数时才包装提示框；提示内容取 `Text.data`，富文本数据为空时提示为空字符串。

```dart
prism.TooltipText(text: const Text('可能被截断的较长标题', maxLines: 1, overflow: TextOverflow.ellipsis))
```

## 适用范围
适用于具有 `data` 的普通 `Text`。长度测量在绘制后报告，因此提示框可能在下一帧加入。
