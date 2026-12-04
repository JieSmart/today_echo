# ThemeData

汇总配色、平台字体、密度、触控尺寸与脚手架背景

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/theme_data.dart#L110)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ThemeData`、`ThemeData.estimateBrightnessForColor`。

## 创建

可传 `colorScheme` 或 `brightness`、`platform`、`fontFamily`、`fontFamilyFallback`、`visualDensity`、`tapTargetSize`、`scaffoldBackgroundColor` 与 `elevatedColorScheme`。未给方案时按亮度缓存种子 `soft` 配色。桌面默认 `compact` 与 `shrinkWrap`，其他平台默认 `standard` 与 `padded`。

## 使用

`copyWith` 返回新主题。`displayTextStyle` 和 `bodyTextStyle` 按目标平台字体组装，`iconTheme` 按亮度提供默认前景。`estimateBrightnessForColor` 根据相对亮度估计可读前景亮度。`elevatedColorScheme` 由 [`ElevatedSurfaceTheme`](elevated-surface-theme.md) 用于抬高深色表面层。

```dart
final data = prism.ThemeData(
  colorScheme: prism.ColorScheme.fromSeed(
    seedColor: const Color(0xff6750a4),
  ),
  fontFamily: 'App Sans',
);
```
