/// 导航状态（TECH §2.2.1）：URL 路由退役后的 Tab 语义。
///
/// `BranchIndex` 原在 router.dart，随路由文件删除移到这里；`currentTabIndexProvider`
/// 在 ui_prefs_provider.dart（环 3a 已建）。Tab 切换 = 写 provider 索引，
/// 不再有 URL；页面容器用 IndexedStack 保各 Tab 的 State（等价旧路由
/// indexedStack 语义）。
library;

/// 侧栏 / 底部导航的分支 index（语义对齐旧 `BranchIndex`：today/sort/summary/
/// search/settings）。
abstract final class BranchIndex {
  static const today = 0;
  static const sort = 1;
  static const summary = 2;
  static const search = 3;
  static const settings = 4;
}
