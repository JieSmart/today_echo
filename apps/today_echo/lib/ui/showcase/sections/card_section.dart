/// 样张 §2 卡片区（showcase-spec §2）。
///
/// 2.1 可按压卡片（片段卡形态）；2.2 选中卡（主色填充）/ 错误卡（错误容器
/// 色 + 错误边框）；2.3 录音状态卡（深底：Card + 深色 SurfaceLevel 子树 +
/// 自绘琥珀录制点 + 等宽计时）；2.4 表面层级对照（page/card/block/inset）。
library;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../theme/theme.dart';
import '../showcase_state.dart';

/// §2 卡片区。
Widget cardSection(BuildContext context, ShowcaseState state, VoidCallback refresh) {
  final scheme = prism.ColorScheme.of(context);
  final dark = prism.Theme.brightnessOf(context) == Brightness.dark;

  return prism.generateSection(
    title: '2 · 卡片区',
    items: [
      // 2.1 可按压卡片（片段卡形态）：标题 + 两行摘要 + 底部 TonalChip 排。
      prism.Card(
        key: const Key('showcase-card-pressable'),
        onPressed: () {},
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('周会讨论', style: prism.AppTextStyle.body.of(context, emphasized: true)),
            const SizedBox(height: 4),
            Text(
              '讨论了下一季度的排期与分工，最后定了三个里程碑。',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: prism.AppTextStyle.subheadline
                  .of(context)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                prism.TonalChip(
                  label: '已转写',
                  color: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                ),
                prism.TonalChip(
                  label: '已确认',
                  color: EchoColors.jade.withValues(alpha: 0.15),
                  foregroundColor: dark ? EchoColors.jade : EchoColors.jadeDeep,
                ),
              ],
            ),
          ],
        ),
      ),
      // 2.2 选中卡（主色填充）与错误卡（错误容器色 + 错误边框）。
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: prism.Card(
              key: const Key('showcase-card-selected'),
              isSelected: true,
              fillsSelection: true,
              onPressed: () {},
              child: const Padding(padding: EdgeInsets.all(12), child: Text('选中卡 · 主色填充')),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: prism.Card(
              key: const Key('showcase-card-error'),
              isError: true,
              child: const Padding(padding: EdgeInsets.all(12), child: Text('错误卡 · 错误容器色与错误边框')),
            ),
          ),
        ],
      ),
      // 2.3 录音状态卡（深底）：深色 SurfaceLevel 子树 = 从应用 seed 派生
      // 的暗色 scheme 表面角色（UI.md §3.2「用 scheme 表面角色，不新造
      // token」），明暗两套下都保持墨黑底观感；琥珀录制点 + 等宽计时。
      _RecordingCard(),
      // 2.4 表面层级对照：暗色逐级抬亮可见，亮色分层靠描边不发灰。
      Row(
        children: [
          for (final level in prism.SurfaceLevel.values)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  children: [
                    Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: level.colorOf(scheme),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      level.name,
                      style: prism.AppTextStyle.caption2
                          .of(context)
                          .copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ],
    footer:
        '按压有 Prism 表面反馈（非 Material ripple）；选中用主色填充、'
        '错误用错误容器色+错误边框；深底卡墨黑观感、琥珀点对比达标、'
        '等宽数字不跳动；暗色逐级抬亮可见',
  );
}

/// 2.3 录音状态卡形态：Card 内一块深色 SurfaceLevel 子树。
///
/// 深底从应用 seed 的暗色 scheme 取 `surfaceContainerHigh`（surface 角色
/// 派生，不是裸色值；UI.md §3.2「重贴 Prism token」），明暗两套下都是
/// 墨黑底；琥珀录制点用 recording 本色（深底上对比达标）；计时走
/// JetBrains Mono + tabular figures。
final class _RecordingCard extends StatelessWidget {
  const _RecordingCard();

  @override
  Widget build(BuildContext context) {
    // 深色 scheme（seed 与主题一致）：表面角色逐级抬亮由体系管理。
    final dark = prism.ColorScheme.fromSeed(
      seedColor: EchoColors.seed,
      brightness: Brightness.dark,
      style: prism.ColorStyle.tinted,
    );
    return prism.Card(
      key: const Key('showcase-recording-card'),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: dark.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            // 自绘琥珀录制点（recording 本色；深底上对比达标）。
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(shape: BoxShape.circle, color: EchoColors.recording),
            ),
            const SizedBox(width: 10),
            Text(
              '00:12:34',
              style: TextStyle(
                fontFamily: EchoFonts.mono,
                fontFamilyFallback: EchoFonts.monoFallback,
                fontSize: 22,
                height: 1.2,
                color: dark.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 12),
            // 不占行尾的说明文字（Flexible 防 textScaler 2.0 下溢出）。
            Flexible(
              child: Text(
                '正在录音',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: prism.AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: dark.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
