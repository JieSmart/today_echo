/// 设置分组与行式条目的共享控件：设置弹窗（桌面）与 Android 全屏设置页
/// 共用同一套「分组头 + 描边块 + 行式列表」语言。
///
/// 环 9 起全 Prism（TECH §3.6）：分组块 = 分组头（AppTextStyle）+ 描边容器
/// （scheme.outlineVariant，UI.md §4.2）；设置行 = `prism.ListRow` 插槽左右
/// 分置（旧 SplitRow 消费点退役，UI.md §4.2）；输入 = `prism.TextField` +
/// `prism.InputDecoration`；密钥输入 = `prism.SecretTextFormField`（见
/// llm_providers_section 的 _ApiKeyRow / 飞书 Secret 行）；步进器保留自绘、
/// 描边换 scheme token（UI.md §4.9）。文本输入弹窗（showEchoInputDialog）
/// 环 10 起 = `prism.showFloatingDialog` + `prism.InputDialog`。
library;

import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../../l10n/app_localizations.dart';
import '../../theme/theme.dart';

/// 一个设置分组：小节头（标题 + 可选说明，组外）+ 细描边块。
/// [showTitle] 为 false 时只渲染 desc（弹窗右栏：左列导航已标明分组名），
/// desc 也缺省则整块 `SizedBox.shrink()`（避免空 padding）。
/// 行间分隔线由各行自己负责（[SettingsRow.isLast]），与旧版一致。
final class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.title,
    this.desc,
    required this.children,
    this.showTitle = true,
  });

  final String title;
  final String? desc;
  final List<Widget> children;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    final Widget? header;
    if (showTitle) {
      header = Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: prism.AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
            if (desc != null) ...[
              const SizedBox(height: 2),
              Text(
                desc!,
                style: prism.AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      );
    } else if (desc != null) {
      header = Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(
          desc!,
          style: prism.AppTextStyle.caption1.of(context).copyWith(color: scheme.onSurfaceVariant),
        ),
      );
    } else {
      header = null;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ?header,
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

/// 一个行式条目（原型 .set-row）：左 label（强调字重）+ 说明小字下一行，
/// 右值/控件；行间发丝线（最后一条不加）。
final class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.desc,
    this.leading,
    this.trailing,
    this.onTap,
    this.isLast = false,
  });

  final String title;
  final String? desc;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    // ListRow 插槽左右分置（UI.md §4.2）：trailing 大时标题与尾部共享
    // 可用宽度、尾部保半行；标题随宽度自然换行，不右溢出。
    final row = Column(
      children: [
        prism.ListRow(
          leading: leading,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: prism.AppTextStyle.body.of(context, emphasized: true)),
              if (desc != null) ...[
                const SizedBox(height: 1),
                Text(
                  desc!,
                  style: prism.AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ],
          ),
          trailing: trailing ?? const SizedBox.shrink(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        ),
        if (!isLast) prism.Divider(height: 1, thickness: 1),
      ],
    );
    if (onTap == null) {
      return row;
    }
    // 整行按压（行内控件自带按压时这里只补行级按压，与旧 InkWell 语义一致）。
    return prism.PressRegion(
      onTap: onTap,
      shape: prism.AppShape.all(prism.AppCorner.none),
      overlay: prism.PressRegion.pressOverlay,
      child: row,
    );
  }
}

/// 步进器（原型 .stepper）：− 值 + 胶囊，mono 数字。
/// 保留自绘（UI.md §4.9），描边/禁用态走 scheme token。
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
    final scheme = prism.ColorScheme.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      // 子级是自然宽的 Row（mainAxisSize.min），大字号下整体等比收缩保单行
      // 不溢出（FittedBox 坑见 AGENTS.md：子级必须自然宽，定宽子级会被
      // 恒定缩小）。
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerEnd,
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
                style: prism.AppTextStyle.footnote
                    .of(context)
                    .copyWith(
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
    return prism.IconButton(
      key: key,
      onPressed: enabled ? onPressed : null,
      icon: Icon(icon),
      iconSize: 14,
      padding: EdgeInsets.zero,
      style: prism.ButtonStyle.from(
        minimumSize: const Size(32, 32),
        maximumSize: const Size(32, 32),
      ),
      tooltip: null,
    );
  }
}

/// 行内紧凑文本输入（原型 .set-row input）：Prism 描边输入框、无浮动 label
/// （label 作为占位提示）。失焦或回车时提交。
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
    final scheme = prism.ColorScheme.of(context);
    return SizedBox(
      width: widget.width,
      child: prism.TextField(
        key: widget.textFieldKey,
        controller: _controller,
        focusNode: _focus,
        obscureText: widget.obscureText,
        style: prism.AppTextStyle.footnote
            .of(context)
            .copyWith(color: scheme.onSurface, fontFeatures: const [FontFeature.tabularFigures()]),
        decoration: prism.InputDecoration(
          isDense: true,
          hintText: widget.label,
          hintStyle: prism.AppTextStyle.footnote
              .of(context)
              .copyWith(color: scheme.onSurfaceVariant),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        ),
        onSubmitted: (v) => widget.onSubmit(v),
      ),
    );
  }
}

/// 下拉锚点：行式描边胶囊（当前值 + caretDown），整块可按压。
/// 自组下拉（PopupAnchor + PopupMenu，UI.md §4.4）共用目标形态。
final class DropdownAnchor extends StatelessWidget {
  const DropdownAnchor({super.key, required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = prism.ColorScheme.of(context);
    return prism.PressRegion(
      onTap: onTap,
      shape: prism.AppShape.all(prism.AppCorner.sm),
      overlay: prism.PressRegion.pressOverlay,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        constraints: const BoxConstraints(minHeight: 34),
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: DefaultTextStyle(
          style: prism.AppTextStyle.footnote.of(context).copyWith(color: scheme.onSurface),
          child: child,
        ),
      ),
    );
  }
}

/// 弹输入对话框（术语表 / 手动添加模型共用）：取消返回 null，确定返回输入。
/// 环 10 起（TECH §3.7）= `prism.showFloatingDialog` + `prism.AlertDialog`
/// （`hasFields: true` 走表单文字层级与输入控件主题）。不用
/// `prism.InputDialog`：其提交不 trim（旧行为确定/回车都 trim，空白术语被
/// 调用方拒绝）、也无法向内部输入框透传测试 Key——保持行为等价走本组合。
Future<String?> showEchoInputDialog(
  BuildContext context, {
  required String title,
  String? hint,
  String? initial,
  Key? inputKey,
}) {
  final l10n = AppLocalizations.of(context)!;
  final controller = TextEditingController(text: initial);
  return prism.showFloatingDialog<String>(
    context: context,
    child: prism.AlertDialog(
      title: title,
      hasFields: true,
      actions: [
        prism.TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        prism.FilledButton(
          onPressed: () => Navigator.of(context).pop(controller.text.trim()),
          child: Text(l10n.ok),
        ),
      ],
      child: prism.TextFormField(
        key: inputKey,
        controller: controller,
        autofocus: true,
        decoration: prism.InputDecoration(hintText: hint),
        onFieldSubmitted: (v) => Navigator.of(context).pop(v.trim()),
      ),
    ),
  );
}
