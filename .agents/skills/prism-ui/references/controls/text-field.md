# TextField

提供 Prism 外观、平台选择菜单和放大镜的可编辑文本输入。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_field.dart#L832)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`TextField`。

## 控制器与焦点
`controller` 和 `focusNode` 可选。省略时组件创建并释放内部实例，传入时资源由调用方管理。`decoration` 默认启用装饰，也可设为 `null` 使用无装饰输入。`enabled` 覆盖装饰中的启用状态。`readOnly` 阻止编辑但仍允许选择；禁用时忽略指针并以只读方式呈现。

## 输入与布局
支持键盘类型与动作、大小写、样式、方向和对齐、自动聚焦与遮蔽、纠错建议、智能标点、单多行、`minLines`、`maxLines`、`expands`、最大长度和格式器。`expands` 应与无固定最大行数配置搭配。`onChanged` 在内容变化时回调；`onSubmitted` 在提交动作时回调文本；`onEditingComplete` 可替换默认提交后行为。`maxLength` 使用字符计数格式器，装饰未提供计数内容时自动显示长度。

## 选择与滚动
`enableInteractiveSelection` 控制选区和选择手柄，默认菜单由 `contextMenuBuilder` 指定，默认是 Prism `TextSelectionMenu.editableText`。平台决定手柄和放大镜配置。滚动内边距、控制器、物理效果及裁剪均可配置。鼠标文本选择拖动不与滚动容器抢占；滚动条默认只在多行字段启用。

```dart
final message = TextEditingController();
prism.TextField(
  controller: message,
  maxLines: 4,
  maxLength: 280,
  decoration: const prism.InputDecoration(hintText: '写下回响'),
  onChanged: saveDraft,
)
```

## 导入和语义
此类与 Material `TextField` 同名。推荐 `import 'package:prism_ui/prism_ui.dart' as prism` 并使用 `prism.TextField`。它采用 Prism 的 [`Theme`](../foundation/theme.md)、[`ColorScheme`](../foundation/color-scheme.md)、[`InputDecoration`](input-decoration.md)、选择控件及本地化菜单，不应与 Material 同名装饰混用。
