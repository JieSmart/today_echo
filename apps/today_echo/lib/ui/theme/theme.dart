/// 界面主题：按设计原型「灯下誊写」重构的自定义 ColorScheme——
/// 亮色是暖纸灰、暗色是夜墨蓝黑；界面平时几乎无彩，
/// 主色调（accent）= 录制与主动操作（含交互选中态），青瓷 = 监听与确认。
///
/// 两套主色调对齐原型（styles.css `:root` 与 `html[data-theme="moon"]`）：
/// 「灯下誊写」灯色琥珀，「月浸靛青」月色靛青；结构色（纸/墨/描边）随变体
/// 微调，版式与组件语言不变。用户选择持久化在 [AppSettings.themeVariant]。
///
/// 主题色值与语义出处：docs/DESIGN.md §2 与 §7.5 裁决、
/// docs/今日回响 产品设计原型/styles.css（token 一一对应）。
library;

import 'package:echo_core/echo_core.dart';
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

  /// 暗色实心底（琥珀）上的文字色（原型 --accent-on）。
  static const recordingOn = Color(0xFF221809);

  // —— 月浸靛青（原型备选主题 html[data-theme="moon"]）——
  /// 月色靛青：月浸靛青的 accent（录制 · 主动），对月夜底 8.4:1。
  static const moonAccent = Color(0xFF8FAEDC);

  /// 月色靛青的深一档（原型 --accent-deep）。
  static const moonAccentDeep = Color(0xFF7697C9);

  /// 月色靛青的亮色文本档：对冷纸底 5.9:1，用于亮色主题的文本/图标。
  static const moonAccentInk = Color(0xFF3F5C8C);

  /// 亮色实心底（月色靛青）上的文字色。
  static const moonOnAccent = Color(0xFF101A2C);

  // —— 结构色（月浸靛青：月色冷调，比灯下誊青更冷半档）——
  static const moonNight = Color(0xFF0C1017);
  static const moonPanel = Color(0xFF131824);
  static const moonSurface = Color(0xFF19202B);
  static const moonInk = Color(0xFFE8EBF2);
  static const moonMuted = Color(0xFFA8AEBB);
  static const moonLineSoft = Color(0xFF222936);
  static const moonLine = Color(0xFF293240);
  static const moonPaper = Color(0xFFEDEFF5);
  static const moonPaperInk = Color(0xFF171B24);
  static const moonPaperMuted = Color(0xFF5E6675);
  static const moonPaperHairline = Color(0x1A171B24);
  static const moonInkBlockDark = Color(0xFF101722);
  static const moonInkBlockLight = Color(0xFF1A2433);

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

  /// 录音中状态卡的墨黑底（暗色主题下也是深墨块）。
  static const inkBlock = Color(0xFF1C1B18);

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

/// 一套「主色调变体 × 亮暗」解析后的界面 token。
///
/// 页面不再直接取暗色/亮色常量，而是 `EchoPalette.of(context)`：
/// 主色调由用户在设置里选（[AppThemeVariant]），亮暗仍跟随系统。
/// 语义色里只有 accent 族随变体变化；青瓷/青灰/红等状态色跨变体共享。
final class EchoPalette extends ThemeExtension<EchoPalette> {
  const EchoPalette({
    required this.variant,
    required this.brightness,
    required this.bg,
    required this.panel,
    required this.surface,
    required this.ink,
    required this.inkMuted,
    required this.hairline,
    required this.line,
    required this.accent,
    required this.accentDeep,
    required this.accentInk,
    required this.onAccent,
    required this.inkBlock,
  });

  /// 用户选择的主题变体。
  final AppThemeVariant variant;

  /// 当前亮暗（与 [ThemeData.brightness] 一致）。
  final Brightness brightness;

  /// 页面底色。
  final Color bg;

  /// 侧栏 / 低层表面（比 [bg] 略浅一档）。
  final Color panel;

  /// 卡片 / 输入框等浮起层。
  final Color surface;

  /// 主文字色。
  final Color ink;

  /// 次要文字色（说明、时间、占位）。
  final Color inkMuted;

  /// 卡片 / 行分隔的发丝线。
  final Color hairline;

  /// 主描边（悬浮块、输入框、选中态）。
  final Color line;

