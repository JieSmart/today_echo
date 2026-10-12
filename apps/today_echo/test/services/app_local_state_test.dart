/// 本地状态测试：监听标记的读写、损坏文件回落、写失败静默。
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/app_local_state.dart';

void main() {
  test('写入后可读回', () async {
    final io = InMemoryIoFactory();
    final state = AppLocalState('/data/state.json', ioFactory: io);
    expect(await state.readListeningFlag(), isFalse);
    await state.writeListeningFlag(true);
    expect(await state.readListeningFlag(), isTrue);
    await state.writeListeningFlag(false);
    expect(await state.readListeningFlag(), isFalse);
  });

  test('文件不存在 / 内容损坏时回落 false', () async {
    final io = InMemoryIoFactory();
    final state = AppLocalState('/data/state.json', ioFactory: io);
    io.files['/data/state.json'] = 'not json at all';
    expect(await state.readListeningFlag(), isFalse);
  });

  test('写失败静默（不抛异常）', () async {
    final state = AppLocalState('/data/state.json'); // 真实文件工厂 + 不可写路径
    await state.writeListeningFlag(true); // 不应抛出
  });
}
