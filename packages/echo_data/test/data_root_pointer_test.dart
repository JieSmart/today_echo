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
  });
}
