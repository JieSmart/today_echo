# commonProxyDecorator

为拖出的排序项提供抬升进度和轻微放大效果。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/effect.dart#L71)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`commonProxyDecorator`。

## 接入排序

参数按顺序接收行组件、行索引和动画。动画经缓动后把比例从 `1` 调到 `1.02`，并通过 [`ProxyDecoratorProvider`](../foundation/proxy-decorator-provider.md) 让 [`DecorationListItem`](decoration-list-item.md) 识别代理、撤去分隔线和渐变圆角。透明表面为移入浮层后的子树提供样式环境。

```dart
proxyDecorator: prism.commonProxyDecorator,
```
