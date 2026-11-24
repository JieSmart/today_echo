/// 样张 §5 弹窗与轻提示区（showcase-spec §5，每格一个触发按钮）。
///
/// 5.1 普通确认弹窗；5.2 危险确认弹窗（**不用** `AlertDialog(destructive:
/// true)`——按 UI.md §2.2a 硬约束，危险按钮 style 传 dangerInk）；5.3 宽屏
/// 表单弹窗（showFormSheet）；5.4 侧边 sheet；5.5 Banner 四级（成功/处理中
/// 一律 info 级，错误保留 error 级）；5.6 上下文菜单（ContextMenuRegion）。
/// Banner 触发经页面骨架的 `BannerHost`（showcase_page 包住整个 body）。
library;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../theme/theme.dart';
import '../showcase_state.dart';

/// §5 弹窗与轻提示区。
Widget overlaySection(BuildContext context, ShowcaseState state, VoidCallback refresh) {
  final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
  final dangerInk = dark ? EchoColors.danger : EchoColors.dangerInk;
  final bar = prism.AppTextStyle.body.of(context, emphasized: true);

  Future<void> showConfirm() => prism.showFloatingDialog<bool>(
    context: context,
    child: prism.AlertDialog(
      title: '确认生成总结？',
      actions: [
        prism.TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
        prism.FilledButton(
          key: const Key('showcase-dialog-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('生成总结'),
        ),
      ],
      child: const Text('点击后开始生成今天 11 月 23 日的总结，大约需要半分钟。'),
    ),
  );

  Future<void> showDangerConfirm() => prism.showFloatingDialog<bool>(
    context: context,
    child: prism.AlertDialog(
      title: '彻底删除这段录音？',
      actions: [
        prism.TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('再想想')),
        // 危险动作：style 传 dangerInk 前景色（UI.md §2.2a/§4.5），
        // 不用 AlertDialog(destructive: true)（库固定 iOS 红）。
        prism.TextButton(
          key: const Key('showcase-danger-confirm'),
          style: prism.ButtonStyle.from(foregroundColor: dangerInk),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('彻底删除'),
        ),
      ],
      child: const Text('删除后不可恢复，也会从搜索与归置中消失。'),
    ),
  );

  Future<void> showForm() => prism.showFormSheet<void>(
    context: context,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('新增供应商', style: prism.AppTextStyle.title2.of(sheetContext)),
          const SizedBox(height: 12),
          prism.ListRow(
            title: const Text('接口地址'),
            trailing: SizedBox(
              width: 220,
              child: prism.TextField(
                decoration: const prism.InputDecoration(hintText: 'https://…/v1'),
              ),
            ),
          ),
          prism.ListRow(
            title: const Text('默认指派'),
            trailing: Text('总结', style: prism.AppTextStyle.footnote.of(sheetContext)),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: prism.FilledButton(
              key: const Key('showcase-form-save'),
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('保存'),
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> showSideSheet() => prism.showModalSideSheet<void>(
    context: context,
    builder: (sheetContext) => SizedBox(
      width: 300,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('详情扩展', style: prism.AppTextStyle.title2.of(sheetContext)),
            const SizedBox(height: 12),
            prism.ListRow(title: const Text('片段'), trailing: const Text('周会讨论')),
            prism.ListRow(title: const Text('时长'), trailing: const Text('3 分钟')),
            prism.ListRow(title: const Text('说话人'), trailing: const Text('2 人')),
            const SizedBox(height: 12),
            prism.TextButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('关闭'),
            ),
          ],
        ),
      ),
    ),
  );

  return prism.generateSection(
    title: '5 · 弹窗与轻提示区',
    items: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          prism.TonalButton(
            key: const Key('showcase-trigger-dialog'),
            label: '普通确认弹窗',
            onPressed: showConfirm,
          ),
          prism.TonalButton(
            key: const Key('showcase-trigger-danger'),
            label: '危险确认弹窗',
            onPressed: showDangerConfirm,
          ),
          prism.TonalButton(
            key: const Key('showcase-trigger-form'),
            label: '宽屏表单弹窗',
            onPressed: showForm,
          ),
          prism.TonalButton(
            key: const Key('showcase-trigger-sheet'),
            label: '侧边 sheet',
            onPressed: showSideSheet,
          ),
        ],
      ),
      // 5.5 Banner 四级触发（成功/处理中一律 info 中性级，UI.md §2.2a；
      // 错误保留 error 级）。同文案同级别自动合并、多条可堆叠（库行为）。
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _BannerButton(
            key: const Key('showcase-banner-success'),
            label: '成功提示',
            text: '已保存到本机',
            level: prism.BannerLevel.info,
          ),
          _BannerButton(
            key: const Key('showcase-banner-processing'),
            label: '处理中提示',
            text: '正在转写，稍后回来',
            level: prism.BannerLevel.info,
          ),
          _BannerButton(
            key: const Key('showcase-banner-info'),
            label: '普通信息',
            text: '监听已开启',
            level: prism.BannerLevel.info,
          ),
          _BannerButton(
            key: const Key('showcase-banner-error'),
            label: '错误提示',
            text: '转写失败，已回退本机模型',
            level: prism.BannerLevel.error,
          ),
        ],
      ),
      // 5.6 上下文菜单：长按 / 右键弹出，分组与危险项着色。
      prism.ContextMenuRegion(
        key: const Key('showcase-context-menu'),
        menuItems: [
          prism.PopupMenuItem(label: '查看文字稿', onPressed: () {}),
          prism.PopupMenuItem(label: '复制摘要', glyph: icons.Glyphs.copy, onPressed: () {}),
          prism.PopupMenuItem(
            label: '彻底删除',
            section: const prism.PopupMenuSection(title: '危险操作'),
            danger: true,
            onPressed: () {},
          ),
        ],
        child: prism.Card(
          onPressed: () {},
          child: prism.ListRow(
            title: Text('长按 / 右键打开菜单', style: bar),
            subtitle: const Text('桌面右键、触屏长按、键盘菜单键都可触发'),
            trailing: const icons.GlyphIcon(icons.Glyphs.more),
          ),
        ),
      ),
    ],
    footer:
        '打开/关闭动画最后一帧无闪烁无外框消失（逐个盯，M7）；'
        '点遮罩返回 null；宽屏居中表单卡、窄屏底部 sheet；'
        'Banner 从顶部出现、颜色对应四级语义（成功=info 青瓷观感文案、'
        '处理中=info 青灰观感文案、错误=error 红）；多条连点可堆叠；'
        '菜单分组与危险项着色',
  );
}

/// 5.5 Banner 触发按钮：经页面骨架的 BannerHost 显示轻提示。
final class _BannerButton extends StatelessWidget {
  const _BannerButton({super.key, required this.label, required this.text, required this.level});

  final String label;
  final String text;
  final prism.BannerLevel level;

  @override
  Widget build(BuildContext context) {
    final dark = prism.Theme.brightnessOf(context) == Brightness.dark;
    final ink = level == prism.BannerLevel.error
        ? (dark ? EchoColors.danger : EchoColors.dangerInk)
        : (dark ? EchoColors.slate : EchoColors.slateInk);
    return prism.TextButton(
      style: prism.ButtonStyle.from(foregroundColor: ink),
      onPressed: () {
        // BannerHost 由 showcase_page 包住整个 body。
        prism.BannerHost.maybeOf(context)?.show(text, level: level);
      },
      child: Text(label),
    );
  }
}
