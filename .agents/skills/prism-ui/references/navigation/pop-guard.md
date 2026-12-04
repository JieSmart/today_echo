# PopGuard

在系统返回或路由 pop 前运行异步条件判断，并可执行成功回调。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/pop_scope.dart#L7)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PopGuard`。

## 参数和逻辑

`child` 是受保护内容。`onPop(context)` 返回 true 才继续 pop，返回 false 则拦截。`onPopSuccess` 在成功弹出后等待执行。内部路由处理 local history 时交由 Navigator 继续处理。提供 `onPop` 时拖动返回也会被暂时禁用。

```dart
prism.PopGuard(
  onPop: (_) async => await confirmDiscard(),
  child: const Editor(),
)
```
