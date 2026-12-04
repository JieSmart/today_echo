# ButtonTheme

通过继承主题为后代 Prism 按钮提供样式。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/common_button.dart#L171)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ButtonTheme`、`ButtonTheme.of`、`ButtonTheme.merge`。

## 用法
必须提供 `data` 和 `child`。`of(context)` 取得最近数据，没有祖先时返回所有类别均未设置的空主题；`merge(data:, child:)` 将新数据叠加在周围主题上，已有外层设置由合并次序决定。

```dart
prism.ButtonTheme.merge(
  data: prism.ButtonThemeData(text: const prism.ButtonStyle(foregroundColor: WidgetStatePropertyAll(Color(0xFF00796B)))),
  child: const prism.TextButton(onPressed: null, child: Text('稍后')),
)
```
