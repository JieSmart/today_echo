/// `SettingsRepository` 的 drift 实现：单行 JSON 存储的应用设置。
library;

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:echo_core/echo_core.dart';

import '../db/echo_database.dart';

/// 应用设置仓储。settings 表恒为单行（id = 1）。
class DriftSettingsRepository implements SettingsRepository {
  /// 绑定数据库实例。
  DriftSettingsRepository(this._db);

  final EchoDatabase _db;

  static const int _singleRowId = 1;

  /// 设置 JSON 中各字段的期望类型。用于整体回落默认值：只要有一个已知
  /// 字段类型不对，就当作整份设置损坏，而不是逐字段静默混用新旧值。
  static const Set<String> _intFields = {
    'silenceTimeoutMinutes',
    'rawRetentionDays',
    'denoisedRetentionDays',
    'trashRetentionDays',
    'minFreeSpaceMb',
  };
  static const Set<String> _boolFields = {
    'asrRemoteEnabled',
    'feishuEnabled',
    'processOnlyWhenCharging',
    'streakReminderEnabled',
    'launchAtStartup',
    'followSystemLocale',
    'onboardingDone',
  };
  static const Set<String> _stringFields = {
    'llmBaseUrl',
    'llmModel',
    'asrBaseUrl',
    'liveAsrSource',
    'feishuAppId',
    'feishuReceiveId',
    'feishuReceiveIdType',
    'languageTag',
    'themeVariant',
    'inputDeviceId',
    'inputDeviceLabel',
  };

  AppSettings _parse(SettingsRow? row) {
    if (row == null) {
      return const AppSettings();
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(row.payload);
    } on FormatException catch (error, stackTrace) {
      echoLogError('数据', '设置 JSON 解析失败，回落默认设置', error, stackTrace);
      return const AppSettings();
    }
    if (decoded is! Map<String, Object?>) {
      EchoLog.warning('数据', '设置 JSON 不是对象（${decoded.runtimeType}），回落默认设置');
      return const AppSettings();
    }
    final badField = _firstInvalidField(decoded);
    if (badField != null) {
      EchoLog.warning('数据', '设置字段 $badField 类型不符，回落默认设置');
      return const AppSettings();
    }
    try {
      return AppSettings.fromJson(decoded);
    } catch (error, stackTrace) {
      // 理论上上面的类型校验已覆盖；保留兜底，避免未来新增字段时崩启动。
      echoLogError('数据', '设置反序列化失败，回落默认设置', error, stackTrace);
      return const AppSettings();
    }
  }

  /// 返回第一个类型不符的已知字段名；全部合法时返回 null。
  ///
  /// 未知字段不校验，保证旧版本读新版本写入的设置时仍能启动。
  static String? _firstInvalidField(Map<String, Object?> json) {
    for (final entry in json.entries) {
      final value = entry.value;
      final valid = switch (entry.key) {
        final key when _intFields.contains(key) => value is int,
        final key when _boolFields.contains(key) => value is bool,
        final key when _stringFields.contains(key) => value is String,
        'glossary' => value is List && value.every((item) => item is String),
        _ => true,
      };
      if (!valid) {
        return entry.key;
      }
    }
    return null;
  }

  @override
  Future<AppSettings> load() async {
    final query = _db.select<$SettingsTable, SettingsRow>(_db.settings)
      ..where((t) => t.id.equals(_singleRowId));
    final row = await query.getSingleOrNull();
    final settings = _parse(row);
    EchoLog.debug(
      '数据',
      '设置已加载（${row == null ? '无记录，使用默认值' : '已读取'}，'
          '静音 ${settings.silenceTimeoutMinutes} 分钟，术语 ${settings.glossary.length} 条）',
    );
    return settings;
  }

  @override
  Future<void> save(AppSettings settings) async {
    try {
      await _db
          .into<$SettingsTable, SettingsRow>(_db.settings)
          .insertOnConflictUpdate(
            SettingsCompanion.insert(
              id: Value(_singleRowId),
              payload: jsonEncode(settings.toJson()),
            ),
          );
      EchoLog.debug('数据', '设置已保存（术语 ${settings.glossary.length} 条）');
    } catch (error, stackTrace) {
      EchoLog.error('数据', '设置保存失败', error, stackTrace);
      rethrow;
    }
  }

  @override
  Stream<AppSettings> watch() {
    final query = _db.select<$SettingsTable, SettingsRow>(_db.settings)
      ..where((t) => t.id.equals(_singleRowId));
    return query.watchSingleOrNull().map(_parse);
  }
}
