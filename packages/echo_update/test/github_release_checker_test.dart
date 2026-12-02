import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' as dio;
import 'package:echo_core/echo_core.dart';
import 'package:echo_update/echo_update.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _releasesUri = 'https://api.github.com/repos/JieSmart/today_echo/releases?per_page=20';

GitHubReleaseChecker _checker(MockClient client) {
  final d = dio.Dio(dio.BaseOptions(validateStatus: (_) => true));
  d.httpClientAdapter = _DioHttpClient(client);
  return GitHubReleaseChecker(dio: d, releasesUri: Uri.parse(_releasesUri));
}

Map<String, Object?> _asset(String name, {int size = 100}) => {
  'name': name,
  'browser_download_url': 'https://example.com/$name',
  'size': size,
};

Map<String, Object?> _release(
  String tag, {
  bool draft = false,
  bool prerelease = false,
  List<Map<String, Object?>>? assets,
  String body = '',
}) => {
  'tag_name': tag,
  'body': body,
  'draft': draft,
  'prerelease': prerelease,
  'published_at': '2026-11-30T00:00:00Z',
  'assets': assets ?? const <Map<String, Object?>>[],
};

Future<UpdateCheckResult> _check(
  List<Map<String, Object?>> releases, {
  String current = '0.4.0-alpha.2',
  UpdatePlatform platform = UpdatePlatform.macOS,
  String? androidAbi,
}) {
  final client = MockClient(
    (_) async =>
        http.Response(jsonEncode(releases), 200, headers: {'content-type': 'application/json'}),
  );
  return _checker(client)
      .check(currentVersion: current, platform: platform, androidAbi: androidAbi);
}

