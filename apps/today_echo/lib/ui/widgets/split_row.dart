/// 行式条目的左右两簇版式：放得下时左簇靠左、右簇靠右（至少 [spacing] 间距），
/// 放不下时右簇换到下一行并保持右对齐（[runSpacing] 行距）。
///
/// 为什么不用 Wrap：Wrap 的 spaceBetween 要生效，Wrap 自身必须先拿到满宽，
/// 而子级一旦用 Align 撑满宽度，Wrap 就任何时候都会折行（设置行与「下载内容」
/// 清单都因此退化成上下两行 / 行宽参差居中）。这里在布局期实测两簇自然宽，
/// 按是否放得下选单行或折行，一次算准；文字放大时左簇先按可用宽折行、右簇
/// 再换行，不产生 RenderFlex 溢出。
///
/// 只按从左到右排版（应用只提供中 / 英，无 RTL 需求）；宽度跟随父级，
/// 父级宽度无界时按内容宽收缩。
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 左右两簇的行式容器，见库注释。
final class SplitRow extends MultiChildRenderObjectWidget {
  SplitRow({
    super.key,
    required Widget leading,
    required Widget trailing,
    this.spacing = 14,
    this.runSpacing = 10,
  }) : super(children: [leading, trailing]);

  /// 同一行时两簇之间的最小间距。
  final double spacing;

  /// 折行时两行之间的行距。
  final double runSpacing;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSplitRow(spacing, runSpacing);

  @override
  // ignore: library_private_types_in_public_api
  void updateRenderObject(BuildContext context, covariant _RenderSplitRow renderObject) {
    renderObject
      ..spacing = spacing
      ..runSpacing = runSpacing;
  }
}

final class _SplitRowParentData extends ContainerBoxParentData<RenderBox> {}

final class _RenderSplitRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SplitRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SplitRowParentData> {
  _RenderSplitRow(this._spacing, this._runSpacing);

  double get spacing => _spacing;
  double _spacing;
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  double get runSpacing => _runSpacing;
  double _runSpacing;
  set runSpacing(double value) {
    if (value == _runSpacing) return;
    _runSpacing = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SplitRowParentData) {
      child.parentData = _SplitRowParentData();
    }
  }

  /// 单行判定：两簇自然宽加上最小间距不超过可用宽。
  bool _fits(double available, Size leading, Size trailing) =>
      !available.isFinite || leading.width + spacing + trailing.width <= available;

  @override
  void performLayout() {
    final leading = firstChild!;
    final trailing = lastChild!;
    final available = constraints.maxWidth;
    final childConstraints = BoxConstraints(maxWidth: available);
    leading.layout(childConstraints, parentUsesSize: true);
    trailing.layout(childConstraints, parentUsesSize: true);

    final leadingSize = leading.size;
    final trailingSize = trailing.size;
    final leadingData = leading.parentData! as _SplitRowParentData;
    final trailingData = trailing.parentData! as _SplitRowParentData;

    final double width;
    final double height;
    if (_fits(available, leadingSize, trailingSize)) {
      // 单行：两簇垂直居中，右簇贴右边缘。
      width = available.isFinite ? available : leadingSize.width + spacing + trailingSize.width;
      height = math.max(leadingSize.height, trailingSize.height);
      leadingData.offset = Offset(0, (height - leadingSize.height) / 2);
      trailingData.offset = Offset(width - trailingSize.width, (height - trailingSize.height) / 2);
    } else {
      // 折行：左簇占第一行，右簇在第二行贴右。
      width = available;
      height = leadingSize.height + runSpacing + trailingSize.height;
      leadingData.offset = Offset.zero;
      trailingData.offset = Offset(width - trailingSize.width, leadingSize.height + runSpacing);
    }
    size = constraints.constrain(Size(width, height));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final leading = firstChild!;
    final trailing = lastChild!;
    final available = constraints.maxWidth;
    final childConstraints = BoxConstraints(maxWidth: available);
    final leadingSize = leading.getDryLayout(childConstraints);
    final trailingSize = trailing.getDryLayout(childConstraints);
    if (_fits(available, leadingSize, trailingSize)) {
      final width = available.isFinite
          ? available
          : leadingSize.width + spacing + trailingSize.width;
      return constraints.constrain(Size(width, math.max(leadingSize.height, trailingSize.height)));
    }
    return constraints.constrain(
      Size(available, leadingSize.height + runSpacing + trailingSize.height),
    );
  }

  // 内在尺寸：宽度够并排就取两簇较高者，不够就两行相加。
  @override
  double computeMinIntrinsicWidth(double height) =>
      firstChild!.getMinIntrinsicWidth(height) + spacing + lastChild!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      firstChild!.getMaxIntrinsicWidth(height) + spacing + lastChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      width >= computeMaxIntrinsicWidth(double.infinity)
      ? math.max(firstChild!.getMinIntrinsicHeight(width), lastChild!.getMinIntrinsicHeight(width))
      : firstChild!.getMinIntrinsicHeight(width) +
            runSpacing +
            lastChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      width >= computeMaxIntrinsicWidth(double.infinity)
      ? math.max(firstChild!.getMaxIntrinsicHeight(width), lastChild!.getMaxIntrinsicHeight(width))
      : firstChild!.getMaxIntrinsicHeight(width) +
            runSpacing +
            lastChild!.getMaxIntrinsicHeight(width);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}
