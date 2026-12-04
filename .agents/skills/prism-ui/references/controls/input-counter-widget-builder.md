# InputCounterWidgetBuilder

为输入框长度计数位置构造自定义计数器。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_field.dart#L25)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 回调参数
接收上下文、`currentLength`、可空的 `maxLength` 和 `isFocused`，返回计数 Widget 或 `null`。将其传给 `TextField.buildCounter`。若装饰已显式提供 `counter` 或 `counterText`，它们优先，回调不会替换现有计数内容。

```dart
buildCounter: (context, {required currentLength, required maxLength, required isFocused}) => Text('$currentLength / ${maxLength ?? '不限'}')
```
