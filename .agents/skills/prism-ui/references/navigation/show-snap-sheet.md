# showSnapSheet

打开可拖动的自适应 sheet，并在视图跨越移动断点时换形重开。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sheet.dart#L185)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`showSnapSheet<T>`。

## Builder 与路由

`builder(context, controller)` 在移动 snap sheet 中获得与 sheet 联动的 ScrollController，桌面侧边 sheet 中 controller 为 null。跨移动断点会先关闭旧形态再打开新形态，Future 最终返回用户关闭时的结果。应在 builder 中处理 controller 为空的独立滚动情形。

```dart
final value = await prism.showSnapSheet<String>(context, builder: (context, scroll) {
  return ListView(controller: scroll, children: const [Text('内容')]);
});
```
