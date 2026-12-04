# AppBar

绘制无独立表面的页面或 sheet 顶部导航工具栏。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scaffold.dart#L567)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`AppBar`。

## 参数

`leading`、`title` 和 `actions` 放置前导控件、标题与尾部操作。`centerTitle` 控制标题对齐，`titleSpacing` 与 `toolbarHeight` 调整间距和工具栏高度，`titleTextStyle` 覆盖标题样式，`systemOverlayStyle` 覆盖状态栏图标明暗，`clipBehavior` 控制裁切。紧凑宽度由当前视图和 sheet 类型共同决定。标题最大文字缩放限制为 1.34 倍并单行省略。

```dart
prism.AppBar(
  leading: prism.IconButton(
    onPressed: () => Navigator.of(context).maybePop(),
    icon: const icons.GlyphIcon(icons.Glyphs.chevronBack),
  ),
  title: const Text('设置'),
  actions: [prism.AppBarActionButton(data: saveAction)],
)
```
