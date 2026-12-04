# showModalSideSheet

推入一个可返回结果的模态侧边 sheet。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/side_sheet.dart#L416)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`showModalSideSheet<T>`。

## 用法

需要带 MediaQuery、Navigator 和 [`UiLocalizations`](../foundation/ui-localizations.md) 的 `context`。`builder` 构建侧栏内容，`backgroundColor` 和 `barrierColor` 自定义表面与遮罩。点遮罩或调用 pop 结束路由，Future 未附带值时得到 null。

```dart
final result = await prism.showModalSideSheet<String>(
  context: context,
  builder: (_) => const EditPanel(),
);
```

## 本地化

函数从 `UiLocalizations.close` 取得 `barrierLabel` 和点击提示。未配置委托会触发断言。
