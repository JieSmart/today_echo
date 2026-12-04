# UiLocalizations

定义 Prism UI 自带操作标签的本地化接口

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/l10n.dart#L5)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`UiLocalizations.of`。

## 实现与读取

应用需实现抽象 getter 并将对应 delegate 注册到 `localizationsDelegates`。`of(context)` 读取实例；缺少 delegate 时 debug 模式会断言。接口含 back、cancel、clearSearch、close、copy、cut、dialog、hidePassword、more、noSearchResults、paste、reset、select、search、selectAll、showLess、showMore、showPassword、sort、submit。
