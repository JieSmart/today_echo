# PrismScaffold

为页面或 sheet 将应用栏、正文、头部和底部栏按 Prism 布局组合。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scaffold.dart#L49)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PrismScaffold`。

## 用途

必须提供 `bar` 和 `body`。`headerBuilder` 可在应用栏下方返回响应式头部，并通过 `headerListenable` 触发重建。`foot` 固定于正文底部，`footInset` 增加正文滚动避让空间，`footHidden` 隐藏底栏而不从树中移除内容。`footActions` 是紧凑 sheet 下方独立的操作区。`backgroundColor` 指定页面表面，`resizeToAvoidBottomInset` 控制键盘避让。

```dart
const idle = AlwaysStoppedAnimation(false);
return prism.PrismScaffold(
  bar: prism.ScaffoldBar(
    isCompact: prism.ScaffoldSurface.of(context).isCompact,
    listenable: idle,
    loading: idle,
    builder: (_) => const prism.AppBar(title: Text('资料')),
  ),
  body: const ProfileBody(),
  foot: const SaveBar(),
)
```

## 布局语义

页面的应用栏浮在正文上方，正文通过顶部 inset 避让。紧凑 sheet 使用浮动头部和可选 footer，内容可按 sheet detent 或内容高度决定布局。