void main() {
  group('版本选择', () {
    test('稳定版用户忽略 prerelease，选最高稳定版', () async {
      final result = await _check([
        _release('v0.5.0', assets: [_asset('today_echo-0.5.0-macos.dmg')]),
        _release('v0.5.1', assets: [_asset('today_echo-0.5.1-macos.dmg')]),
        _release(
          'v0.6.0-beta.1',
          prerelease: true,
          assets: [_asset('today_echo-0.6.0-beta.1-macos.dmg')],
        ),
      ], current: '0.5.0');
      expect(result.availability, UpdateAvailability.available);
      expect(result.latest?.version, '0.5.1');
      expect(result.asset?.name, 'today_echo-0.5.1-macos.dmg');
    });

    test('预发布用户可以收到 prerelease 更新', () async {
      final result = await _check([
        _release(
          'v0.4.0-alpha.2',
          prerelease: true,
          assets: [_asset('today_echo-0.4.0-alpha.2-macos.dmg')],
        ),
        _release(
          'v0.4.0-alpha.3',
          prerelease: true,
          assets: [_asset('today_echo-0.4.0-alpha.3-macos.dmg')],
        ),
      ]);
      expect(result.availability, UpdateAvailability.available);
      expect(result.latest?.version, '0.4.0-alpha.3');
    });

    test('预发布用户也能收到正式版', () async {
      final result = await _check([
        _release(
          'v0.4.0-alpha.3',
          prerelease: true,
          assets: [_asset('today_echo-0.4.0-alpha.3-macos.dmg')],
        ),
        _release('v0.4.0', assets: [_asset('today_echo-0.4.0-macos.dmg')]),
      ]);
      expect(result.latest?.version, '0.4.0');
    });

    test('无更新返回 upToDate', () async {
      final result = await _check([
        _release('v0.4.0-alpha.2'),
        _release('v0.4.0-alpha.1', prerelease: true),
      ]);
      expect(result.availability, UpdateAvailability.upToDate);
    });

    test('draft 被忽略', () async {
      final result = await _check([_release('v0.9.0', draft: true), _release('v0.4.0-alpha.2')]);
      expect(result.availability, UpdateAvailability.upToDate);
    });

    test('无法解析的 tag 被跳过', () async {
      final result = await _check([_release('v0.4.0-alpha.2'), _release('nightly')]);
      expect(result.availability, UpdateAvailability.upToDate);
    });
  });

  group('asset 匹配', () {
    final assets = [
      _asset('today_echo-0.5.0-android-arm64.apk'),
      _asset('today_echo-0.5.0-android-universal.apk'),
      _asset('today_echo-0.5.0-macos.dmg'),
    ];

    test('macOS 选 dmg', () async {
      final result = await _check([
        _release('v0.5.0', assets: assets),
      ], platform: UpdatePlatform.macOS);
      expect(result.asset?.name, 'today_echo-0.5.0-macos.dmg');
    });

    test('Android arm64 设备选 arm64 包', () async {
      final result = await _check(
        [_release('v0.5.0', assets: assets)],
        platform: UpdatePlatform.android,
        androidAbi: 'arm64-v8a',
      );
      expect(result.asset?.name, 'today_echo-0.5.0-android-arm64.apk');
    });

    test('Android 非 arm64 设备选 universal 包', () async {
      final result = await _check(
        [_release('v0.5.0', assets: assets)],
        platform: UpdatePlatform.android,
        androidAbi: 'x86_64',
      );
      expect(result.asset?.name, 'today_echo-0.5.0-android-universal.apk');
    });

    test('arm64 设备缺 arm64 包时回落 universal', () async {
      final result = await _check(
        [
          _release('v0.5.0', assets: [_asset('today_echo-0.5.0-android-universal.apk')]),
        ],
        platform: UpdatePlatform.android,
        androidAbi: 'arm64-v8a',
      );
      expect(result.asset?.name, 'today_echo-0.5.0-android-universal.apk');
    });

    test('缺当前平台资产抛 UpdateException', () async {
      expect(
        () => _check([
          _release('v0.5.0', assets: [_asset('today_echo-0.5.0-android-universal.apk')]),
        ], platform: UpdatePlatform.macOS),
        throwsA(isA<UpdateException>()),
      );
    });
  });

  group('HTTP', () {
    test('请求 URL 与 GitHub 约定头', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response('[]', 200, headers: {'content-type': 'application/json'});
      });
      await _checker(client).check(currentVersion: '0.4.0-alpha.2', platform: UpdatePlatform.macOS);
      expect(captured.url.toString(), _releasesUri);
      expect(captured.headers['Accept'], 'application/vnd.github+json');
      expect(captured.headers['X-GitHub-Api-Version'], '2022-11-28');
      expect(captured.headers['User-Agent'], 'today_echo/0.4.0-alpha.2');
    });

    test('403 且限流耗尽映射为可读错误', () async {
      final client = MockClient(
        (_) async => http.Response(
          '{"message":"rate limit"}',
          403,
          headers: {'content-type': 'application/json', 'x-ratelimit-remaining': '0'},
        ),
      );
      expect(
        () =>
            _checker(client).check(currentVersion: '0.4.0-alpha.2', platform: UpdatePlatform.macOS),
        throwsA(isA<UpdateException>().having((e) => e.statusCode, 'statusCode', 403)),
      );
    });

    test('404 映射为仓库不存在', () async {
      final client = MockClient((_) async => http.Response('{}', 404));
      expect(
        () =>
            _checker(client).check(currentVersion: '0.4.0-alpha.2', platform: UpdatePlatform.macOS),
        throwsA(isA<UpdateException>().having((e) => e.message, 'message', contains('404'))),
      );
    });

    test('连接失败映射为网络错误', () async {
      final client = MockClient((_) async => throw http.ClientException('Connection refused'));
      expect(
        () =>
            _checker(client).check(currentVersion: '0.4.0-alpha.2', platform: UpdatePlatform.macOS),
        throwsA(isA<UpdateException>().having((e) => e.message, 'message', contains('无法连接'))),
      );
    });

    test('非列表响应抛 UpdateException', () async {
      final client = MockClient(
        (_) async =>
            http.Response('<html>oops</html>', 200, headers: {'content-type': 'text/html'}),
      );
      expect(
        () =>
            _checker(client).check(currentVersion: '0.4.0-alpha.2', platform: UpdatePlatform.macOS),
        throwsA(isA<UpdateException>()),
      );
    });
  });

  group('按版本取单条 release', () {
    test('按 tag 请求成功，notes 与版本解析正确', () async {
      late http.Request captured;
      const notes = '### 本次更新\n\n#### 新增\n- 版本更新说明弹窗';
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode(
            _release(
              'v0.4.0-alpha.4',
              prerelease: true,
              body: notes,
              assets: [_asset('today_echo-0.4.0-alpha.4-macos.dmg')],
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final release = await _checker(client).releaseForVersion('0.4.0-alpha.4');

      expect(
        captured.url.toString(),
        'https://api.github.com/repos/JieSmart/today_echo/releases/tags/v0.4.0-alpha.4',
      );
      expect(captured.headers['Accept'], 'application/vnd.github+json');
      expect(captured.headers['X-GitHub-Api-Version'], '2022-11-28');
      expect(captured.headers['User-Agent'], 'today_echo/0.4.0-alpha.4');
      expect(release, isNotNull);
      expect(release!.tagName, 'v0.4.0-alpha.4');
      expect(release.version, '0.4.0-alpha.4');
      expect(release.notes, notes);
      expect(release.prerelease, isTrue);
      expect(release.assets.single.name, 'today_echo-0.4.0-alpha.4-macos.dmg');
    });

    test('版本已带 v 前缀时原样使用', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode(_release('v0.4.0')),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final release = await _checker(client).releaseForVersion('v0.4.0');

      expect(
        captured.url.toString(),
        'https://api.github.com/repos/JieSmart/today_echo/releases/tags/v0.4.0',
      );
      expect(release?.version, '0.4.0');
    });

    test('404 返回 null（该版本没有发布记录）', () async {
      final client = MockClient((_) async => http.Response('{"message":"Not Found"}', 404));
      expect(await _checker(client).releaseForVersion('0.4.0-alpha.4'), isNull);
    });

    test('500 抛 UpdateException', () async {
      final client = MockClient((_) async => http.Response('{"message":"boom"}', 500));
      expect(
        () => _checker(client).releaseForVersion('0.4.0-alpha.4'),
        throwsA(isA<UpdateException>().having((e) => e.statusCode, 'statusCode', 500)),
      );
    });
  });
}

/// 把 http.Client 适配成 dio 的 HttpClientAdapter（与 echo_summary 测试同款）。
final class _DioHttpClient implements dio.HttpClientAdapter {
  _DioHttpClient(this._inner);

  final http.Client _inner;

  @override
  void close({bool force = false}) => _inner.close();

  @override
  Future<dio.ResponseBody> fetch(
    dio.RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final request = http.Request(options.method, options.uri);
    options.headers.forEach(
      (String name, dynamic value) => request.headers[name] = value.toString(),
    );
    if (requestStream != null) {
      final bytes = await requestStream.fold<BytesBuilder>(
        BytesBuilder(),
        (builder, chunk) => builder..add(chunk),
      );
      request.bodyBytes = bytes.takeBytes();
    }
    final response = await _inner.send(request);
    final body = await response.stream.fold<BytesBuilder>(
      BytesBuilder(),
      (builder, chunk) => builder..add(chunk),
    );
    return dio.ResponseBody.fromBytes(
      body.takeBytes(),
      response.statusCode,
      headers: {
        for (final entry in response.headers.entries) entry.key: [entry.value],
      },
    );
  }
}
