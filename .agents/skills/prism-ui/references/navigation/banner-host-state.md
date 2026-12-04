# BannerHostState

提供显示 banner 的命令式接口。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/banner.dart#L113)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## show

`show(text, level:, onTap:)` 将非空文本加入队列。`level` 默认为 `BannerLevel.info`。点击时先关闭 banner 再执行 `onTap`，未提供回调时只自动消失。用 `BannerHost.maybeOf(context)` 获取该状态。

```dart
prism.BannerHost.maybeOf(context)?.show('已保存', level: prism.BannerLevel.success);
```
