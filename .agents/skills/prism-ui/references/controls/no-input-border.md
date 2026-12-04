# NoInputBorder

表示不绘制描边且不保留边框尺寸的输入边框。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/input_border.dart#L13)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`NoInputBorder`。

## 用法
常量构造器无需参数。`copyWith` 和 `scale` 都返回无描边实例；内部与外部路径均为完整矩形，`paint` 不绘制线条。可用于填充输入框只显示底色的装饰。

```dart
const prism.InputDecoration(border: prism.NoInputBorder())
```