  /// 录制 · 主动操作色（实心与装饰：按钮底、录制点、描边、下划线）。
  final Color accent;

  /// accent 的深一档（呼吸点、按下态）。
  final Color accentDeep;

  /// accent 在亮色底上的可读文本档（暗色即 [accent]）。
  final Color accentInk;

  /// 实心 accent 底上的文字色。
  final Color onAccent;

  /// 录音中状态卡的墨黑底。
  final Color inkBlock;

  bool get isDark => brightness == Brightness.dark;

  /// 亮色底上的强调文本/图标色：暗色直接用 [accent]，亮色用 Ink 档保对比度。
  Color get accentOnSurface => isDark ? accent : accentInk;

  /// 解析某套变体在某亮暗下的 token。
  static EchoPalette resolve(AppThemeVariant variant, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    if (variant == AppThemeVariant.moon) {
      return dark ? _moonDark : _moonLight;
    }
    return dark ? _lampDark : _lampLight;
  }

  /// 取当前主题的 token；未注册扩展时（测试里裸 MaterialApp）回落到灯下誊写。
  static EchoPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<EchoPalette>() ?? resolve(AppThemeVariant.lamp, theme.brightness);
  }

  static const _lampDark = EchoPalette(
    variant: AppThemeVariant.lamp,
    brightness: Brightness.dark,
    bg: EchoColors.night,
    panel: EchoColors.sidebarDark,
    surface: EchoColors.surfaceDark,
    ink: EchoColors.nightInk,
    inkMuted: EchoColors.nightMuted,
    hairline: EchoColors.lineSoft,
    line: EchoColors.line,
    accent: EchoColors.recording,
    accentDeep: EchoColors.recordingDeep,
    accentInk: EchoColors.recordingInk,
    onAccent: EchoColors.recordingOn,
    inkBlock: EchoColors.inkBlock,
  );

  static const _lampLight = EchoPalette(
    variant: AppThemeVariant.lamp,
    brightness: Brightness.light,
    bg: EchoColors.paper,
    panel: EchoColors.sidebarLight,
    surface: Colors.white,
    ink: EchoColors.paperInk,
    inkMuted: EchoColors.paperMuted,
    hairline: EchoColors.paperHairline,
    line: EchoColors.paperHairline,
    accent: EchoColors.recording,
    accentDeep: EchoColors.recordingDeep,
    accentInk: EchoColors.recordingInk,
    onAccent: EchoColors.paperInk,
    inkBlock: EchoColors.inkBlock,
  );

  static const _moonDark = EchoPalette(
    variant: AppThemeVariant.moon,
    brightness: Brightness.dark,
    bg: EchoColors.moonNight,
    panel: EchoColors.moonPanel,
    surface: EchoColors.moonSurface,
    ink: EchoColors.moonInk,
    inkMuted: EchoColors.moonMuted,
    hairline: EchoColors.moonLineSoft,
    line: EchoColors.moonLine,
    accent: EchoColors.moonAccent,
    accentDeep: EchoColors.moonAccentDeep,
    accentInk: EchoColors.moonAccentInk,
    onAccent: EchoColors.moonOnAccent,
    inkBlock: EchoColors.moonInkBlockDark,
  );

  static const _moonLight = EchoPalette(
    variant: AppThemeVariant.moon,
    brightness: Brightness.light,
    bg: EchoColors.moonPaper,
    panel: EchoColors.moonPaper,
    surface: Colors.white,
    ink: EchoColors.moonPaperInk,
    inkMuted: EchoColors.moonPaperMuted,
    hairline: EchoColors.moonPaperHairline,
    line: EchoColors.moonPaperHairline,
    accent: EchoColors.moonAccent,
    accentDeep: EchoColors.moonAccentDeep,
    accentInk: EchoColors.moonAccentInk,
    onAccent: EchoColors.moonOnAccent,
    inkBlock: EchoColors.moonInkBlockLight,
  );

  @override
  EchoPalette copyWith({
    AppThemeVariant? variant,
    Brightness? brightness,
    Color? bg,
    Color? panel,
    Color? surface,
    Color? ink,
    Color? inkMuted,
    Color? hairline,
    Color? line,
    Color? accent,
    Color? accentDeep,
    Color? accentInk,
    Color? onAccent,
    Color? inkBlock,
  }) => EchoPalette(
    variant: variant ?? this.variant,
    brightness: brightness ?? this.brightness,
    bg: bg ?? this.bg,
    panel: panel ?? this.panel,
    surface: surface ?? this.surface,
    ink: ink ?? this.ink,
    inkMuted: inkMuted ?? this.inkMuted,
    hairline: hairline ?? this.hairline,
    line: line ?? this.line,
    accent: accent ?? this.accent,
    accentDeep: accentDeep ?? this.accentDeep,
    accentInk: accentInk ?? this.accentInk,
    onAccent: onAccent ?? this.onAccent,
    inkBlock: inkBlock ?? this.inkBlock,
  );

  @override
  EchoPalette lerp(ThemeExtension<EchoPalette>? other, double t) {
    if (other is! EchoPalette) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return EchoPalette(
      variant: t < 0.5 ? variant : other.variant,
      brightness: t < 0.5 ? brightness : other.brightness,
      bg: mix(bg, other.bg),
      panel: mix(panel, other.panel),
      surface: mix(surface, other.surface),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      hairline: mix(hairline, other.hairline),
      line: mix(line, other.line),
      accent: mix(accent, other.accent),
      accentDeep: mix(accentDeep, other.accentDeep),
      accentInk: mix(accentInk, other.accentInk),
      onAccent: mix(onAccent, other.onAccent),
      inkBlock: mix(inkBlock, other.inkBlock),
    );
  }
}

