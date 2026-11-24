/// 界面主题：Prism UI 主题（环 3a 起，环 13 清零后无 Material 桥）。
///
/// 视觉基调随本轮迁移换为 Prism 液态玻璃：琥珀仍是主色（作为 ColorScheme
/// 的 seed，tinted 风格压饱和度），暖纸/夜墨底保住「纸感」底色记忆。
/// 旧「灯下誊写 / 月浸靛青」Material 主题、AppThemeVariant 变体机制与
/// 混排期 Material 主题桥已按拍板 3 + 环 13 全删；页面取色走
/// `prism.ColorScheme.of(context)` 与 §2.2a 页面显式语义色，无
/// ThemeExtension token 通道。
///
/// 主题色值与语义出处：UI.md §2.2/§3.1 迁移表、
/// docs/今日回响 产品设计原型/styles.css（迁入项 token 一一对应）。
library;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

/// 品牌色与状态色的唯一定义处（迁入项 + 语义色通道常量，UI.md §3.1/§2.2a）。
///
/// 页面不得出现裸 `Color(0x…)`（说话人五色与自绘件深/亮档例外，集中在本类
/// 或各自定义处）；青瓷/青灰/危险按 §2.2a 以页面显式色表达（ColorScheme
/// 只读扩展的 success/warning 是库固定绿/橙，不走）。
abstract final class EchoColors {
  /// 交互主色 seed：琥珀（录制与主动操作；UI.md §2.2 定为
  /// `ColorScheme.fromSeed` 的种子，tinted 风格）。
  static const seed = Color(0xFFE2A75C);

  /// 录制 · 主动操作色：琥珀（录制点、波形、计时、主按钮）。
  static const recording = Color(0xFFE2A75C);

  /// 琥珀的深一档（按下态、呼吸点；自绘处显式用）。
  static const recordingDeep = Color(0xFFC98F45);

  /// 琥珀的亮色文本变体（亮色暖纸底上琥珀仅 1.8:1，文本/徽标用这一档）。
  static const recordingInk = Color(0xFF8A5F26);

  /// 暗色实心底（琥珀）上的文字色。
  static const recordingOn = Color(0xFF221809);

  /// 监听 · 确认色：青瓷（成功语义，UI.md §2.2a 页面显式色通道）。
  static const jade = Color(0xFF8FBBA9);

  /// 青瓷深一档（亮色主题下的确认文本/描边）。
  static const jadeDeep = Color(0xFF477462);

  /// 处理中色：青灰（UI.md §2.2a；产品没有「黄色警告」语义）。
  static const slate = Color(0xFF97A1B2);

  /// 青灰的亮色文本变体。
  static const slateInk = Color(0xFF626C7D);

  /// 最近删除 / 危险色（暗色档；UI.md §2.2a 映射 destructive）。
  static const danger = Color(0xFFB58585);

  /// 危险色的亮色文本变体。
  static const dangerInk = Color(0xFF945151);

  /// 亮色暖纸（scaffoldBackgroundColor；UI.md §3.1 迁入）。
  static const paper = Color(0xFFF1EEE8);

  /// 暗色夜墨（scaffoldBackgroundColor；UI.md §3.1 迁入）。
  static const night = Color(0xFF0D1015);

  /// 说话人标签五色循环（原样保留：说话人时间轴自绘专用，低饱和不抢
  /// 状态色，集中一处定义，页面只取用不新造）。
  static const speakerPalette = <Color>[
    Color(0xFF9FB4C7),
    Color(0xFFA9C4B4),
    Color(0xFFC9B48A),
    Color(0xFFB7A9C7),
    Color(0xFFC7A9A9),
  ];
}

/// Prism 主题（TECH §2.3）：琥珀 seed + tinted + 暖纸/夜墨底 + 中日韩回退链。
///
/// 语义角色（success/warning/destructive）在锁定 ref 6c47901 上是
/// ColorScheme 的只读扩展 getter（库内固定：success=绿 4CAF50 系、
/// warning=橙 FF9800 系、destructive=iOS 红），主题层无法覆写；按总指挥
/// 定夺（方案 B）**不做主题级映射**——青瓷/青灰/危险按 UI.md §2.2a 作
/// 页面级显式色（自绘件、自组件的显式 Color），不依赖 ColorSchemeExtension
/// 固定值；消费库固定语义色的组件（Banner 成功态、AlertDialog destructive、
/// TonalChip successContainer）在对应环走显式色参数或自绘替代，库默认
/// 绿/橙/红不得出现在界面验收中。
abstract final class EchoPrismTheme {
  /// 亮色 Prism 主题。
  static prism.ThemeData light() => _build(Brightness.light);

  /// 暗色 Prism 主题。
  static prism.ThemeData dark() => _build(Brightness.dark);

  static prism.ThemeData _build(Brightness brightness) {
    final scheme = prism.ColorScheme.fromSeed(
      seedColor: EchoColors.seed,
      brightness: brightness,
      // 首选 tinted：保留琥珀辨识度同时压住饱和度（UI.md §2.2 选型说明）。
      style: prism.ColorStyle.tinted,
    );
    return prism.ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: brightness == Brightness.dark ? EchoColors.night : EchoColors.paper,
      // 中日韩回退链（skill 条目 app-font-family-fallback）。
      fontFamilyFallback: prism.appFontFamilyFallback(
        platform: defaultTargetPlatform,
        locales: const [Locale('zh'), Locale('en')],
      ),
    );
  }
}

/// 品牌字体族（docs/今日回响 产品设计原型/styles.css 的 --serif / --mono）。
///
/// 资产在 pubspec.yaml `fonts:` 注册（Noto Serif SC 已子集化）；
/// Flutter 没注册时回退系统字体，因此所有取用处都带 fontFamilyFallback。
/// 标题/总结正文（衬线）与计时/时间戳（等宽）按 UI.md §2.3 页面级显式
/// 样式使用，不进 Prism ThemeData。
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
