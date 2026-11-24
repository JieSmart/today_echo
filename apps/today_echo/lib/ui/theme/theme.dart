/// 界面主题：Prism UI 主题（环 3a 起，环 13 清零后无 Material 桥）。
///
/// 视觉基调随本轮迁移换为 Prism 液态玻璃：蓝为主色（作为 ColorScheme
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
  /// 交互主色 seed：蓝（2026-11-24 用户拍板 0xFF3B82F6；录制与主动
  /// 操作；UI.md §2.2 定为 `ColorScheme.fromSeed` 的种子，tinted 风格）。
  static const seed = Color(0xFF3B82F6);

  /// 录制 · 主动操作色：蓝（录制点、波形、计时、主按钮）。
  static const recording = Color(0xFF3B82F6);

  /// 蓝的深一档（按下态、呼吸点；自绘处显式用；同色相低一档明度，
  /// 按压/呼吸与基础档可见区分）。
  static const recordingDeep = Color(0xFF2F6BD8);

  /// 蓝的亮色文本变体（亮色暖纸底上蓝 0xFF3B82F6 仅 3.2:1，文本/徽标
  /// 用这一档 5.8:1，≥4.5:1 AA）。
  static const recordingInk = Color(0xFF1D4ED8);

  /// 蓝的暗色表面文本变体（换蓝复检 P2，2026-11-24）：暗色下 TextButton
  /// 主要落点是弹窗（block 表面）与卡片（card 表面），recording 本色
  /// 0xFF3B82F6 对 card 0x22262F 仅 4.12:1、对 block 0x2F323C 仅 3.48:1，
  /// 均不达正文 AA——用更亮档 0xFF60A5FA：对 card 5.96:1、对 block
  /// 5.03:1，双表面 ≥4.5:1（实测值，见 UI.md §2.2a）。注意「对夜墨底
  /// 5.2:1 / 图标墨黑底 4.7:1」只适用于 scaffold 夜墨与菜单栏图标那两个
  /// 固定表面，不是按钮落点基准。
  static const recordingInkDark = Color(0xFF60A5FA);

  /// 蓝实心底上的文字色（白；对 0xFF3B82F6 3.7:1（AA-large 达标）；
  /// 正文级蓝底建议用 recordingDeep 实心底，白字 5.0:1 达标）。
  static const recordingOn = Color(0xFFFFFFFF);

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

/// Prism 主题（TECH §2.3）：蓝 seed + tinted + 暖纸/夜墨底 + 中日韩回退链。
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
      // 首选 tinted：保留蓝辨识度同时压住饱和度（UI.md §2.2 选型说明）。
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

  /// 主按钮（FilledButton）与文字按钮（TextButton）主题档（P2b，
  /// 2026-11-24）：prism 的 FilledButton 默认底色取 scheme.primary
  /// （=种子本色 0xFF3B82F6），白字仅 3.68:1；TextButton 默认前景取
  /// scheme.primary，亮色暖纸底上仅 3.18:1。按钮标签是 subheadline
  /// 15px w600（common_button.dart `_defaultsOf`，不属 WCAG 大字号），
  /// 须按正文 AA 处理：
  /// - filled 槽：底色固定 recordingDeep（0xFF2F6BD8）+ 白字
  ///   recordingOn，5.0:1 达标（UI.md §3.1 recordingOn 行口径）。
  /// - text 槽：亮色档 recordingInk（0xFF1D4ED8，对暖纸 5.8:1）、
  ///   暗色档 recordingInkDark（0xFF60A5FA，对暗色 card 表面 0x22262F
  ///   5.96:1、对暗色 block 表面 0x2F323C 5.03:1，双落点 ≥4.5:1；
  ///   recordingInk 是亮底文本档，暗底上过暗；recording 本色对 card
  ///   仅 4.12:1、对 block 仅 3.48:1，也不达标——换蓝复检 P2）。
  ///
  /// prism.ThemeData 没有按钮槽位，用 `prism.ButtonTheme.merge` 在
  /// app.dart 与测试壳的 builder 注入（解析顺序：按钮自身 style →
  /// ButtonTheme → 默认；danger 等显式 style 的按钮不受影响，disabled
  /// 态未设色时回落默认淡档）。[brightness] 由 builder 处
  /// `prism.Theme.brightnessOf(context)` 传入（HUD 等永远暗色的独立
  /// engine 同走暗色档）。两套档位均为 `static final` 单例：减少 builder
  /// 重建时的分配（P3 备注：库内 ButtonTheme.merge 仍每次新建实例，
  /// ButtonThemeData 未重写 `==`，父重建时的无效通知照旧）。
  static prism.ButtonThemeData buttonTheme(Brightness brightness) =>
      brightness == Brightness.dark ? _buttonThemeDark : _buttonThemeLight;

  /// FilledButton 档（亮暗通用）：recordingDeep 实心底 + recordingOn 白字。
  static final prism.ButtonStyle _filledButtonStyle = prism.ButtonStyle.from(
    backgroundColor: EchoColors.recordingDeep,
    foregroundColor: EchoColors.recordingOn,
  );

  static final prism.ButtonThemeData _buttonThemeLight = prism.ButtonThemeData(
    filled: _filledButtonStyle,
    text: prism.ButtonStyle.from(foregroundColor: EchoColors.recordingInk),
  );

  static final prism.ButtonThemeData _buttonThemeDark = prism.ButtonThemeData(
    filled: _filledButtonStyle,
    text: prism.ButtonStyle.from(foregroundColor: EchoColors.recordingInkDark),
  );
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
