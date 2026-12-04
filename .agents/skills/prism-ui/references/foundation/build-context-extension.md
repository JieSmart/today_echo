# BuildContextExtension

集中读取页面布局、主题和系统动画偏好

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/context.dart#L11)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 常用属性

`isMobileView` 使用 [`ViewScope`](view-scope.md) 的非监听查询。`isInCompactSheet`、`appBarInset`、`contentTopPadding`、`sectionsTopPadding` 与 `bottomInset` 根据嵌套 sheet 和 inset scope 计算页面留白。`colorScheme` 读取当前主题，`disableAnimations` 读取系统设置，`motionDuration(duration)` 在系统要求减少动态效果时返回零时长。

`listTitleStyle`、`listSubtitleStyle`、`listCaptionStyle` 与 `cardHeaderStyle` 按应用文字层级组合前景颜色。`safeNestedPop([result])` 优先弹出当前 sheet 内部 navigator，没有时弹出最近 navigator。

```dart
final duration = context.motionDuration(const Duration(milliseconds: 180));
context.safeNestedPop();
```
