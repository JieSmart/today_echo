/// 界面主题：按设计原型「灯下誊写」重构的自定义 ColorScheme——
/// 亮色是暖纸灰、暗色是夜墨蓝黑；界面平时几乎无彩，
/// 琥珀 = 录制与主动操作（含交互选中态），青瓷 = 监听与确认（正向状态）。
///
/// 主题色值与语义出处：docs/DESIGN.md §2 与 §7.5 裁决、
/// docs/今日回响 产品设计原型/styles.css（token 一一对应）。
library;

import 'package:flutter/material.dart';

/// 品牌色与状态色的唯一定义处。
abstract final class EchoColors {
  /// 交互主色：琥珀（选中、链接、开关；DESIGN.md §7.5 裁决——
  /// 琥珀承担录制与主动操作，交互选中态不再用靛紫）。
  static const seed = Color(0xFFE2A75C);

  /// 录制 · 主动操作色：琥珀（灯下誊写 accent）。
  /// 录制点、波形、计时、主按钮。
  static const recording = Color(0xFFE2A75C);

  /// 琥珀的深一档（选中态描边、按下态）。
  static const recordingDeep = Color(0xFFC98F45);

  /// 琥珀的亮色文本变体：暗色直接用 [recording]（对 night 8.0:1），
  /// 亮色暖纸底上琥珀仅 1.8:1，文本/徽标用这一档（对 paper 4.8:1）。
  static const recordingInk = Color(0xFF8A5F26);

  /// 监听 · 确认色：青瓷（正向状态：监听中、已确认正事、成功）。
  static const jade = Color(0xFF8FBBA9);

  /// 青瓷深一档（亮色主题下的确认按钮文字/描边，对 paper 4.6:1）。
  static const jadeDeep = Color(0xFF477462);

  /// 处理中色：青灰（降噪就绪中、处理中胶囊）。
  static const slate = Color(0xFF97A1B2);

  /// 青灰的亮色文本变体（对 paper 4.6:1）。
  static const slateInk = Color(0xFF626C7D);

  /// 最近删除 / 危险色。
  static const danger = Color(0xFFB58585);

  /// 危险色的亮色文本变体（对 paper 5.1:1）。
  static const dangerInk = Color(0xFF945151);

  /// 失败徽标用的红（错误信息）。
  static const error = Color(0xFFB3261E);

  // —— 亮色（暖纸灰） ——
  static const paper = Color(0xFFF1EEE8);
  static const paperInk = Color(0xFF1C1B18);
  static const paperMuted = Color(0xFF6F6B63);
  static const paperHairline = Color(0x1A1C1B18);

  // —— 暗色（夜墨，对齐原型 --bg/--ink 族） ——
  static const night = Color(0xFF0D1015);
  static const nightInk = Color(0xFFE9E6DD);
  static const nightMuted = Color(0xFFA8ACB4);

  /// 原型 ink3 提亮一档（#787E88 对 surface 仅 3.96:1，提亮至 AA）。
  static const nightFaint = Color(0xFF8B929E);

  /// 原型 --line-soft：卡片 / 发丝线描边（surface 上的分隔）。
  static const lineSoft = Color(0xFF232933);

  /// 原型 --line：亮一档的主描边（悬浮块、输入框、过滤胶囊选中态）。
  static const line = Color(0xFF2B323E);

  /// 暗色分层底（原型 surface/panel 一族）。
  static const surfaceDark = Color(0xFF1B212B);
  static const sidebarDark = Color(0xFF141920);

  /// 侧栏 / 分层底色：亮色就是暖纸本体（分层靠描边，不发灰发紫），
  /// 暗色为夜墨族分层。
  static const sidebarLight = paper;

  /// 说话人标签五色循环（原型 .spk1–.spk5，低饱和不抢状态色）。
  /// 品牌色只允许在 EchoColors 定义——这组色板属于品牌色定义，
  /// 集中在此，页面代码只取用不新造。
  static const speakerPalette = <Color>[
    Color(0xFF9FB4C7),
    Color(0xFFA9C4B4),
    Color(0xFFC9B48A),
    Color(0xFFB7A9C7),
    Color(0xFFC7A9A9),
  ];
}

