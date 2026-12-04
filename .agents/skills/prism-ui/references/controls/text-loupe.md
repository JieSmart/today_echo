# TextLoupe

绘制并跟随文本光标位置的 iOS 风格放大镜。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_loupe.dart#L31)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TextLoupe`。

## 参数和生命周期
必需传入 Flutter `MagnifierController` 与 `ValueListenable<MagnifierInfo>`。控件把自身放大动画控制器注册到 magnifier controller，在销毁时撤除注册并监听器。光标移动时使用弹簧跟随手势横坐标，并限制在屏幕边缘内；`MagnifierController.hide()` 会驱动放大镜缩回光标后移除覆盖层。

```dart
prism.TextLoupe(controller: magnifierController, magnifierInfo: magnifierInfo)
```

## 使用方式
一般将 [`textLoupeConfiguration`](text-loupe-configuration.md) 传给 Flutter 可编辑文本，而不是手动创建。需要自行 `MagnifierController.show` 时，应在覆盖层上下文有效期间提供实时更新的 `MagnifierInfo`。
