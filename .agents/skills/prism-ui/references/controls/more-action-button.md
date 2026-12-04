# MoreActionButton

提供带前进提示的行式“更多”操作入口。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/button.dart#L21)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`MoreActionButton`。

## 用法
接收必需的 `label`、可空的 `onPressed` 和可选 `trailing`。操作未提供时仍显示为卡片行，但点击不执行回调。省略尾部控件时显示前进箭头。组件使用主题中的颜色与圆角，适合放在列表末尾作为导航入口。

```dart
prism.MoreActionButton(
  label: '查看全部记录',
  onPressed: () => openAll(),
)
```

## 注意
[`Card`](../lists/card.md) 和 `Text` 都来自 Prism 的导出入口时，若要显式构造其子级，建议对 Prism 使用别名以区分 Flutter/Material 同名类型。
