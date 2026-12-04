# InfoHeader

布置卡片标题、可选图标和末端操作区。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/card.dart#L28)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`InfoHeader`。

## 参数与上下文

`info` 必传，`actions` 省略时使用空列表，`padding` 覆盖默认内边距，`space` 定义操作之间的间隔。标题最多一行，溢出时省略。存在操作时，布局按测得的标题行高和图标尺寸安排操作区，请在 [`MeasureScope`](measure-scope.md) 下使用，[`PrismApp`](../navigation/prism-app.md) 已提供该作用域。

```dart
prism.InfoHeader(info: const prism.Info(label: '同步记录'))
```
