# NullStatusSwitcher

在首屏加载、空数据、无搜索结果和实际内容之间平滑切换。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/null_status.dart#L42)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`NullStatusSwitcher`。

## 首次加载

`child` 必传。`isLoading`、`isEmpty`、`isSearching` 描述状态，`isEmpty: true` 时必须传 `nullStatus`。`loadingStatus` 是首屏加载超过 400 毫秒后出现的替代内容。默认 `holdsArrival: true` 会让路由首个加载等待内容就绪，适合和 [`ArrivalHold`](../foundation/arrival-hold.md) 配合。设为 `false` 会立即显示加载内容，此时若首帧 `isLoading: true`，必须传非空的 `loadingStatus`。

组件只持有一次首屏加载标记，首次完成后再次加载会保留当前内容并进行普通切换。`isEmpty` 与 `isSearching` 同时为真时显示内置搜索无结果状态。

```dart
prism.NullStatusSwitcher(
  isLoading: loading,
  isEmpty: records.isEmpty,
  isSearching: query.isNotEmpty,
  loadingStatus: const prism.ActivityIndicator.page(),
  nullStatus: const prism.NullStatus(
    illustration: prism.Illustration.search,
    label: '没有记录',
  ),
  child: recordsView,
)
```
