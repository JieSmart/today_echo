# DisabledMask

通过灰度滤镜表现子树的禁用外观。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/disabled_mask.dart#L3)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`DisabledMask`。

## 使用方式

必传 `child`，`status` 默认 `true`。开启时将颜色变成略提亮的灰度并保留透明度，切换时复用有稳定键的子树。指针与焦点依旧由子树和外层控制，可用 [`ActivateBox`](activate-box.md) 管理指针命中。

```dart
prism.DisabledMask(status: saving, child: preview)
```
