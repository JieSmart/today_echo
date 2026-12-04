# frameIntervalOf

根据当前显示器刷新率计算单帧时长

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/motion.dart#L25)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`frameIntervalOf`。

## 用法

接收 `BuildContext` 并读取 `View` 刷新率。没有可用刷新率时返回零时长。
