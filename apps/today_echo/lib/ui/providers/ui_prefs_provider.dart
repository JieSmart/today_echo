/// 外观偏好与导航状态的 provider（TECH §2.6 / §2.2.1）。
///
/// 语义新增，不触碰既有 provider 契约。链路：设置行写入 → provider set →
/// `config/ui_prefs.json` 落盘 → `PrismApp(liquidGlass / textScale)` watch
/// 重建即时生效；启动时 provider 首次 build 同步读文件（零配置默认
/// standard / null）。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart' hide Notifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../services/ui_prefs.dart';

/// 外观偏好持久化服务：装配层 override（AppBootstrap 注入 dataRoot）。
final uiPrefsServiceProvider = Provider<UiPrefsService>(
  (ref) => throw UnimplementedError('装配层须 override uiPrefsServiceProvider'),
);

/// 玻璃档位控制器（默认 [GlassMode.standard]，拍板 2 双端默认）。
final class GlassModeController extends Notifier<GlassMode> {
  @override
  GlassMode build() => ref.watch(uiPrefsServiceProvider).loadSync().glassMode;

  /// 设置玻璃档位并落盘（textScale 从另一 notifier 现读，落盘为全量）。
  void set(GlassMode mode) {
    if (state == mode) return;
    EchoLog.info('配置', '外观玻璃档位切换为 ${mode.name}');
    state = mode;
    unawaited(_persist());
  }

  Future<void> _persist() async {
    try {
      final service = ref.read(uiPrefsServiceProvider);
      await service.save(UiPrefs(glassMode: state, textScale: ref.read(uiTextScaleProvider)));
    } on Exception catch (e, stackTrace) {
      // 落盘失败不打断界面：偏好可丢，下次启动回默认。
      EchoLog.error('配置', '外观偏好落盘失败（偏好保持内存值）', e, stackTrace);
    }
  }
}

final glassModeProvider = NotifierProvider<GlassModeController, GlassMode>(GlassModeController.new);

/// 应用级文字大小档位控制器（null = 跟随系统，拍板 4 默认）。
final class UiTextScaleController extends Notifier<double?> {
  @override
  double? build() => ref.watch(uiPrefsServiceProvider).loadSync().textScale;

  /// 设置文字大小档位并落盘（glassMode 从另一 notifier 现读）。
  void set(double? scale) {
    if (state == scale) return;
    EchoLog.info('配置', '文字大小档位切换为 ${scale == null ? '跟随系统' : '${scale}x'}');
    state = scale;
    unawaited(_persist());
  }

  Future<void> _persist() async {
    try {
      final service = ref.read(uiPrefsServiceProvider);
      await service.save(UiPrefs(glassMode: ref.read(glassModeProvider), textScale: state));
    } on Exception catch (e, stackTrace) {
      // 落盘失败不打断界面：偏好可丢，下次启动回默认。
      EchoLog.error('配置', '外观偏好落盘失败（偏好保持内存值）', e, stackTrace);
    }
  }
}

final uiTextScaleProvider = NotifierProvider<UiTextScaleController, double?>(
  UiTextScaleController.new,
);

/// 玻璃档位 → `PrismApp.liquidGlass`（[GlassMode.off] → null = 禁用玻璃）。
prism.LiquidGlassQuality? liquidGlassOf(GlassMode mode) => switch (mode) {
  GlassMode.off => null,
  GlassMode.standard => prism.LiquidGlassQuality.standard,
  GlassMode.ultra => prism.LiquidGlassQuality.ultra,
};

/// 当前 Tab 索引（0–4，语义对齐 router.dart 的 `BranchIndex`：
/// today / sort / summary / search / settings）。
final class CurrentTabIndex extends Notifier<int> {
  @override
  int build() => 0;

  /// 切换 Tab；越界断言（壳层环 3b 接线只传 0–4）。
  void set(int index) {
    assert(index >= 0 && index <= 4, 'Tab 索引越界：$index');
    state = index;
  }
}

final currentTabIndexProvider = NotifierProvider<CurrentTabIndex, int>(CurrentTabIndex.new);
