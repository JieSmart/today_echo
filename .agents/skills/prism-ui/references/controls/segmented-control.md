# SegmentedControl

以等宽分段方式在有限选项中选择一个值。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/segmented_control.dart#L9)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SegmentedControl`。

## 参数
`segments` 是 `(T, String)` 记录列表，`value` 是当前值，`onChanged` 必需。值匹配按 `==` 判断，当前值不存在于列表时不显示选中滑块。点击已选项不发送回调；点击其他项回传对应值。控件高度固定 44，段数过多或标签过长时文字单行省略。

```dart
prism.SegmentedControl<String>(
  segments: const [('day', '日'), ('week', '周')],
  value: range,
  onChanged: (next) => setState(() => range = next),
)
```
