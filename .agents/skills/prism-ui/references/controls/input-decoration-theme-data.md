# InputDecorationThemeData

保存输入装饰在未显式指定时采用的默认布局和状态边框。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_field.dart#L248)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`InputDecorationThemeData`。

## 配置
包括内容 padding、密集/折叠布局、填充与颜色、通用边框及各状态边框。默认不密集、不折叠、不填充，通用边框为 Prism 输入形状。`copyWith` 替换非空参数，未传的值保留。

```dart
prism.InputDecorationTheme(data: const prism.InputDecorationThemeData(filled: true), child: field)
```
