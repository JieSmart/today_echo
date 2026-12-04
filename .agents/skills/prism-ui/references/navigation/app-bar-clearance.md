# AppBarClearance

将正文内容向下放到应用栏之后并移除重复顶部安全区。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scaffold.dart#L274)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`AppBarClearance`。

## 用途

用于单独构建的正文需要避开页面应用栏时。组件从 `context.appBarInset` 读取栏高和顶部 inset，并将后代浮动栏 inset 设为零。

```dart
prism.AppBarClearance(child: const ArticleBody())
```
