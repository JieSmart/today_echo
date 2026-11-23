/// LLM 供应商域模型的单元测试：JSON 往返、fromJson 容错（缺字段/坏枚举/空串）、
/// copyWith 与 providerById。
library;

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

void main() {
  group('LlmProtocol', () {
    test('fromName：已知值解析，未知/空/null 回落 anthropic', () {
      expect(LlmProtocol.fromName('anthropic'), LlmProtocol.anthropic);
      expect(LlmProtocol.fromName('openaiCompatible'), LlmProtocol.openaiCompatible);
      expect(LlmProtocol.fromName('grpc'), LlmProtocol.anthropic);
      expect(LlmProtocol.fromName(''), LlmProtocol.anthropic);
      expect(LlmProtocol.fromName(null), LlmProtocol.anthropic);
    });
  });

  group('LlmModelEntry', () {
    test('JSON 往返保持一致', () {
      const e = LlmModelEntry(
        id: 'glm-4.7',
        displayName: 'GLM 4.7',
        contextLength: 128000,
        reasoningNote: '思考型，建议 maxTokens 给足',
      );
      final back = LlmModelEntry.fromJson(e.toJson());
      expect(back, e);
      expect(back.toJson(), e.toJson());
    });

    test('缺字段回落默认值（id 必填语义由 UI 层把关，模型层回落空串）', () {
      final e = LlmModelEntry.fromJson({});
      expect(e.id, '');
      expect(e.displayName, '');
      expect(e.contextLength, isNull);
      expect(e.reasoningNote, isNull);
    });

    test('类型不符的字段回落默认值', () {
      final e = LlmModelEntry.fromJson({
        'id': 42,
        'displayName': true,
        'contextLength': '128k',
        'reasoningNote': [],
      });
      expect(e.id, '');
      expect(e.displayName, '');
      expect(e.contextLength, isNull);
      expect(e.reasoningNote, isNull);
    });

    test('copyWith 只改指定字段', () {
      const e = LlmModelEntry(id: 'a', displayName: 'A', contextLength: 1000);
      final e2 = e.copyWith(displayName: 'B');
      expect(e2.id, 'a');
      expect(e2.displayName, 'B');
      expect(e2.contextLength, 1000);
      expect(e2.reasoningNote, isNull);
    });
  });

  group('LlmProviderConfig', () {
    test('JSON 往返保持一致（含模型列表）', () {
      const p = LlmProviderConfig(
        id: 'p1',
        name: '自建网关',
        protocol: LlmProtocol.openaiCompatible,
        baseUrl: 'https://gw.example.com/v1',
        apiKey: 'sk-test',
        models: [LlmModelEntry(id: 'm1', displayName: 'M1')],
        enabled: false,
      );
      final back = LlmProviderConfig.fromJson(p.toJson());
      expect(back, p);
      expect(back.toJson(), p.toJson());
    });

    test('缺字段回落默认值：anthropic 协议、enabled 为 true', () {
      final p = LlmProviderConfig.fromJson({'id': 'p1'});
      expect(p.id, 'p1');
      expect(p.name, '');
      expect(p.protocol, LlmProtocol.anthropic);
      expect(p.baseUrl, '');
      expect(p.apiKey, '');
      expect(p.models, isEmpty);
      expect(p.enabled, isTrue);
    });

    test('坏枚举值回落 anthropic，models 里的非 map 条目被剔除', () {
      final p = LlmProviderConfig.fromJson({
        'id': 'p1',
        'protocol': 'websocket',
        'models': [
          {'id': 'm1'},
          'garbage',
        ],
      });
      expect(p.protocol, LlmProtocol.anthropic);
      expect(p.models, hasLength(1));
      expect(p.models.single.id, 'm1');
    });

    test('models 里缺 id 的条目保留（id 为空串，剔除策略由上层校验决定）', () {
      final p = LlmProviderConfig.fromJson({
        'id': 'p1',
        'models': [
          {'displayName': 'no-id'},
        ],
      });
      expect(p.models, hasLength(1));
      expect(p.models.single.id, '');
      expect(p.models.single.displayName, 'no-id');
    });

    test('copyWith 只改指定字段', () {
      const p = LlmProviderConfig(id: 'p1', apiKey: 'k1');
      final p2 = p.copyWith(baseUrl: 'https://x/v1', enabled: false);
      expect(p2.id, 'p1');
      expect(p2.apiKey, 'k1');
      expect(p2.baseUrl, 'https://x/v1');
      expect(p2.enabled, isFalse);
      expect(p2.protocol, LlmProtocol.anthropic);
    });

    test('toString 打码 apiKey', () {
      const p = LlmProviderConfig(id: 'p1', apiKey: 'sk-very-secret');
      expect(p.toString(), isNot(contains('sk-very-secret')));
      expect(p.toString(), contains('***'));
    });
  });

  group('LlmAssignments', () {
    test('默认全空（未指派），JSON 往返保持一致', () {
      const a = LlmAssignments();
      expect(a.summaryProviderId, '');
      expect(a.summaryModelId, '');
      expect(a.judgeProviderId, '');
      expect(a.judgeModelId, '');

      final back = LlmAssignments.fromJson(a.toJson());
      expect(back, a);

      const assigned = LlmAssignments(
        summaryProviderId: 'p1',
        summaryModelId: 'm1',
        judgeProviderId: 'p2',
        judgeModelId: 'm2',
      );
      expect(LlmAssignments.fromJson(assigned.toJson()), assigned);
    });

    test('类型不符的字段回落空串', () {
      final a = LlmAssignments.fromJson({'summaryProviderId': 1, 'judgeModelId': null});
      expect(a.summaryProviderId, '');
      expect(a.judgeModelId, '');
    });

    test('copyWith 只改指定字段', () {
      const a = LlmAssignments(summaryProviderId: 'p1');
      final a2 = a.copyWith(summaryModelId: 'm1');
      expect(a2.summaryProviderId, 'p1');
      expect(a2.summaryModelId, 'm1');
      expect(a2.judgeProviderId, '');
    });
  });

  group('LlmConfigFile', () {
    test('JSON 往返保持一致（含嵌套供应商与指派）', () {
      const f = LlmConfigFile(
        providers: [
          LlmProviderConfig(
            id: 'p1',
            baseUrl: 'https://gw.example.com/v1',
            apiKey: 'sk-test',
            models: [LlmModelEntry(id: 'm1')],
          ),
        ],
        assignments: LlmAssignments(summaryProviderId: 'p1', summaryModelId: 'm1'),
        asrApiKey: 'asr-key',
        feishuAppSecret: 'feishu-secret',
      );
      final back = LlmConfigFile.fromJson(f.toJson());
      expect(back, f);
      expect(back.toJson(), f.toJson());
    });

    test('缺字段回落默认值', () {
      final f = LlmConfigFile.fromJson({});
      expect(f.schemaVersion, 1);
      expect(f.providers, isEmpty);
      expect(f.assignments, const LlmAssignments());
      expect(f.asrApiKey, '');
      expect(f.feishuAppSecret, '');
    });

    test('字段级容错：providers 里混入坏条目被剔除、assignments 类型不符回落', () {
      final f = LlmConfigFile.fromJson({
        'providers': [
          {'id': 'p1'},
          42,
        ],
        'assignments': 'oops',
      });
      expect(f.providers, hasLength(1));
      expect(f.providers.single.id, 'p1');
      expect(f.assignments, const LlmAssignments());
    });

    test('providerById：命中与未命中', () {
      const f = LlmConfigFile(
        providers: [
          LlmProviderConfig(id: 'p1'),
          LlmProviderConfig(id: 'p2'),
        ],
      );
      expect(f.providerById('p2')?.id, 'p2');
      expect(f.providerById('nope'), isNull);
    });

    test('copyWith 只改指定字段', () {
      const f = LlmConfigFile(asrApiKey: 'a');
      final f2 = f.copyWith(feishuAppSecret: 'f');
      expect(f2.asrApiKey, 'a');
      expect(f2.feishuAppSecret, 'f');
      expect(f2.providers, isEmpty);
    });

    test('toString 打码两个密钥字段', () {
      const f = LlmConfigFile(asrApiKey: 'asr-secret', feishuAppSecret: 'feishu-secret');
      final s = f.toString();
      expect(s, isNot(contains('asr-secret')));
      expect(s, isNot(contains('feishu-secret')));
      expect(s, contains('***'));
    });

    test('empty 构造与默认构造等价', () {
      expect(const LlmConfigFile.empty(), const LlmConfigFile());
    });
  });
}
