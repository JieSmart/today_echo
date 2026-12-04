# generateAnimatedSection

生成包含分组增删动画的列表区段。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/animated_entries.dart#L238)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`generateAnimatedSection`。

## 区段结构

必传 `List<Widget> items`，为其中的组件设置稳定且唯一的键。内部以 `AnimatedEntries(grouped: true)` 渲染条目。有项目时显示 `title` 对应的页眉或默认顶部间距，可再用 `footer` 加说明。移除最后一项时，页眉和页脚随传入数据立即隐藏，退出项继续播放自己的过渡。

```dart
prism.generateAnimatedSection(title: '最近查看', items: keyedRows)
```
