/// LLM 供应商域的数据模型：多供应商（协议/名称/地址/密钥/模型列表）与
/// 「总结 / 判定」对供应商+模型的指派。
///
/// 持久化载体是数据根下 `config/llm.json`（见 echo_data 的
/// `LlmConfigRepository`），本文件只定义纯 Dart 模型与 JSON 编解码。
///
/// 隐私红线：`apiKey` / `asrApiKey` / `feishuAppSecret` 是**明文**，只允许落
/// 在本机数据根目录（应用私有数据目录），绝不入库、绝不外发、绝不进日志
/// （日志按约定对密钥打码）；只有文字在用户点击总结时发给用户自己配置的
/// 大模型接口。
library;

/// 大模型接口协议。
enum LlmProtocol {
  /// Anthropic Messages API（Claude 协议）兼容端点。
  anthropic,

  /// OpenAI 兼容端点（`/chat/completions` 族）。
  openaiCompatible;

  /// 从持久化字符串解析；未知值回落到 [anthropic]（升级/脏数据可读）。
  static LlmProtocol fromName(String? name) {
    for (final protocol in LlmProtocol.values) {
      if (protocol.name == name) {
        return protocol;
      }
    }
    return anthropic;
  }
}

/// 供应商下的一个模型条目。
final class LlmModelEntry {
  const LlmModelEntry({
    required this.id,
    this.displayName = '',
    this.contextLength,
    this.reasoningNote,
  });

  factory LlmModelEntry.fromJson(Map<String, Object?> json) {
    const d = LlmModelEntry(id: '');
    T pick<T>(String key, T fallback) => json[key] is T ? json[key] as T : fallback;
    return LlmModelEntry(
      id: pick('id', d.id),
      displayName: pick('displayName', d.displayName),
      contextLength: pick('contextLength', d.contextLength),
      reasoningNote: pick('reasoningNote', d.reasoningNote),
    );
  }

  /// 发给 API 的 model 值（必填）。
  final String id;

  /// 界面显示名；为空时 UI 显示 [id]。
  final String displayName;

  /// 上下文长度（tokens）；未知为 null。
  final int? contextLength;

  /// 思考强度备注（自由文本）；无备注为 null。
  final String? reasoningNote;

  LlmModelEntry copyWith({
    String? id,
    String? displayName,
    int? contextLength,
    String? reasoningNote,
  }) => LlmModelEntry(
    id: id ?? this.id,
    displayName: displayName ?? this.displayName,
    contextLength: contextLength ?? this.contextLength,
    reasoningNote: reasoningNote ?? this.reasoningNote,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'displayName': displayName,
    'contextLength': contextLength,
    'reasoningNote': reasoningNote,
  };

  @override
  bool operator ==(Object other) =>
      other is LlmModelEntry &&
      other.id == id &&
      other.displayName == displayName &&
      other.contextLength == contextLength &&
      other.reasoningNote == reasoningNote;

  @override
  int get hashCode => Object.hash(id, displayName, contextLength, reasoningNote);

  @override
  String toString() => 'LlmModelEntry(${toJson()})';
}

/// 一个大模型供应商的完整配置。
final class LlmProviderConfig {
  const LlmProviderConfig({
    required this.id,
    this.name = '',
    this.protocol = LlmProtocol.anthropic,
    this.baseUrl = '',
    this.apiKey = '',
    this.models = const [],
    this.enabled = true,
  });

  factory LlmProviderConfig.fromJson(Map<String, Object?> json) {
    const d = LlmProviderConfig(id: '');
    T pick<T>(String key, T fallback) => json[key] is T ? json[key] as T : fallback;
    final models = json['models'];
    return LlmProviderConfig(
      id: pick('id', d.id),
      name: pick('name', d.name),
      protocol: LlmProtocol.fromName(pick<String?>('protocol', null)),
      baseUrl: pick('baseUrl', d.baseUrl),
      apiKey: pick('apiKey', d.apiKey),
      enabled: pick('enabled', d.enabled),
      models: models is List
          ? [
              for (final item in models)
                if (item is Map) LlmModelEntry.fromJson(Map<String, Object?>.from(item)),
            ]
          : d.models,
    );
  }

  /// 唯一标识（uuid，生成一次不变）。
  final String id;

