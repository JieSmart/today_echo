/// 样张 §6 加载与骨架区（showcase-spec §6）。
///
/// 6.1 行内加载弧；6.2 页面级加载；6.3 确定/不确定进度条；6.4 骨架占位
/// （一行假列表行）；6.5 顶栏加载条开关（控制页面骨架 ScaffoldBar 的
/// LoadingBar active）。
library;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../showcase_state.dart';

/// §6 加载与骨架区。
Widget loadingSection(BuildContext context, ShowcaseState state, VoidCallback refresh) {
  return prism.generateSection(
    title: '6 · 加载与骨架区',
    items: [
      // 6.1 行内加载弧（与图标尺寸一致；semanticLabel 进语义树）。
      prism.ListRow(
        title: const Text('行内加载'),
        trailing: const prism.ActivityIndicator(size: 20, semanticLabel: '正在加载'),
      ),
      // 6.2 页面级加载（空状态插画尺寸的 80%）。
      prism.ListRow(
        title: const Text('页面级加载'),
        trailing: SizedBox(
          width: 40,
          height: 40,
          child: prism.ActivityIndicator.page(semanticLabel: '正在加载'),
        ),
      ),
      // 6.3 确定进度（0.6）与不确定态（双段动画）。
      prism.LinearProgressIndicator(value: 0.6, key: const Key('showcase-linear-value')),
      const SizedBox(height: 8),
      prism.LinearProgressIndicator(value: null, key: const Key('showcase-linear-indeterminate')),
      const SizedBox(height: 8),
      // 6.4 骨架占位：一行假列表行（SkeletonText ×2 + SkeletonPill），
      // 呼吸相位同步；减少动态效果时静止。
      prism.ListRow(
        title: prism.SkeletonText(
          width: 180,
          style: prism.AppTextStyle.body.of(context, emphasized: true),
        ),
        subtitle: prism.SkeletonText(width: 260, style: prism.AppTextStyle.caption1.of(context)),
        trailing: const prism.SkeletonPill(width: 48, height: 20),
      ),
      // 6.5 顶栏加载条：开关控制页面骨架 LoadingBar 的 active
      // （进入 240ms / 退出 200ms；不占布局、覆盖内容上方、忽略指针）。
      prism.ListRow(
        title: const Text('顶栏加载条'),
        subtitle: const Text('240ms 进入 / 200ms 退出；不占布局、覆盖内容上方'),
        trailing: prism.Switch(
          key: const Key('showcase-loading-switch'),
          value: state.loadingBar.value,
          semanticLabel: '顶栏加载条',
          onChanged: (v) {
            state.loadingBar.value = v;
            refresh();
          },
        ),
      ),
    ],
    footer:
        '行内弧与图标尺寸一致；页面级加载为插画 80%；'
        '确定进度条给百分比语义、不确定态双段动画；'
        '骨架呼吸相位同步、减少动态效果时静止；'
        '顶栏加载条过渡 240ms/200ms、覆盖内容不占布局',
  );
}
