# PopupAnchor

从可按压目标打开锚定 popup，并将手指移动延续到菜单项目。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/popup.dart#L1393)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PopupAnchor`。

## 参数和约束

`targetBuilder(open)` 构建目标并接收打开回调，`popupBuilder` 构建弹层，`placement` 控制方位，`bare` 表示目标本身没有表面。目标子树需包含可识别的 [`PressRegion`](../foundation/press-region.md) 或 [`PressSurface`](../foundation/press-surface.md) 且处于启用状态，按下目标才会打开。放在滚动区时识别器等待按压时长，确保拖动仍可滚动。

```dart
prism.PopupAnchor(
  targetBuilder: (open) => prism.TextButton(onPressed: open, child: const Text('更多')),
  popupBuilder: (_) => prism.PopupMenu(items: menuItems),
)
```

## 行为

按下即呈现菜单，若手指移动超过 slop 会把按压带入菜单，释放在项目上则选择。原地松开保持打开。需要 `UiLocalizations.close` 作为遮罩语义标签。