/// 构建亮/暗两套 [ThemeData]。
abstract final class EchoTheme {
  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: EchoColors.seed, brightness: brightness)
        .copyWith(
          // 主色直接取琥珀一族（fromSeed 只当取色通道）：
          // 亮色用深琥珀 ink 档（对暖纸底有对比度），暗色用原型 accent 本色，
          // 开关/滑块/选中态/进度条等 Material 消费端不再出现紫灰 tint。
          primary: dark ? EchoColors.recording : EchoColors.recordingInk,
          onPrimary: dark ? const Color(0xFF221809) : EchoColors.paper,
          surface: dark ? EchoColors.night : EchoColors.paper,
          onSurface: dark ? EchoColors.nightInk : EchoColors.paperInk,
          onSurfaceVariant: dark ? EchoColors.nightMuted : EchoColors.paperMuted,
          // 描边对齐原型：卡片 / 行分隔用 --line-soft，主描边用 --line，
          // 暗色下卡片明显浮在夜底之上（不再「黑上贴灰」）。
          outlineVariant: dark ? EchoColors.lineSoft : EchoColors.paperHairline,
          outline: dark ? EchoColors.line : EchoColors.paperHairline,
          // 中和 Material you 的 tonal surface：分层一律用中性灰阶，
          // 亮色不发灰、暗色为夜墨族分层（侧栏等 surfaceContainerLow 消费处直接受益）。
          surfaceContainerLowest: dark ? EchoColors.night : EchoColors.paper,
          surfaceContainerLow: dark ? EchoColors.sidebarDark : EchoColors.sidebarLight,
          surfaceContainer: dark ? EchoColors.surfaceDark : Colors.white,
          surfaceContainerHigh: dark ? EchoColors.surfaceDark : Colors.white,
          surfaceContainerHighest: dark ? EchoColors.surfaceDark : Colors.white,
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? EchoColors.night : EchoColors.paper,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        // 页标题统一衬线（原型 .screen-head h2：Noto Serif SC w600）。
        titleTextStyle: TextStyle(
          fontFamily: EchoFonts.serif,
          fontFamilyFallback: EchoFonts.serifFallback,
          fontSize: 20,
          height: 1.3,
          fontWeight: FontWeight.w600,
          color: dark ? EchoColors.nightInk : EchoColors.paperInk,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: dark ? EchoColors.surfaceDark : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dividerTheme: DividerThemeData(
        color: dark ? EchoColors.lineSoft : EchoColors.paperHairline,
        thickness: 1,
      ),
      // 开关：琥珀 on 态（primary 已指向琥珀族），胶囊轨道不发绿/紫。
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : (dark ? EchoColors.nightMuted : Colors.white),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : (dark ? EchoColors.line : EchoColors.paperHairline),
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : (dark ? EchoColors.lineSoft : EchoColors.paperHairline),
        ),
      ),
    );
  }
}

/// 品牌字体族（docs/今日回响 产品设计原型/styles.css 的 --serif / --mono）。
///
/// 资产在 pubspec.yaml `fonts:` 注册（Noto Serif SC 已子集化）；
/// Flutter 没注册时回退系统字体，因此所有取用处都带 fontFamilyFallback。
abstract final class EchoFonts {
  /// 标题 / 总结正文的衬线体（Noto Serif SC）。
  static const serif = 'NotoSerifSC';

  /// 衬线回退链：宋体（macOS）→ 系统。
  static const serifFallback = <String>['Songti SC', 'serif'];

  /// 时间戳 / 计时 / 数字的等宽体（JetBrains Mono）。
  static const mono = 'JetBrainsMono';

  /// 等宽回退链。
  static const monoFallback = <String>['SF Mono', 'Menlo', 'monospace'];
}
