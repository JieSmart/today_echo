# systemFontOf

查询平台系统字体及可选拉丁回退列表

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/theme_data.dart#L94)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 参数与用法

接收 `TargetPlatform`，`display` 控制 Apple 平台选择 Display 或 Text 字体。返回记录包含 `family` 和可空 `fallback`。Linux 会附带通用字体回退。

```dart
final font = prism.systemFontOf(defaultTargetPlatform, display: true);
```