/// 页面取主题 token 的便捷入口：`context.echo.accent` / `context.echo.inkMuted`。
extension EchoPaletteContext on BuildContext {
  /// 当前主题的界面 token（主色调变体 × 亮暗）。
  EchoPalette get echo => EchoPalette.of(this);
}

/// 构建亮/暗两套 [ThemeData]（默认灯下誊写，可指定主色调变体）。
abstract final class EchoTheme {
  static ThemeData light({AppThemeVariant variant = AppThemeVariant.lamp}) =>
      _build(EchoPalette.resolve(variant, Brightness.light));

  static ThemeData dark({AppThemeVariant variant = AppThemeVariant.lamp}) =>
      _build(EchoPalette.resolve(variant, Brightness.dark));

  static ThemeData _build(EchoPalette palette) {
    final dark = palette.isDark;
    final scheme = ColorScheme.fromSeed(seedColor: palette.accent, brightness: palette.brightness)
        .copyWith(
          // 主色直接取 accent 一族（fromSeed 只当取色通道）：
          // 亮色用 Ink 档（对纸底有对比度），暗色用原型 accent 本色，
          // 开关/滑块/选中态/进度条等 Material 消费端不再出现紫灰 tint。
          primary: dark ? palette.accent : palette.accentInk,
          onPrimary: dark ? palette.onAccent : palette.bg,
          surface: palette.bg,
          onSurface: palette.ink,
          onSurfaceVariant: palette.inkMuted,
          // 描边对齐原型：卡片 / 行分隔用 --line-soft，主描边用 --line，
          // 暗色下卡片明显浮在夜底之上（不再「黑上贴灰」）。
          outlineVariant: palette.hairline,
          outline: dark ? palette.line : palette.hairline,
          // 中和 Material you 的 tonal surface：分层一律用中性灰阶，
          // 亮色不发灰、暗色为夜墨族分层（侧栏等 surfaceContainerLow 消费处直接受益）。
          surfaceContainerLowest: palette.bg,
          surfaceContainerLow: palette.panel,
          surfaceContainer: palette.surface,
          surfaceContainerHigh: palette.surface,
          surfaceContainerHighest: palette.surface,
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.bg,
      // 页面通过 EchoPalette.of(context) 取 accent 与结构 token。
      extensions: [palette],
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
          color: palette.ink,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dividerTheme: DividerThemeData(color: palette.hairline, thickness: 1),
      // 开关：accent on 态（primary 已指向 accent 族），胶囊轨道不发绿/紫。
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : (dark ? palette.inkMuted : Colors.white),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : (dark ? palette.line : palette.hairline),
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Colors.transparent : palette.hairline,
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
