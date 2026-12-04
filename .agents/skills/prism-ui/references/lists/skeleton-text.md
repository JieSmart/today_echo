# SkeletonText

以真实文字高度为占位绘制一条脉冲骨架条。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/skeleton.dart#L8)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SkeletonText`。

## 尺寸

`width` 必传，`style` 可选并与当前 `DefaultTextStyle` 合并。内部先放置一个空格以取得文字行高，再覆盖同宽胶囊。组件排除语义，文本缩放会改变占位高度。常用于单行标题和列表预览。

```dart
prism.SkeletonText(width: 180, style: prism.AppTextStyle.body.of(context))
```
