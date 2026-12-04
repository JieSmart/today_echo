# LinearProgressIndicator

绘制有确定进度或循环运行中的胶囊形进度条。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/linear_progress.dart#L7)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LinearProgressIndicator`。

## 确定与不确定状态

`value` 为 `0` 到 `1` 时显示确定进度，超出范围会被限制到该区间，并向语义树提供百分比。`value: null` 进入不确定状态，沿轨道运行两段动画。`backgroundColor` 默认取主题次级容器色，填充色取主题主色，`minHeight` 默认 `4`。

```dart
prism.LinearProgressIndicator(value: uploadProgress)
prism.LinearProgressIndicator(value: null, minHeight: 3)
```
