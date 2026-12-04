# SearchField

提供带清除操作和搜索键盘动作的单行搜索框。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/search_field.dart#L26)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SearchField`。

## 参数与行为
`controller` 可省略，省略时内部创建并释放控制器；传入的控制器由调用方管理。`focusNode` 由调用方管理。可设自动聚焦、高度、填色、搜索图标、提示文本、提交回调和尾部控件。默认最大字符长度为 256，键盘动作为 search。`onSubmitted` 不携带文本，当前值通过控制器或 `onChanged` 读取。文本非空时出现本地化清除按钮，清除会清空控制器并调用 `onChanged('')`。

```dart
final query = TextEditingController();
prism.SearchField(
  controller: query,
  hintText: '搜索记录',
  onChanged: filter,
  onSubmitted: runSearch,
)
```

## 前置条件与导入
需要 [`UiLocalizations`](../foundation/ui-localizations.md) 和 Prism 主题。尾部自定义控件和清除按钮会共享尾部区域。`SearchField` 不与 Flutter 控件同名，内部使用 Prism [`TextField`](text-field.md)。
