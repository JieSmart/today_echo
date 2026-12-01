/// FeishuSummaryPublisher 测试：完整请求序列、权限映射、概览提取与失败步骤。
library;

import 'package:echo_core/echo_core.dart';
import 'package:echo_summary/src/feishu/feishu_client.dart';
import 'package:echo_summary/src/feishu/feishu_summary_publisher.dart';
import 'package:echo_summary/src/summary_exceptions.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

class MockFeishuClient extends Mock implements FeishuClient {}

void main() {
  late MockFeishuClient client;
  const markdown = '''
# 2026-10-12 总结

今天开了两个会，写了代码。

## 上午
- 参加了例会
''';

  setUp(() {
    client = MockFeishuClient();
    when(() => client.createDocument(title: any(named: 'title'))).thenAnswer((_) async => 'doc123');
    when(
      () => client.createBlocks(
        documentId: any(named: 'documentId'),
        blocks: any(named: 'blocks'),
      ),
    ).thenAnswer((_) async => [{}]);
    when(
      () => client.addPermissionMember(
        token: any(named: 'token'),
        memberType: any(named: 'memberType'),
        memberId: any(named: 'memberId'),
        perm: any(named: 'perm'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => client.sendMessage(
        receiveId: any(named: 'receiveId'),
        receiveIdType: any(named: 'receiveIdType'),
        title: any(named: 'title'),
        overview: any(named: 'overview'),
        documentUrl: any(named: 'documentUrl'),
      ),
    ).thenAnswer((_) async {});
  });

  group('完整流程', () {
    test('按 创建文档 → 写块 → 加权限 → 发消息 顺序执行，返回文档链接', () async {
      final publisher = FeishuSummaryPublisher(
        config: const FeishuConfig(appId: 'a', appSecret: 's', receiveId: 'ou_1'),
        client: client,
      );

      final url = await publisher.publish(title: '今日总结', markdown: markdown);

      expect(url, 'https://feishu.cn/docx/doc123');
      verifyInOrder([
        () => client.createDocument(title: '今日总结'),
        () => client.createBlocks(
          documentId: 'doc123',
          blocks: any(named: 'blocks'),
        ),
        () => client.addPermissionMember(
          token: 'doc123',
          memberType: 'openid',
          memberId: 'ou_1',
          perm: 'edit',
        ),
        () => client.sendMessage(
          receiveId: 'ou_1',
          receiveIdType: 'open_id',
          title: '今日总结',
          overview: '今天开了两个会，写了代码。',
          documentUrl: 'https://feishu.cn/docx/doc123',
        ),
      ]);
    });

    test('写块时把 Markdown 转成了 blocks（含标题与列表）', () async {
      final publisher = FeishuSummaryPublisher(
        config: const FeishuConfig(appId: 'a', appSecret: 's', receiveId: 'ou_1'),
        client: client,
      );
      await publisher.publish(title: '今日总结', markdown: markdown);

      final captured =
          verify(
                () => client.createBlocks(
                  documentId: 'doc123',
                  blocks: captureAny(named: 'blocks'),
                ),
              ).captured.single
              as List<Map<String, dynamic>>;
      expect(captured.map((b) => b['block_type']), containsAll([3, 2, 12]));
    });

    test('chat_id 接收人不加协作者权限', () async {
      final publisher = FeishuSummaryPublisher(
        config: const FeishuConfig(
          appId: 'a',
          appSecret: 's',
          receiveId: 'oc_chat',
          receiveIdType: 'chat_id',
        ),
        client: client,
      );
      await publisher.publish(title: '今日总结', markdown: markdown);

      verifyNever(
        () => client.addPermissionMember(
          token: any(named: 'token'),
          memberType: any(named: 'memberType'),
          memberId: any(named: 'memberId'),
          perm: any(named: 'perm'),
        ),
      );
      final captured = verify(
        () => client.sendMessage(
          receiveId: any(named: 'receiveId'),
          receiveIdType: captureAny(named: 'receiveIdType'),
          title: any(named: 'title'),
          overview: any(named: 'overview'),
          documentUrl: any(named: 'documentUrl'),
        ),
      ).captured;
      expect(captured.single, 'chat_id');
    });

    test('email 接收人映射为 member_type=email', () async {
      final publisher = FeishuSummaryPublisher(
        config: const FeishuConfig(
          appId: 'a',
          appSecret: 's',
          receiveId: 'me@example.com',
          receiveIdType: 'email',
        ),
        client: client,
      );
      await publisher.publish(title: '今日总结', markdown: markdown);

      final captured = verify(
        () => client.addPermissionMember(
          token: any(named: 'token'),
          memberType: captureAny(named: 'memberType'),
          memberId: any(named: 'memberId'),
          perm: any(named: 'perm'),
        ),
      ).captured;
      expect(captured.single, 'email');
    });
  });

  group('失败步骤', () {
    test('创建文档失败时异常带步骤信息', () async {
      when(() => client.createDocument(title: any(named: 'title')))
          .thenThrow(const FeishuApiException(code: 131006, message: '没有权限'));

      final publisher = FeishuSummaryPublisher(
        config: const FeishuConfig(appId: 'a', appSecret: 's', receiveId: 'ou_1'),
        client: client,
      );

      await expectLater(
        publisher.publish(title: '今日总结', markdown: markdown),
        throwsA(isA<FeishuPublishException>().having((e) => e.step, 'step', '创建云文档')),
      );
    });

    test('写块失败时异常带步骤信息', () async {
      when(
        () => client.createBlocks(
          documentId: any(named: 'documentId'),
          blocks: any(named: 'blocks'),
        ),
      ).thenThrow(const FeishuPublishException(step: '写入文档内容（第 1 批，50 块）', message: '太大了'));

      final publisher = FeishuSummaryPublisher(
        config: const FeishuConfig(appId: 'a', appSecret: 's', receiveId: 'ou_1'),
        client: client,
      );

      await expectLater(
        publisher.publish(title: '今日总结', markdown: markdown),
        throwsA(isA<FeishuPublishException>().having((e) => e.step, 'step', contains('写入文档内容'))),
      );
    });

    test('发消息失败时异常带步骤信息，且文档已创建', () async {
      when(
        () => client.sendMessage(
          receiveId: any(named: 'receiveId'),
          receiveIdType: any(named: 'receiveIdType'),
          title: any(named: 'title'),
          overview: any(named: 'overview'),
          documentUrl: any(named: 'documentUrl'),
        ),
      ).thenThrow(const FeishuApiException(code: 230001, message: '接收人不存在'));

      final publisher = FeishuSummaryPublisher(
        config: const FeishuConfig(appId: 'a', appSecret: 's', receiveId: 'ou_1'),
        client: client,
      );

      await expectLater(
        publisher.publish(title: '今日总结', markdown: markdown),
        throwsA(isA<FeishuPublishException>().having((e) => e.step, 'step', '发送总结消息')),
      );
      verify(
        () => client.createBlocks(
          documentId: 'doc123',
          blocks: any(named: 'blocks'),
        ),
      ).called(1);
    });
  });

  group('空内容不创建文档', () {
    Future<void> expectRejected(String markdown) async {
      final publisher = FeishuSummaryPublisher(
        config: const FeishuConfig(appId: 'a', appSecret: 's', receiveId: 'ou_1'),
        client: client,
      );
      await expectLater(
        publisher.publish(title: '今日总结', markdown: markdown),
        throwsA(
          isA<FeishuPublishException>()
              .having((e) => e.step, 'step', '转换 Markdown')
              .having((e) => e.message, 'message', contains('未创建飞书文档')),
        ),
      );
      verifyNever(() => client.createDocument(title: any(named: 'title')));
      verifyNever(
        () => client.createBlocks(
          documentId: any(named: 'documentId'),
          blocks: any(named: 'blocks'),
        ),
      );
      verifyNever(
        () => client.sendMessage(
          receiveId: any(named: 'receiveId'),
          receiveIdType: any(named: 'receiveIdType'),
          title: any(named: 'title'),
          overview: any(named: 'overview'),
          documentUrl: any(named: 'documentUrl'),
        ),
      );
    }

    test('空字符串：拒绝推送，不创建空文档', () async {
      await expectRejected('');
    });

    test('全空白：拒绝推送，不创建空文档', () async {
      await expectRejected('  \n\t  \n');
    });

    test('只有标题、没有正文：拒绝推送，不创建只有标题的文档', () async {
      await expectRejected('# 2026-10-12 总结\n\n## 上午\n');
    });
  });

  group('概览提取（决定 IM 消息内容）', () {
    Future<String> overviewOf(String markdown) async {
      const config = FeishuConfig(appId: 'a', appSecret: 's', receiveId: 'ou_1');
      final publisher = FeishuSummaryPublisher(config: config, client: client);
      await publisher.publish(title: 't', markdown: markdown);
      final captured = verify(
        () => client.sendMessage(
          receiveId: any(named: 'receiveId'),
          receiveIdType: any(named: 'receiveIdType'),
          title: any(named: 'title'),
          overview: captureAny(named: 'overview'),
          documentUrl: any(named: 'documentUrl'),
        ),
      ).captured;
      return captured.single as String;
    }

    test('全文只有标题与列表项时概览回落为第一个列表项（含 - 前缀）', () async {
      const md = '# 总结\n\n- 开了例会\n- 写了代码\n';
      expect(await overviewOf(md), '- 开了例会');
    });

    test('超长正文截断到 100 字符并加省略号', () async {
      final md = '${'字' * 150}\n';
      final overview = await overviewOf(md);
      expect(overview.length, 101);
      expect(overview.endsWith('…'), isTrue);
    });
  });
}
