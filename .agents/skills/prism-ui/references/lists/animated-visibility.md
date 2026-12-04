# AnimatedVisibility

同步过渡导航区域的透明度、位置和布局占位。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/animated_visibility.dart#L32)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`AnimatedVisibility.sidebar`、`AnimatedVisibility.bottomNavigation`。

## 构造方式

`.sidebar` 改变横向占位并从左侧滑入，`.bottomNavigation` 改变纵向占位并从下方滑入。两种构造方式都必传 `visible` 和 `child`。初始值直接落在相应端点，随后变化用 300 毫秒进出。退出一开始就排除指针、焦点和语义访问，退出结束后移除子树。过渡时裁剪，静止可见时允许阴影等内容绘制到边界外。

```dart
prism.AnimatedVisibility.sidebar(visible: showsSidebar, child: sidebar)
```
