/// 设置分组与行式条目的共享控件：设置弹窗（桌面）与 Android 全屏设置页
/// 共用同一套「描边块 + 行式列表」语言（DESIGN.md §4.1）。
///
/// 这里只放无业务状态的纯展示/输入控件——分组内容的装配逻辑在
/// `settings_sections.dart`（按分组枚举寻址的构建函数），供应商管理在
/// `llm_providers_section.dart`。
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/app_localizations.dart';
import '../../theme/theme.dart';
import '../../widgets/split_row.dart';

/// 一个设置分组：小节头（标题 + 可选说明，组外）+ 细描边块（radius 16）。
final class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, required this.title, this.desc, required this.children});

  final String title;
  final String? desc;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: text.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.08,
                ),
              ),
              if (desc != null) ...[
                const SizedBox(height: 2),
                Text(desc!, style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
              ],
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

/// 一个行式条目（原型 .set-row）：左 label（w500）+ 说明小字下一行，
/// 右值/控件；行间发丝线（最后一条不加）。
final class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.desc,
    this.trailing,
    this.onTap,
    this.isLast = false,
  });

  final String title;
  final String? desc;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final row = Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: context.echo.hairline)),
      ),
      // 放得下时 label 左、trailing 贴右同一行；放不下（窄宽度 / 大字号）
      // 时 trailing 换到下一行并保持右对齐，不右溢出（SplitRow）。
      child: SplitRow(
        spacing: 14,
        runSpacing: 10,
        leading: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
            if (desc != null) ...[
              const SizedBox(height: 1),
              Text(desc!, style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ],
        ),
        trailing: trailing ?? const SizedBox.shrink(),
      ),
    );
    if (onTap == null) {
      return row;
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

/// 步进器（原型 .stepper）：− 值 + 胶囊，mono 数字。
final class EchoStepper extends StatelessWidget {
  const EchoStepper({
    super.key,
    required this.value,
    required this.step,
    required this.min,
    required this.max,
    required this.format,
    required this.onChanged,
    this.minusKey,
    this.plusKey,
  });

  final int value;
  final int step;
  final int min;
  final int max;
  final String Function(int value) format;
  final ValueChanged<int> onChanged;
  final Key? minusKey;
  final Key? plusKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    final borderColor = palette.isDark ? palette.line : scheme.outlineVariant;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepButton(
            context,
            key: minusKey,
            icon: LucideIcons.minus,
            // 允许「当前值 + 步长」不整除边界：只要不在下限之下就可用，
            // 变化量 clamp 到边界（与旧 Slider 行为一致）。
            enabled: value > min,
            onPressed: () => onChanged((value - step).clamp(min, max)),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 74),
            child: Text(
              format(value),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontFamily: EchoFonts.mono,
                fontFamilyFallback: EchoFonts.monoFallback,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _stepButton(
            context,
            key: plusKey,
            icon: LucideIcons.plus,
            enabled: value < max,
            onPressed: () => onChanged((value + step).clamp(min, max)),
          ),
        ],
      ),
    );
  }

  Widget _stepButton(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      key: key,
      onPressed: enabled ? onPressed : null,
      icon: Icon(icon),
      iconSize: 14,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
}

/// 主题化的行内开关：琥珀 on 态（SwitchTheme 已在 theme.dart 配好）。
final class EchoSwitch extends StatelessWidget {
  const EchoSwitch({super.key, required this.value, required this.onChanged, this.switchKey});

  final Key? switchKey;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Switch(key: switchKey, value: value, onChanged: onChanged);
  }
}

/// 分段控件按钮行（原型 .seg：描边胶囊、选中项抬起一档底色）。
/// 窄宽度 / textScaler 2.0 下整行 FittedBox 等比收缩，保持单行分段外观不右溢出。
final class EchoSegmented extends StatelessWidget {
  const EchoSegmented({super.key, required this.children, this.segmentKey});

