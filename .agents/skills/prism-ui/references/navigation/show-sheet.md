# showSheet

按移动或桌面视图打开自适应内容 sheet。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sheet.dart#L93)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`showSheet<T>`。

## 路由行为

移动视图进入可按内容扩展的底部 snap sheet，宽屏进入侧边 sheet。必须使用带 [`ViewScope`](../foundation/view-scope.md)、主题和导航器的应用上下文。Future 返回关闭结果，点外部关闭或普通返回时结果为 null。

```dart
final result = await prism.showSheet<String>(
  context: context,
  builder: (_) => const EditPage(),
);
```
