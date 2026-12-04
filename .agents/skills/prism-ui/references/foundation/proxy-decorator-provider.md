# ProxyDecoratorProvider

标注当前子树是否为拖动代理及其抬升量

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L113)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ProxyDecoratorProvider`、`ProxyDecoratorProvider.of`。

## 参数与读取

传入 `isProxyDecorator` 与 `lift`。`of(context)` 返回最近 provider；值改变会通知依赖者。