  /// 各分段按钮（自带上 / 下分隔线语义，由 [_SegmentedButton] 的 showDivider 决定）。
  final List<Widget> children;

  /// 传给外层容器的 key（测试定位用）。
  final Key? segmentKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    return Container(
      key: segmentKey,
      decoration: BoxDecoration(
        border: Border.all(color: palette.isDark ? palette.line : scheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      // 子级是自然宽的 Row，不会被定宽约束恒缩（FittedBox 坑，见 AGENTS.md）。
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

/// 分段控件的一档：文字 + 可选分隔线，选中浅底 + w600。
final class SegmentedOption extends StatelessWidget {
  const SegmentedOption({
    super.key,
    required this.label,
    required this.selected,
    required this.showDivider,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    return Material(
      color: selected ? palette.surface : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: true,
          selected: selected,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: showDivider ? Border(right: BorderSide(color: palette.hairline)) : null,
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 行内紧凑文本输入（原型 .set-row input）：panel 底、1px 描边、radius 8、
/// 聚焦琥珀描边、无浮动 label（label 作为占位提示）。
/// 失焦或回车时提交。
/// [textFieldKey] 转给内部 TextField（key 不放在包装组件上，便于测试 finder 唯一命中）。
final class InlineTextField extends StatefulWidget {
  const InlineTextField({
    super.key,
    required this.label,
    required this.onSubmit,
    this.initialValue,
    this.obscureText = false,
    this.textFieldKey,
    this.width = 240,
  });

  final String label;
  final String? initialValue;
  final bool obscureText;
  final Key? textFieldKey;

  /// 输入框宽度（默认 240，与设置行 trailing 对齐；供应商详情里可收窄）。
  final double width;
  final Future<void> Function(String value) onSubmit;

  @override
  State<InlineTextField> createState() => InlineTextFieldState();
}

final class InlineTextFieldState extends State<InlineTextField> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialValue);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && _controller.text != (widget.initialValue ?? '')) {
        widget.onSubmit(_controller.text);
      }
    });
  }

  @override
  void didUpdateWidget(covariant InlineTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // initialValue 变化（如掩码回显：切「显示明文」时把已存 key 灌进输入框）
    // 同步到 controller——未聚焦时才灌（聚焦中是用户正在输入的内容，不覆盖）。
    if (widget.initialValue != oldWidget.initialValue && !_focus.hasFocus) {
      _controller.text = widget.initialValue ?? '';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.echo;
    final border = BorderSide(color: palette.isDark ? palette.line : scheme.outlineVariant);
    OutlineInputBorder roundBorder(BorderSide side) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: side);
    return SizedBox(
      width: widget.width,
      child: TextField(
        key: widget.textFieldKey,
        controller: _controller,
        focusNode: _focus,
        obscureText: widget.obscureText,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: scheme.onSurface, fontFeatures: const [FontFeature.tabularFigures()]),
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.label,
          hintStyle: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
          filled: true,
          fillColor: palette.isDark ? palette.bg : palette.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          border: roundBorder(border),
          enabledBorder: roundBorder(border),
          focusedBorder: roundBorder(BorderSide(color: palette.accent, width: 1.2)),
        ),
        onSubmitted: (v) => widget.onSubmit(v),
      ),
    );
  }
}

/// 弹输入对话框（术语表 / 手动添加模型共用）：取消返回 null，确定返回输入。
/// 走根 Navigator 的 showDialog 默认即根（嵌套 Navigator 陷阱见
/// storage_path_row.dart 的注释——这里只弹对话框，不关页面路由）。
Future<String?> showEchoInputDialog(
  BuildContext context, {
  required String title,
  String? hint,
  String? initial,
  Key? inputKey,
}) {
  final l10n = AppLocalizations.of(context)!;
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextField(
        key: inputKey,
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.of(dialogContext).pop(v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(controller.text.trim()),
          child: Text(l10n.ok),
        ),
      ],
    ),
  );
}
