/// DataRootPointer（数据根指针文件）读写与容错测试。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temp;
  late File pointerFile;
  late DataRootPointer pointer;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('data_root_pointer_test');
    pointerFile = File('${temp.path}/data-root.json');
    pointer = DataRootPointer(pointerFile);
  });

  tearDown(() async {
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  group('read() 容错', () {
    test('文件缺失返回 null', () async {
      expect(await pointer.read(), isNull);
    });

    test('有效指针返回条目', () async {
      final root = Directory('${temp.path}/TodayEcho')..createSync();
      await pointerFile.writeAsString(jsonEncode({'path': root.path, 'bookmark': 'abc='}));

      final entry = await pointer.read();
      expect(entry, isNotNull);
      expect(entry!.path, root.path);
      expect(entry.bookmark, 'abc=');
    });

    test('bookmark 可空', () async {
      final root = Directory('${temp.path}/TodayEcho')..createSync();
      await pointerFile.writeAsString(jsonEncode({'path': root.path}));

      final entry = await pointer.read();
      expect(entry!.bookmark, isNull);
    });

    test('JSON 损坏返回 null，不抛错', () async {
      await pointerFile.writeAsString('{not valid json');
      expect(await pointer.read(), isNull);
    });

    test('path 为空或缺失返回 null', () async {
      await pointerFile.writeAsString(jsonEncode({'path': ''}));
      expect(await pointer.read(), isNull);
      await pointerFile.writeAsString(jsonEncode({'bookmark': 'x'}));
      expect(await pointer.read(), isNull);
    });

    test('结构不是 map（如数组）返回 null', () async {
      await pointerFile.writeAsString(jsonEncode(['a']));
      expect(await pointer.read(), isNull);
    });

    test('指向的目录已不存在返回 null', () async {
      await pointerFile.writeAsString(jsonEncode({'path': '${temp.path}/gone'}));
      expect(await pointer.read(), isNull);
    });
  });

  group('write()', () {
    test('写入后能原样读回', () async {
      final root = Directory('${temp.path}/TodayEcho')..createSync();
      final entry = DataRootPointerEntry(path: root.path, bookmark: 'bm64==');

      await pointer.write(entry);

      final readBack = await pointer.read();
      expect(readBack!.path, entry.path);
      expect(readBack.bookmark, 'bm64==');
    });

    test('父目录不存在时自动创建', () async {
      final nested = DataRootPointer(File('${temp.path}/a/b/data-root.json'));
      await nested.write(DataRootPointerEntry(path: temp.path));
      expect(nested.file.existsSync(), isTrue);
    });

    test('覆盖旧指针：读到最新一次写入', () async {
      final a = Directory('${temp.path}/a')..createSync();
      final b = Directory('${temp.path}/b')..createSync();
      await pointer.write(DataRootPointerEntry(path: a.path));
      await pointer.write(DataRootPointerEntry(path: b.path));
      expect((await pointer.read())!.path, b.path);
    });

    test('原子写：正常写入后无 .tmp 残留', () async {
      final root = Directory('${temp.path}/TodayEcho')..createSync();
      await pointer.write(DataRootPointerEntry(path: root.path));
      expect(File('${pointerFile.path}.tmp').existsSync(), isFalse);
    });

    test('写中途断电（tmp 已写、rename 未发生）→ 主文件不受影响', () async {
      // write() 先写 .tmp 再 rename：rename 前死掉只会留下 tmp，正文件
      // 保持上一次的完整内容，read() 照常读到旧指针。
      final root = Directory('${temp.path}/TodayEcho')..createSync();
      await pointer.write(DataRootPointerEntry(path: root.path)); // 主文件 v1
      await File('${pointerFile.path}.tmp')
          .writeAsString(jsonEncode({'path': root.path, 'bookmark': 'half-written'}));
      final entry = await pointer.read();
      expect(entry!.path, root.path);
      expect(entry.bookmark, isNull); // v1 没有 bookmark，半成品没进来。
    });
  });

  group('read() 更多损坏形态（对抗性）', () {
    test('指针文件位置实际是个目录 → 返回 null 不抛错', () async {
      await Directory(pointerFile.path).create();
      expect(await pointer.read(), isNull);
    });

    test('文件内容是非法 UTF-8 字节 → 返回 null（容错，不阻断启动）', () async {
      // 实证：readAsString 把非法字节解码为替换字符，jsonDecode 抛
      // FormatException 被 read() 捕获归 null。断电截断的多字节路径、
      // 任意二进制垃圾都到不了「启动崩溃」那一步。
      await pointerFile.writeAsBytes(<int>[0xFF, 0xFE, 0xC3, 0x28]);
      expect(await pointer.read(), isNull);
    });

    test('path 指向普通文件（非目录）→ 返回 null', () async {
      final asFile = File('${temp.path}/afile')..writeAsStringSync('x');
      await pointerFile.writeAsString(jsonEncode({'path': asFile.path}));
      expect(await pointer.read(), isNull);
    });

    test('path 指向符号链接（链接到存在的目录）→ 返回条目（existsSync 跟随链接）', () async {
      // 行为固化：用户把自定义数据根换成指向别处的符号链接时，启动会跟随
      // 链接进入目标目录，而不是回退默认位置。
      final real = Directory('${temp.path}/real')..createSync();
      final link = Link('${temp.path}/dir-link');
      await link.create(real.path);
      await pointerFile.writeAsString(jsonEncode({'path': link.path}));
      final entry = await pointer.read();
      expect(entry!.path, link.path);
    });

    test('path 不是字符串（数字）→ 返回 null', () async {
      await pointerFile.writeAsString(jsonEncode({'path': 42}));
      expect(await pointer.read(), isNull);
    });

    test('JSON 带未知字段 → 容忍并解析（前向兼容）', () async {
      final root = Directory('${temp.path}/TodayEcho')..createSync();
      await pointerFile.writeAsString(jsonEncode({'path': root.path, 'extra': 'x', 'version': 2}));
      final entry = await pointer.read();
      expect(entry!.path, root.path);
    });

    test('bookmark 类型不对（数字）→ 归为 null', () async {
      final root = Directory('${temp.path}/TodayEcho')..createSync();
      await pointerFile.writeAsString(jsonEncode({'path': root.path, 'bookmark': 42}));
      expect((await pointer.read())!.bookmark, isNull);
    });
  });
}
