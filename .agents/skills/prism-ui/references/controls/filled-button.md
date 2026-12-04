# FilledButton

提供主操作使用的实色填充按钮。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/common_button.dart#L487)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FilledButton`、`FilledButton.icon`。

## 用法
提供必需的 `onPressed` 与 `child`，也可用 `.icon` 指定前置图标和标签。默认背景使用主题主色，前景使用 `onPrimary`；禁用时降低对比度。可通过 `style` 或 `ButtonThemeData.filled` 修改。

```dart
prism.FilledButton(
  onPressed: submit,
  child: const Text('提交'),
)
```

## 导入
与 Material 的 `FilledButton` 同名，建议通过 `prism.FilledButton` 明确选择 Prism 实现。