  /// 界面显示名；为空时 UI 显示 baseUrl 的 host。
  final String name;

  /// 接口协议；未知值在 [fromJson] 里回落 [LlmProtocol.anthropic]。
  final LlmProtocol protocol;

  /// 服务根地址（Anthropic 协议需带 `/v1`）；空串 = 未配置。
  final String baseUrl;

  /// API key，**明文**（只落本机数据根的 llm.json，见文件头红线）。
  final String apiKey;

  /// 该供应商的模型列表。
  final List<LlmModelEntry> models;

  /// 是否启用；停用的供应商不参与指派与请求。
  final bool enabled;

  LlmProviderConfig copyWith({
    String? id,
    String? name,
    LlmProtocol? protocol,
    String? baseUrl,
    String? apiKey,
    List<LlmModelEntry>? models,
    bool? enabled,
  }) => LlmProviderConfig(
    id: id ?? this.id,
    name: name ?? this.name,
    protocol: protocol ?? this.protocol,
    baseUrl: baseUrl ?? this.baseUrl,
    apiKey: apiKey ?? this.apiKey,
    models: models ?? this.models,
    enabled: enabled ?? this.enabled,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'protocol': protocol.name,
    'baseUrl': baseUrl,
    'apiKey': apiKey,
    'enabled': enabled,
    'models': [for (final m in models) m.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is LlmProviderConfig &&
      other.id == id &&
      other.name == name &&
      other.protocol == protocol &&
      other.baseUrl == baseUrl &&
      other.apiKey == apiKey &&
      other.enabled == enabled &&
      _listEquals(other.models, models);

  @override
  int get hashCode =>
      Object.hash(id, name, protocol, baseUrl, apiKey, enabled, Object.hashAll(models));

  @override
  String toString() =>
      'LlmProviderConfig(${{'id': id, 'name': name, 'protocol': protocol.name, 'baseUrl': baseUrl, 'apiKey': '***（长度 ${apiKey.length}）', 'enabled': enabled, 'models': models}})';

  static bool _listEquals(List<LlmModelEntry> a, List<LlmModelEntry> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// 「总结 / 判定」对供应商与模型的指派；id 为空串 = 未指派。
final class LlmAssignments {
  const LlmAssignments({
    this.summaryProviderId = '',
    this.summaryModelId = '',
    this.judgeProviderId = '',
    this.judgeModelId = '',
  });

  factory LlmAssignments.fromJson(Map<String, Object?> json) {
    const d = LlmAssignments();
    T pick<T>(String key, T fallback) => json[key] is T ? json[key] as T : fallback;
    return LlmAssignments(
      summaryProviderId: pick('summaryProviderId', d.summaryProviderId),
      summaryModelId: pick('summaryModelId', d.summaryModelId),
      judgeProviderId: pick('judgeProviderId', d.judgeProviderId),
      judgeModelId: pick('judgeModelId', d.judgeModelId),
    );
  }

  /// 日总结使用的供应商 id；空串 = 未指派。
  final String summaryProviderId;

  /// 日总结使用的模型 id（对应某 [LlmModelEntry.id]）。
  final String summaryModelId;

  /// 任务意义判定使用的供应商 id；空串 = 未指派。
  final String judgeProviderId;

  /// 任务意义判定使用的模型 id。
  final String judgeModelId;

  LlmAssignments copyWith({
    String? summaryProviderId,
    String? summaryModelId,
    String? judgeProviderId,
    String? judgeModelId,
  }) => LlmAssignments(
    summaryProviderId: summaryProviderId ?? this.summaryProviderId,
    summaryModelId: summaryModelId ?? this.summaryModelId,
    judgeProviderId: judgeProviderId ?? this.judgeProviderId,
    judgeModelId: judgeModelId ?? this.judgeModelId,
  );

  Map<String, Object?> toJson() => {
    'summaryProviderId': summaryProviderId,
    'summaryModelId': summaryModelId,
    'judgeProviderId': judgeProviderId,
    'judgeModelId': judgeModelId,
  };

  @override
  bool operator ==(Object other) =>
      other is LlmAssignments &&
      other.summaryProviderId == summaryProviderId &&
      other.summaryModelId == summaryModelId &&
      other.judgeProviderId == judgeProviderId &&
      other.judgeModelId == judgeModelId;

  @override
  int get hashCode => Object.hash(summaryProviderId, summaryModelId, judgeProviderId, judgeModelId);

  @override
  String toString() => 'LlmAssignments(${toJson()})';
}

/// `config/llm.json` 的顶层结构：供应商列表 + 指派 + 从 SQLite 迁来的旧密钥。
final class LlmConfigFile {
  const LlmConfigFile({
    this.schemaVersion = 1,
    this.providers = const [],
    this.assignments = const LlmAssignments(),
    this.asrApiKey = '',
    this.feishuAppSecret = '',
  });

  /// 整个文件损坏时的空配置（调用方回落用，不抛异常不阻断启动）。
  const LlmConfigFile.empty()
    : schemaVersion = 1,
      providers = const [],
      assignments = const LlmAssignments(),
      asrApiKey = '',
      feishuAppSecret = '';

  factory LlmConfigFile.fromJson(Map<String, Object?> json) {
    const d = LlmConfigFile();
    T pick<T>(String key, T fallback) => json[key] is T ? json[key] as T : fallback;
    final providers = json['providers'];
    final assignments = json['assignments'];
    return LlmConfigFile(
      schemaVersion: pick('schemaVersion', d.schemaVersion),
      providers: providers is List
          ? [
              for (final item in providers)
                if (item is Map) LlmProviderConfig.fromJson(Map<String, Object?>.from(item)),
            ]
          : d.providers,
      assignments: assignments is Map
          ? LlmAssignments.fromJson(Map<String, Object?>.from(assignments))
          : d.assignments,
      asrApiKey: pick('asrApiKey', d.asrApiKey),
      feishuAppSecret: pick('feishuAppSecret', d.feishuAppSecret),
    );
  }

  /// 文件结构版本；当前恒为 1。
  final int schemaVersion;

  /// 全部供应商配置。
  final List<LlmProviderConfig> providers;

  /// 总结 / 判定的供应商与模型指派。
  final LlmAssignments assignments;

  /// 远程 ASR 的可选鉴权 key（明文，从 SQLite 迁来；红线同文件头）。
  final String asrApiKey;

  /// 飞书应用密钥（明文，从 SQLite 迁来；红线同文件头）。
  final String feishuAppSecret;

  /// 按 id 查供应商；不存在返回 null。
  LlmProviderConfig? providerById(String id) {
    for (final provider in providers) {
      if (provider.id == id) {
        return provider;
      }
    }
    return null;
  }

  LlmConfigFile copyWith({
    int? schemaVersion,
    List<LlmProviderConfig>? providers,
    LlmAssignments? assignments,
    String? asrApiKey,
    String? feishuAppSecret,
  }) => LlmConfigFile(
    schemaVersion: schemaVersion ?? this.schemaVersion,
    providers: providers ?? this.providers,
    assignments: assignments ?? this.assignments,
    asrApiKey: asrApiKey ?? this.asrApiKey,
    feishuAppSecret: feishuAppSecret ?? this.feishuAppSecret,
  );

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'providers': [for (final p in providers) p.toJson()],
    'assignments': assignments.toJson(),
    'asrApiKey': asrApiKey,
    'feishuAppSecret': feishuAppSecret,
  };

  @override
  bool operator ==(Object other) =>
      other is LlmConfigFile &&
      other.schemaVersion == schemaVersion &&
      other.asrApiKey == asrApiKey &&
      other.feishuAppSecret == feishuAppSecret &&
      _listEquals(other.providers, providers) &&
      other.assignments == assignments;

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    Object.hashAll(providers),
    assignments,
    asrApiKey,
    feishuAppSecret,
  );

  @override
  String toString() =>
      'LlmConfigFile(${{
        'schemaVersion': schemaVersion,
        'providers': [for (final p in providers) p.toString()],
        'assignments': assignments,
        'asrApiKey': asrApiKey.isEmpty ? '' : '***（长度 ${asrApiKey.length}）',
        'feishuAppSecret': feishuAppSecret.isEmpty ? '' : '***（长度 ${feishuAppSecret.length}）',
      }})';

  static bool _listEquals(List<LlmProviderConfig> a, List<LlmProviderConfig> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
