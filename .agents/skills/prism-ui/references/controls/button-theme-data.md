# ButtonThemeData

分别保存图标、文字、填充和描边按钮的默认样式。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/common_button.dart#L141)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ButtonThemeData`。

## 配置
四个可选字段为 `icon`、`text`、`filled`、`outlined`。`copyWith` 替换指定类别；`merge(other)` 保留本对象已有类别，并用 `other` 补足缺项。每类的 [`ButtonStyle`](button-style.md) 还按属性逐项合并。

```dart
prism.ButtonTheme(
  data: prism.ButtonThemeData(filled: const prism.ButtonStyle(padding: EdgeInsets.all(16))),
  child: actions,
)
```
