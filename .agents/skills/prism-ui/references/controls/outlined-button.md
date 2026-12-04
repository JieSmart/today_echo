# OutlinedButton

提供主题描边的次级操作按钮。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/common_button.dart#L525)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`OutlinedButton`、`OutlinedButton.icon`。

## 用法
提供必需的 `onPressed` 和 `child`，或使用 `.icon` 构造器。默认前景为主题主色，边框使用 outline 色，禁用时描边与文字淡化。样式可由实例或 `ButtonThemeData.outlined` 提供。

```dart
prism.OutlinedButton(
  onPressed: reset,
  child: const Text('重置'),
)
```

## 导入
与 Flutter Material 的 `OutlinedButton` 同名，使用 Prism 前缀区分。
