/// 本地状态测试：监听与首启标记的读写、缺失回落、写失败静默。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/app_local_state.dart';

/// 内存版配置存储（测试用）。
final class FakeConfigStore implements ConfigStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

/// 读写都抛错的配置存储（验证状态落盘失败不影响主流程）。
final class ThrowingConfigStore implements ConfigStore {
  @override
  Future<String?> read(String key) async => throw StateError('磁盘不可写');

  @override
  Future<void> write(String key, String? value) async => throw StateError('磁盘不可写');
}

void main() {
  test('监听标记写入后可读回，落在 ConfigKeys.listening', () async {
    final store = FakeConfigStore();
    final state = AppLocalState(store);
    expect(await state.readListeningFlag(), isFalse);

    await state.writeListeningFlag(true);
    expect(await state.readListeningFlag(), isTrue);
    expect(store.values[ConfigKeys.listening], 'true');

    await state.writeListeningFlag(false);
    expect(await state.readListeningFlag(), isFalse);
    expect(store.values[ConfigKeys.listening], 'false');
  });

  test('首启标记写入后可读回，落在 ConfigKeys.firstLaunchDone', () async {
    final store = FakeConfigStore();
    final state = AppLocalState(store);
    expect(await state.readFirstLaunchDone(), isFalse);

    await state.writeFirstLaunchDone(true);
    expect(await state.readFirstLaunchDone(), isTrue);
    expect(store.values[ConfigKeys.firstLaunchDone], 'true');
  });

  test('更新说明已见版本写入后可读回，落在 ConfigKeys.changelogSeenVersion', () async {
    final store = FakeConfigStore();
    final state = AppLocalState(store);
    expect(await state.readChangelogSeenVersion(), isNull);

    await state.writeChangelogSeenVersion('0.4.0-alpha.4');
    expect(await state.readChangelogSeenVersion(), '0.4.0-alpha.4');
    expect(store.values[ConfigKeys.changelogSeenVersion], '0.4.0-alpha.4');
  });

  test('读取失败时回落 false（不抛异常）', () async {
    final state = AppLocalState(ThrowingConfigStore());
    expect(await state.readListeningFlag(), isFalse);
    expect(await state.readFirstLaunchDone(), isFalse);
    expect(await state.readChangelogSeenVersion(), isNull);
  });

  test('写失败静默（不抛异常）', () async {
    final state = AppLocalState(ThrowingConfigStore());
    await state.writeListeningFlag(true); // 不应抛出
    await state.writeFirstLaunchDone(true); // 不应抛出
    await state.writeChangelogSeenVersion('0.4.0-alpha.4'); // 不应抛出
  });
}
