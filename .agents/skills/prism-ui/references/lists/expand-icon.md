# ExpandIcon

随展开状态旋转实心向下箭头。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/effect.dart#L9)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ExpandIcon`。

## 状态驱动

`expand` 默认为 `false`。切换时在 200 毫秒内转动半圈，初始展开直接显示对应朝向。由外部按钮或标题维护布尔状态与激活行为。

```dart
prism.ExpandIcon(expand: detailsExpanded)
```
