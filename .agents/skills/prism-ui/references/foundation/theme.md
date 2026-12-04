# Theme

将 ThemeData 与图标主题注入后代组件

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/theme_data.dart#L233)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`Theme`、`Theme.of`、`Theme.brightnessOf`。

## 参数与读取

必须提供 `data` 与 `child`。`prism.Theme.of(context)` 在树中无主题时返回按平台缓存的兜底主题，`brightnessOf` 读取其亮度。

```dart
prism.Theme(data: data, child: const HomePage())
```
