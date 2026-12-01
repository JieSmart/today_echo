/// 产品身份信息的唯一来源：名字、包名前缀等只在这里定义，改名时只改这一处。
library;

abstract final class AppIdentity {
  /// 中文产品名（暂定，候选「闻声」）。
  static const nameZh = '今日回响';

  /// 英文产品名。
  static const nameEn = 'TodayEcho';

  /// 组织前缀，与 `flutter create --org` 保持一致。
  static const org = 'cn.jiedev';

  /// 本地数据目录名（位于平台的应用支持目录之下）。
  static const dataDirName = 'TodayEcho';

  /// 公开仓库（`owner/repo`）：版本检查、崩溃上报与关于页共用。
  static const githubRepository = 'JieSmart/today_echo';

  /// 仓库主页。
  static const githubUrl = 'https://github.com/$githubRepository';
}
