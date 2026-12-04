# RemoteFocusAdapter

为遥控器和方向键输入适配焦点遍历与键盘行为

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/focus.dart#L53)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`RemoteFocusAdapter`、`RemoteFocusAdapter.isEnabledOf`。

## 参数与用法

必填 `enabled` 和 `child`，可传 `floatingKeyboard` 表示覆盖屏幕但不改变 inset 的键盘。启用后安装方向键遍历、焦点落点与软键盘处理，禁用时原样返回子树。`isEnabledOf(context)` 查询最近适配状态，树中缺省 false。

```dart
prism.RemoteFocusAdapter(enabled: isTv, child: page)
```
