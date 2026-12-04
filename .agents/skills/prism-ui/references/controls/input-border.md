# InputBorder

为 Prism 输入装饰定义形状边框契约。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/input_border.dart#L3)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`InputBorder`。

## 实现契约
抽象类，继承 `ShapeBorder` 并提供 `borderSide`、`isOutline` 和 `copyWith`。自定义子类还须实现 ShapeBorder 的路径、尺寸、缩放和绘制接口。[`InputDecorator`](input-decorator.md) 借 `isOutline` 决定边框附近输入内容的间距。

## 导入
`prism_ui.dart` 通过 `text_field.dart` 转导此类型。需要直接使用时可导入 `package:prism_ui/input_border.dart`，也可通过 `package:prism_ui/text_field.dart` 获取。它与 `material.InputBorder` 同名，需避免未加前缀的冲突。
