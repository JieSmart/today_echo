/// go_router 路由：5 个 Tab（今天 / 归置 / 总结 / 搜索 / 设置）+ 片段详情与本机语音模型子页面。
/// 首次启动引导不走路由，由 TodayEchoApp 在 settings.onboardingDone=false 时整体切换。
library;

import 'package:go_router/go_router.dart';

import 'adaptive/adaptive_scaffold.dart';
import 'models/models_page.dart';
import 'pages/search/search_page.dart';
import 'pages/segment/segment_detail_page.dart';
import 'pages/settings/settings_page.dart';
import 'pages/sort/sort_page.dart';
import 'pages/summary/summary_page.dart';
import 'pages/today/today_page.dart';

/// 底部导航 / 侧边栏的分支 index。
abstract final class BranchIndex {
  static const today = 0;
  static const sort = 1;
  static const summary = 2;
  static const search = 3;
  static const settings = 4;
}

/// 创建 App 的 [GoRouter]。
GoRouter buildRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AdaptiveScaffold(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/', builder: (context, state) => const TodayPage())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/sort', builder: (context, state) => const SortPage())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/summary', builder: (context, state) => const SummaryPage())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/search', builder: (context, state) => const SearchPage())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/settings', builder: (context, state) => const SettingsPage())],
          ),
        ],
      ),
      GoRoute(path: '/models', builder: (context, state) => const ModelsPage()),
      GoRoute(
        path: '/segment/:id',
        builder: (context, state) => SegmentDetailPage(
          recordingId: state.pathParameters['id']!,
          initialSeek: Duration(
            milliseconds: int.tryParse(state.uri.queryParameters['t'] ?? '') ?? 0,
          ),
        ),
      ),
    ],
  );
}
