/// 应用本地状态：跨重启记录「上次是否在监听」与「首启默认值是否已落库」。
///
/// 状态统一存本机 SQLite 的 `app_config` 表（经 `ConfigStore` 契约），
/// 不再写数据目录下的 JSON / 标记小文件。
///
/// Android 14+ 不允许开机自启麦克风前台服务，改为：下次打开 App 时据此
/// 自动恢复监听（macOS 由登录自启 + 常驻进程覆盖，此标记同样无害）。
library;

import 'package:echo_core/echo_core.dart';

/// 本地状态存储（底层是配置库）。
final class AppLocalState {
  /// 绑定统一的配置存储（生产为 `DriftConfigStore`）。
  AppLocalState(this._store);

  final ConfigStore _store;

  /// 读取「是否在监听」标记；缺失或损坏时返回 false。
  Future<bool> readListeningFlag() async {
    try {
      return await _store.read(ConfigKeys.listening) == 'true';
    } catch (_) {
      return false;
    }
  }

  /// 写入「是否在监听」标记；写入失败静默忽略（只影响恢复体验）。
  Future<void> writeListeningFlag(bool value) async {
    try {
      await _store.write(ConfigKeys.listening, value.toString());
    } catch (_) {
      // 状态写失败不影响主流程。
    }
  }

  /// 首次启动的默认设置是否已落库。
  Future<bool> readFirstLaunchDone() async {
    try {
      return await _store.read(ConfigKeys.firstLaunchDone) == 'true';
    } catch (_) {
      return false;
    }
  }

  /// 标记首次启动的默认设置已落库。
  Future<void> writeFirstLaunchDone(bool value) async {
    try {
      await _store.write(ConfigKeys.firstLaunchDone, value.toString());
    } catch (_) {
      // 标记写失败只影响下次是否重复应用默认值，不阻断启动。
    }
  }

  /// 上次已展示更新说明的版本；没有记录或读取失败时返回 null。
  Future<String?> readChangelogSeenVersion() async {
    try {
      return await _store.read(ConfigKeys.changelogSeenVersion);
    } catch (_) {
      return null;
    }
  }

  /// 记录已展示过更新说明的版本；写入失败静默（下次启动会再展示一次）。
  Future<void> writeChangelogSeenVersion(String version) async {
    try {
      await _store.write(ConfigKeys.changelogSeenVersion, version);
    } catch (_) {
      // 记录失败只影响下次是否重复展示，不阻断启动。
    }
  }
}
