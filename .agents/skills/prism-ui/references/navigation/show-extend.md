# showExtend

按视图空间将扩展流程呈现为全屏页面或桌面侧边 sheet。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sheet.dart#L164)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`showExtend<T>`。

## 路由行为

移动视图或 `props.forceFull` 为真时 push 全屏页面，否则打开侧边 sheet。`builder` 构建扩展内容，返回 Future 传递 pop 结果，普通关闭为 null。
