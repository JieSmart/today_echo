/// Prism UI 自带操作标签（`UiLocalizations` 20 条）的中英映射。
///
/// 实现 `prism.UiLocalizations`：库内控件（SearchField 清除、弹窗取消、
/// Switch 语义标签、SelectableText 菜单等）的文案从自有 ARB 取，不依赖
/// Prism 的默认英文串。delegate 仿 FlClash `lib/common/app_localizations.dart`：
/// `load` 返回 `SynchronousFuture`（不跨 isolate，无异步空白）。
///
/// 缺 delegate 时库内控件在 debug 下断言崩溃，必须随 [AppLocalizations.delegate]
/// 一起注册到 `localizationsDelegates`（环 3b 在 app.dart 接线；键清单
/// 见 PRODUCT「UiLocalizations 20 条内置文案」：back/cancel/clearSearch/
/// close/copy/cut/dialog/hidePassword/more/noSearchResults/paste/reset/
/// select/search/selectAll/showLess/showMore/showPassword/sort/submit）。
library;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';

/// Prism UI 操作标签的本地化实现（20 条 getter，对齐锁定 ref 6c47901 的
/// `lib/l10n.dart` 接口）。
final class AppUiLocalizations implements prism.UiLocalizations {
  const AppUiLocalizations(this._localizations);

  /// 注册到 `localizationsDelegates` 的委托（zh/en 双语言）。
  static const LocalizationsDelegate<prism.UiLocalizations> delegate =
      _AppUiLocalizationsDelegate();

  final AppLocalizations _localizations;

  @override
  String get back => _localizations.back;

  @override
  String get cancel => _localizations.cancel;

  @override
  String get clearSearch => _localizations.clearSearch;

  @override
  String get close => _localizations.close;

  @override
  String get copy => _localizations.copy;

  @override
  String get cut => _localizations.cut;

  @override
  String get dialog => _localizations.dialog;

  @override
  String get hidePassword => _localizations.hidePassword;

  @override
  String get more => _localizations.more;

  @override
  String get noSearchResults => _localizations.noSearchResults;

  @override
  String get paste => _localizations.paste;

  @override
  String get reset => _localizations.reset;

  @override
  String get select => _localizations.select;

  @override
  String get search => _localizations.search;

  @override
  String get selectAll => _localizations.selectAll;

  @override
  String get showLess => _localizations.showLess;

  @override
  String get showMore => _localizations.showMore;

  @override
  String get showPassword => _localizations.showPassword;

  @override
  String get sort => _localizations.sort;

  @override
  String get submit => _localizations.submit;
}

/// 委托：语言覆盖与 `AppLocalizations` 一致（zh/en），加载即同步返回。
final class _AppUiLocalizationsDelegate extends LocalizationsDelegate<prism.UiLocalizations> {
  const _AppUiLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.delegate.isSupported(locale);

  @override
  Future<prism.UiLocalizations> load(Locale locale) =>
      SynchronousFuture<prism.UiLocalizations>(AppUiLocalizations(lookupAppLocalizations(locale)));

  @override
  bool shouldReload(_AppUiLocalizationsDelegate old) => false;
}
