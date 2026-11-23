// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'echo_database.dart';

// ignore_for_file: type=lint
class $RecordingsTable extends Recordings with TableInfo<$RecordingsTable, RecordingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMsMeta = const VerificationMeta('startedAtMs');
  @override
  late final GeneratedColumn<int> startedAtMs = GeneratedColumn<int>(
    'started_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta('durationMs');
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rawPathMeta = const VerificationMeta('rawPath');
  @override
  late final GeneratedColumn<String> rawPath = GeneratedColumn<String>(
    'raw_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _denoisedPathMeta = const VerificationMeta('denoisedPath');
  @override
  late final GeneratedColumn<String> denoisedPath = GeneratedColumn<String>(
    'denoised_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ProcessingStatus, int> status = GeneratedColumn<int>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  ).withConverter<ProcessingStatus>($RecordingsTable.$converterstatus);
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
    'error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<TriageStatus, int> triage = GeneratedColumn<int>(
    'triage',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: Constant(TriageStatus.processing.index),
  ).withConverter<TriageStatus>($RecordingsTable.$convertertriage);
  static const VerificationMeta _triageNoteMeta = const VerificationMeta('triageNote');
  @override
  late final GeneratedColumn<String> triageNote = GeneratedColumn<String>(
    'triage_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trashedAtMsMeta = const VerificationMeta('trashedAtMs');
  @override
  late final GeneratedColumn<int> trashedAtMs = GeneratedColumn<int>(
    'trashed_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trashRetentionDaysMeta = const VerificationMeta(
    'trashRetentionDays',
  );
  @override
  late final GeneratedColumn<int> trashRetentionDays = GeneratedColumn<int>(
    'trash_retention_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    startedAtMs,
    durationMs,
    rawPath,
    denoisedPath,
    status,
    error,
    triage,
    triageNote,
    trashedAtMs,
    trashRetentionDays,
    title,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recordings';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('started_at_ms')) {
      context.handle(
        _startedAtMsMeta,
        startedAtMs.isAcceptableOrUnknown(data['started_at_ms']!, _startedAtMsMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMsMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('raw_path')) {
      context.handle(_rawPathMeta, rawPath.isAcceptableOrUnknown(data['raw_path']!, _rawPathMeta));
    } else if (isInserting) {
      context.missing(_rawPathMeta);
    }
    if (data.containsKey('denoised_path')) {
      context.handle(
        _denoisedPathMeta,
        denoisedPath.isAcceptableOrUnknown(data['denoised_path']!, _denoisedPathMeta),
      );
    }
    if (data.containsKey('error')) {
      context.handle(_errorMeta, error.isAcceptableOrUnknown(data['error']!, _errorMeta));
    }
    if (data.containsKey('triage_note')) {
      context.handle(
        _triageNoteMeta,
        triageNote.isAcceptableOrUnknown(data['triage_note']!, _triageNoteMeta),
      );
    }
    if (data.containsKey('trashed_at_ms')) {
      context.handle(
        _trashedAtMsMeta,
        trashedAtMs.isAcceptableOrUnknown(data['trashed_at_ms']!, _trashedAtMsMeta),
      );
    }
    if (data.containsKey('trash_retention_days')) {
      context.handle(
        _trashRetentionDaysMeta,
        trashRetentionDays.isAcceptableOrUnknown(
          data['trash_retention_days']!,
          _trashRetentionDaysMeta,
        ),
      );
    }
    if (data.containsKey('title')) {
      context.handle(_titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecordingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordingRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      startedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}started_at_ms'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      rawPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_path'],
      )!,
      denoisedPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}denoised_path'],
      ),
      status: $RecordingsTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}status'])!,
      ),
      error: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error'],
      ),
      triage: $RecordingsTable.$convertertriage.fromSql(
        attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}triage'])!,
      ),
      triageNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}triage_note'],
      ),
      trashedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}trashed_at_ms'],
      ),
      trashRetentionDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}trash_retention_days'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
    );
  }

  @override
  $RecordingsTable createAlias(String alias) {
    return $RecordingsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ProcessingStatus, int, int> $converterstatus =
      const EnumIndexConverter<ProcessingStatus>(ProcessingStatus.values);
  static JsonTypeConverter2<TriageStatus, int, int> $convertertriage =
      const EnumIndexConverter<TriageStatus>(TriageStatus.values);
}

class RecordingRow extends DataClass implements Insertable<RecordingRow> {
  /// 由开始时间生成的唯一 id（如 `20261012-093015-123`）。
  final String id;

  /// 第一帧（含预录）的墙钟时间，Unix 毫秒。
  final int startedAtMs;

  /// 实际写入的音频时长，毫秒。
  final int durationMs;

  /// 原始录音 WAV 的绝对路径。
  final String rawPath;

  /// 降噪版 WAV 的绝对路径；未生成时为 null。
  final String? denoisedPath;

  /// 后处理状态（recorded / denoised / completed / failed）。
  final ProcessingStatus status;

  /// 失败原因；仅 [ProcessingStatus.failed] 时非空。
  final String? error;

  /// 任务意义三分类（processing / pending / confirmed / rejected）。
  /// v2 起新增；旧行迁移时按 status 推导初值。
  final TriageStatus triage;

  /// 三分类附注（如「判定请求失败，自动重试中」）。
  final String? triageNote;

  /// 进入「最近删除」的时刻（Unix 毫秒）；仅 rejected 时非空。
  final int? trashedAtMs;

  /// 「最近删除」保留天数；仅 rejected 时非空。
  final int? trashRetentionDays;

  /// 片段标题（判定时生成的一句话概括）。
  final String? title;
  const RecordingRow({
    required this.id,
    required this.startedAtMs,
    required this.durationMs,
    required this.rawPath,
    this.denoisedPath,
    required this.status,
    this.error,
    required this.triage,
    this.triageNote,
    this.trashedAtMs,
    this.trashRetentionDays,
    this.title,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['started_at_ms'] = Variable<int>(startedAtMs);
    map['duration_ms'] = Variable<int>(durationMs);
    map['raw_path'] = Variable<String>(rawPath);
    if (!nullToAbsent || denoisedPath != null) {
      map['denoised_path'] = Variable<String>(denoisedPath);
    }
    {
      map['status'] = Variable<int>($RecordingsTable.$converterstatus.toSql(status));
    }
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    {
      map['triage'] = Variable<int>($RecordingsTable.$convertertriage.toSql(triage));
    }
    if (!nullToAbsent || triageNote != null) {
      map['triage_note'] = Variable<String>(triageNote);
    }
    if (!nullToAbsent || trashedAtMs != null) {
      map['trashed_at_ms'] = Variable<int>(trashedAtMs);
    }
    if (!nullToAbsent || trashRetentionDays != null) {
      map['trash_retention_days'] = Variable<int>(trashRetentionDays);
    }
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    return map;
  }

  RecordingsCompanion toCompanion(bool nullToAbsent) {
    return RecordingsCompanion(
      id: Value(id),
      startedAtMs: Value(startedAtMs),
      durationMs: Value(durationMs),
      rawPath: Value(rawPath),
      denoisedPath: denoisedPath == null && nullToAbsent
          ? const Value.absent()
          : Value(denoisedPath),
      status: Value(status),
      error: error == null && nullToAbsent ? const Value.absent() : Value(error),
      triage: Value(triage),
      triageNote: triageNote == null && nullToAbsent ? const Value.absent() : Value(triageNote),
      trashedAtMs: trashedAtMs == null && nullToAbsent ? const Value.absent() : Value(trashedAtMs),
      trashRetentionDays: trashRetentionDays == null && nullToAbsent
          ? const Value.absent()
          : Value(trashRetentionDays),
      title: title == null && nullToAbsent ? const Value.absent() : Value(title),
    );
  }

  factory RecordingRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordingRow(
      id: serializer.fromJson<String>(json['id']),
      startedAtMs: serializer.fromJson<int>(json['startedAtMs']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      rawPath: serializer.fromJson<String>(json['rawPath']),
      denoisedPath: serializer.fromJson<String?>(json['denoisedPath']),
      status: $RecordingsTable.$converterstatus.fromJson(serializer.fromJson<int>(json['status'])),
      error: serializer.fromJson<String?>(json['error']),
      triage: $RecordingsTable.$convertertriage.fromJson(serializer.fromJson<int>(json['triage'])),
      triageNote: serializer.fromJson<String?>(json['triageNote']),
      trashedAtMs: serializer.fromJson<int?>(json['trashedAtMs']),
      trashRetentionDays: serializer.fromJson<int?>(json['trashRetentionDays']),
      title: serializer.fromJson<String?>(json['title']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'startedAtMs': serializer.toJson<int>(startedAtMs),
      'durationMs': serializer.toJson<int>(durationMs),
      'rawPath': serializer.toJson<String>(rawPath),
      'denoisedPath': serializer.toJson<String?>(denoisedPath),
      'status': serializer.toJson<int>($RecordingsTable.$converterstatus.toJson(status)),
      'error': serializer.toJson<String?>(error),
      'triage': serializer.toJson<int>($RecordingsTable.$convertertriage.toJson(triage)),
      'triageNote': serializer.toJson<String?>(triageNote),
      'trashedAtMs': serializer.toJson<int?>(trashedAtMs),
      'trashRetentionDays': serializer.toJson<int?>(trashRetentionDays),
      'title': serializer.toJson<String?>(title),
    };
  }

  RecordingRow copyWith({
    String? id,
    int? startedAtMs,
    int? durationMs,
    String? rawPath,
    Value<String?> denoisedPath = const Value.absent(),
    ProcessingStatus? status,
    Value<String?> error = const Value.absent(),
    TriageStatus? triage,
    Value<String?> triageNote = const Value.absent(),
    Value<int?> trashedAtMs = const Value.absent(),
    Value<int?> trashRetentionDays = const Value.absent(),
    Value<String?> title = const Value.absent(),
  }) => RecordingRow(
    id: id ?? this.id,
    startedAtMs: startedAtMs ?? this.startedAtMs,
    durationMs: durationMs ?? this.durationMs,
    rawPath: rawPath ?? this.rawPath,
    denoisedPath: denoisedPath.present ? denoisedPath.value : this.denoisedPath,
    status: status ?? this.status,
    error: error.present ? error.value : this.error,
    triage: triage ?? this.triage,
    triageNote: triageNote.present ? triageNote.value : this.triageNote,
    trashedAtMs: trashedAtMs.present ? trashedAtMs.value : this.trashedAtMs,
    trashRetentionDays: trashRetentionDays.present
        ? trashRetentionDays.value
        : this.trashRetentionDays,
    title: title.present ? title.value : this.title,
  );
  RecordingRow copyWithCompanion(RecordingsCompanion data) {
    return RecordingRow(
      id: data.id.present ? data.id.value : this.id,
      startedAtMs: data.startedAtMs.present ? data.startedAtMs.value : this.startedAtMs,
      durationMs: data.durationMs.present ? data.durationMs.value : this.durationMs,
      rawPath: data.rawPath.present ? data.rawPath.value : this.rawPath,
      denoisedPath: data.denoisedPath.present ? data.denoisedPath.value : this.denoisedPath,
      status: data.status.present ? data.status.value : this.status,
      error: data.error.present ? data.error.value : this.error,
      triage: data.triage.present ? data.triage.value : this.triage,
      triageNote: data.triageNote.present ? data.triageNote.value : this.triageNote,
      trashedAtMs: data.trashedAtMs.present ? data.trashedAtMs.value : this.trashedAtMs,
      trashRetentionDays: data.trashRetentionDays.present
          ? data.trashRetentionDays.value
          : this.trashRetentionDays,
      title: data.title.present ? data.title.value : this.title,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordingRow(')
          ..write('id: $id, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('rawPath: $rawPath, ')
          ..write('denoisedPath: $denoisedPath, ')
          ..write('status: $status, ')
          ..write('error: $error, ')
          ..write('triage: $triage, ')
          ..write('triageNote: $triageNote, ')
          ..write('trashedAtMs: $trashedAtMs, ')
          ..write('trashRetentionDays: $trashRetentionDays, ')
          ..write('title: $title')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    startedAtMs,
    durationMs,
    rawPath,
    denoisedPath,
    status,
    error,
    triage,
    triageNote,
    trashedAtMs,
    trashRetentionDays,
    title,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordingRow &&
          other.id == this.id &&
          other.startedAtMs == this.startedAtMs &&
          other.durationMs == this.durationMs &&
          other.rawPath == this.rawPath &&
          other.denoisedPath == this.denoisedPath &&
          other.status == this.status &&
          other.error == this.error &&
          other.triage == this.triage &&
          other.triageNote == this.triageNote &&
          other.trashedAtMs == this.trashedAtMs &&
          other.trashRetentionDays == this.trashRetentionDays &&
          other.title == this.title);
}

class RecordingsCompanion extends UpdateCompanion<RecordingRow> {
  final Value<String> id;
  final Value<int> startedAtMs;
  final Value<int> durationMs;
  final Value<String> rawPath;
  final Value<String?> denoisedPath;
  final Value<ProcessingStatus> status;
  final Value<String?> error;
  final Value<TriageStatus> triage;
  final Value<String?> triageNote;
  final Value<int?> trashedAtMs;
  final Value<int?> trashRetentionDays;
  final Value<String?> title;
  final Value<int> rowid;
  const RecordingsCompanion({
    this.id = const Value.absent(),
    this.startedAtMs = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.rawPath = const Value.absent(),
    this.denoisedPath = const Value.absent(),
    this.status = const Value.absent(),
    this.error = const Value.absent(),
    this.triage = const Value.absent(),
    this.triageNote = const Value.absent(),
    this.trashedAtMs = const Value.absent(),
    this.trashRetentionDays = const Value.absent(),
    this.title = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordingsCompanion.insert({
    required String id,
    required int startedAtMs,
    required int durationMs,
    required String rawPath,
    this.denoisedPath = const Value.absent(),
    required ProcessingStatus status,
    this.error = const Value.absent(),
    this.triage = const Value.absent(),
    this.triageNote = const Value.absent(),
    this.trashedAtMs = const Value.absent(),
    this.trashRetentionDays = const Value.absent(),
    this.title = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       startedAtMs = Value(startedAtMs),
       durationMs = Value(durationMs),
       rawPath = Value(rawPath),
       status = Value(status);
  static Insertable<RecordingRow> custom({
    Expression<String>? id,
    Expression<int>? startedAtMs,
    Expression<int>? durationMs,
    Expression<String>? rawPath,
    Expression<String>? denoisedPath,
    Expression<int>? status,
    Expression<String>? error,
    Expression<int>? triage,
    Expression<String>? triageNote,
    Expression<int>? trashedAtMs,
    Expression<int>? trashRetentionDays,
    Expression<String>? title,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (startedAtMs != null) 'started_at_ms': startedAtMs,
      if (durationMs != null) 'duration_ms': durationMs,
      if (rawPath != null) 'raw_path': rawPath,
      if (denoisedPath != null) 'denoised_path': denoisedPath,
      if (status != null) 'status': status,
      if (error != null) 'error': error,
      if (triage != null) 'triage': triage,
      if (triageNote != null) 'triage_note': triageNote,
      if (trashedAtMs != null) 'trashed_at_ms': trashedAtMs,
      if (trashRetentionDays != null) 'trash_retention_days': trashRetentionDays,
      if (title != null) 'title': title,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordingsCompanion copyWith({
    Value<String>? id,
    Value<int>? startedAtMs,
    Value<int>? durationMs,
    Value<String>? rawPath,
    Value<String?>? denoisedPath,
    Value<ProcessingStatus>? status,
    Value<String?>? error,
    Value<TriageStatus>? triage,
    Value<String?>? triageNote,
    Value<int?>? trashedAtMs,
    Value<int?>? trashRetentionDays,
    Value<String?>? title,
    Value<int>? rowid,
  }) {
    return RecordingsCompanion(
      id: id ?? this.id,
      startedAtMs: startedAtMs ?? this.startedAtMs,
      durationMs: durationMs ?? this.durationMs,
      rawPath: rawPath ?? this.rawPath,
      denoisedPath: denoisedPath ?? this.denoisedPath,
      status: status ?? this.status,
      error: error ?? this.error,
      triage: triage ?? this.triage,
      triageNote: triageNote ?? this.triageNote,
      trashedAtMs: trashedAtMs ?? this.trashedAtMs,
      trashRetentionDays: trashRetentionDays ?? this.trashRetentionDays,
      title: title ?? this.title,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (startedAtMs.present) {
      map['started_at_ms'] = Variable<int>(startedAtMs.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (rawPath.present) {
      map['raw_path'] = Variable<String>(rawPath.value);
    }
    if (denoisedPath.present) {
      map['denoised_path'] = Variable<String>(denoisedPath.value);
    }
    if (status.present) {
      map['status'] = Variable<int>($RecordingsTable.$converterstatus.toSql(status.value));
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (triage.present) {
      map['triage'] = Variable<int>($RecordingsTable.$convertertriage.toSql(triage.value));
    }
    if (triageNote.present) {
      map['triage_note'] = Variable<String>(triageNote.value);
    }
    if (trashedAtMs.present) {
      map['trashed_at_ms'] = Variable<int>(trashedAtMs.value);
    }
    if (trashRetentionDays.present) {
      map['trash_retention_days'] = Variable<int>(trashRetentionDays.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordingsCompanion(')
          ..write('id: $id, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('rawPath: $rawPath, ')
          ..write('denoisedPath: $denoisedPath, ')
          ..write('status: $status, ')
          ..write('error: $error, ')
          ..write('triage: $triage, ')
          ..write('triageNote: $triageNote, ')
          ..write('trashedAtMs: $trashedAtMs, ')
          ..write('trashRetentionDays: $trashRetentionDays, ')
          ..write('title: $title, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UtterancesTable extends Utterances with TableInfo<$UtterancesTable, UtteranceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UtterancesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _recordingIdMeta = const VerificationMeta('recordingId');
  @override
  late final GeneratedColumn<String> recordingId = GeneratedColumn<String>(
    'recording_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recordings (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _idxMeta = const VerificationMeta('idx');
  @override
  late final GeneratedColumn<int> idx = GeneratedColumn<int>(
    'idx',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMsMeta = const VerificationMeta('startMs');
  @override
  late final GeneratedColumn<int> startMs = GeneratedColumn<int>(
    'start_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMsMeta = const VerificationMeta('endMs');
  @override
  late final GeneratedColumn<int> endMs = GeneratedColumn<int>(
    'end_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _speakerMeta = const VerificationMeta('speaker');
  @override
  late final GeneratedColumn<int> speaker = GeneratedColumn<int>(
    'speaker',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [recordingId, idx, startMs, endMs, body, speaker];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'utterances';
  @override
  VerificationContext validateIntegrity(
    Insertable<UtteranceRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('recording_id')) {
      context.handle(
        _recordingIdMeta,
        recordingId.isAcceptableOrUnknown(data['recording_id']!, _recordingIdMeta),
      );
    } else if (isInserting) {
      context.missing(_recordingIdMeta);
    }
    if (data.containsKey('idx')) {
      context.handle(_idxMeta, idx.isAcceptableOrUnknown(data['idx']!, _idxMeta));
    } else if (isInserting) {
      context.missing(_idxMeta);
    }
    if (data.containsKey('start_ms')) {
      context.handle(_startMsMeta, startMs.isAcceptableOrUnknown(data['start_ms']!, _startMsMeta));
    } else if (isInserting) {
      context.missing(_startMsMeta);
    }
    if (data.containsKey('end_ms')) {
      context.handle(_endMsMeta, endMs.isAcceptableOrUnknown(data['end_ms']!, _endMsMeta));
    } else if (isInserting) {
      context.missing(_endMsMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('speaker')) {
      context.handle(_speakerMeta, speaker.isAcceptableOrUnknown(data['speaker']!, _speakerMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {recordingId, idx};
  @override
  UtteranceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UtteranceRow(
      recordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recording_id'],
      )!,
      idx: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}idx'])!,
      startMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_ms'],
      )!,
      endMs: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}end_ms'])!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      speaker: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}speaker'],
      ),
    );
  }

  @override
  $UtterancesTable createAlias(String alias) {
    return $UtterancesTable(attachedDatabase, alias);
  }
}

class UtteranceRow extends DataClass implements Insertable<UtteranceRow> {
  /// 所属录音片段；删除片段时级联删除全部句子。
  final String recordingId;

  /// 句子在片段内的序号（0 起）。
  final int idx;

  /// 相对片段开头，毫秒。
  final int startMs;
  final int endMs;

  /// 识别出的文字。列名不能叫 `text`：与 drift 的 `text()` DSL 函数同名会导致
  /// 生成器无法解析；FTS 虚表列名与之保持一致。
  final String body;

  /// 说话人编号（0 起）；未做说话人分离时为 null。
  final int? speaker;
  const UtteranceRow({
    required this.recordingId,
    required this.idx,
    required this.startMs,
    required this.endMs,
    required this.body,
    this.speaker,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['recording_id'] = Variable<String>(recordingId);
    map['idx'] = Variable<int>(idx);
    map['start_ms'] = Variable<int>(startMs);
    map['end_ms'] = Variable<int>(endMs);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || speaker != null) {
      map['speaker'] = Variable<int>(speaker);
    }
    return map;
  }

  UtterancesCompanion toCompanion(bool nullToAbsent) {
    return UtterancesCompanion(
      recordingId: Value(recordingId),
      idx: Value(idx),
      startMs: Value(startMs),
      endMs: Value(endMs),
      body: Value(body),
      speaker: speaker == null && nullToAbsent ? const Value.absent() : Value(speaker),
    );
  }

  factory UtteranceRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UtteranceRow(
      recordingId: serializer.fromJson<String>(json['recordingId']),
      idx: serializer.fromJson<int>(json['idx']),
      startMs: serializer.fromJson<int>(json['startMs']),
      endMs: serializer.fromJson<int>(json['endMs']),
      body: serializer.fromJson<String>(json['body']),
      speaker: serializer.fromJson<int?>(json['speaker']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'recordingId': serializer.toJson<String>(recordingId),
      'idx': serializer.toJson<int>(idx),
      'startMs': serializer.toJson<int>(startMs),
      'endMs': serializer.toJson<int>(endMs),
      'body': serializer.toJson<String>(body),
      'speaker': serializer.toJson<int?>(speaker),
    };
  }

  UtteranceRow copyWith({
    String? recordingId,
    int? idx,
    int? startMs,
    int? endMs,
    String? body,
    Value<int?> speaker = const Value.absent(),
  }) => UtteranceRow(
    recordingId: recordingId ?? this.recordingId,
    idx: idx ?? this.idx,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    body: body ?? this.body,
    speaker: speaker.present ? speaker.value : this.speaker,
  );
  UtteranceRow copyWithCompanion(UtterancesCompanion data) {
    return UtteranceRow(
      recordingId: data.recordingId.present ? data.recordingId.value : this.recordingId,
      idx: data.idx.present ? data.idx.value : this.idx,
      startMs: data.startMs.present ? data.startMs.value : this.startMs,
      endMs: data.endMs.present ? data.endMs.value : this.endMs,
      body: data.body.present ? data.body.value : this.body,
      speaker: data.speaker.present ? data.speaker.value : this.speaker,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UtteranceRow(')
          ..write('recordingId: $recordingId, ')
          ..write('idx: $idx, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('body: $body, ')
          ..write('speaker: $speaker')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(recordingId, idx, startMs, endMs, body, speaker);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UtteranceRow &&
          other.recordingId == this.recordingId &&
          other.idx == this.idx &&
          other.startMs == this.startMs &&
          other.endMs == this.endMs &&
          other.body == this.body &&
          other.speaker == this.speaker);
}

class UtterancesCompanion extends UpdateCompanion<UtteranceRow> {
  final Value<String> recordingId;
  final Value<int> idx;
  final Value<int> startMs;
  final Value<int> endMs;
  final Value<String> body;
  final Value<int?> speaker;
  final Value<int> rowid;
  const UtterancesCompanion({
    this.recordingId = const Value.absent(),
    this.idx = const Value.absent(),
    this.startMs = const Value.absent(),
    this.endMs = const Value.absent(),
    this.body = const Value.absent(),
    this.speaker = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UtterancesCompanion.insert({
    required String recordingId,
    required int idx,
    required int startMs,
    required int endMs,
    required String body,
    this.speaker = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : recordingId = Value(recordingId),
       idx = Value(idx),
       startMs = Value(startMs),
       endMs = Value(endMs),
       body = Value(body);
  static Insertable<UtteranceRow> custom({
    Expression<String>? recordingId,
    Expression<int>? idx,
    Expression<int>? startMs,
    Expression<int>? endMs,
    Expression<String>? body,
    Expression<int>? speaker,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (recordingId != null) 'recording_id': recordingId,
      if (idx != null) 'idx': idx,
      if (startMs != null) 'start_ms': startMs,
      if (endMs != null) 'end_ms': endMs,
      if (body != null) 'body': body,
      if (speaker != null) 'speaker': speaker,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UtterancesCompanion copyWith({
    Value<String>? recordingId,
    Value<int>? idx,
    Value<int>? startMs,
    Value<int>? endMs,
    Value<String>? body,
    Value<int?>? speaker,
    Value<int>? rowid,
  }) {
    return UtterancesCompanion(
      recordingId: recordingId ?? this.recordingId,
      idx: idx ?? this.idx,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
      body: body ?? this.body,
      speaker: speaker ?? this.speaker,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (recordingId.present) {
      map['recording_id'] = Variable<String>(recordingId.value);
    }
    if (idx.present) {
      map['idx'] = Variable<int>(idx.value);
    }
    if (startMs.present) {
      map['start_ms'] = Variable<int>(startMs.value);
    }
    if (endMs.present) {
      map['end_ms'] = Variable<int>(endMs.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (speaker.present) {
      map['speaker'] = Variable<int>(speaker.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UtterancesCompanion(')
          ..write('recordingId: $recordingId, ')
          ..write('idx: $idx, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('body: $body, ')
          ..write('speaker: $speaker, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SummariesTable extends Summaries with TableInfo<$SummariesTable, SummaryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SummariesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _markdownMeta = const VerificationMeta('markdown');
  @override
  late final GeneratedColumn<String> markdown = GeneratedColumn<String>(
    'markdown',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _generatedAtMsMeta = const VerificationMeta('generatedAtMs');
  @override
  late final GeneratedColumn<int> generatedAtMs = GeneratedColumn<int>(
    'generated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
    'model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta('localPath');
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _feishuDocUrlMeta = const VerificationMeta('feishuDocUrl');
  @override
  late final GeneratedColumn<String> feishuDocUrl = GeneratedColumn<String>(
    'feishu_doc_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    day,
    markdown,
    generatedAtMs,
    model,
    localPath,
    feishuDocUrl,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'summaries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SummaryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(_dayMeta, day.isAcceptableOrUnknown(data['day']!, _dayMeta));
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('markdown')) {
      context.handle(
        _markdownMeta,
        markdown.isAcceptableOrUnknown(data['markdown']!, _markdownMeta),
      );
    } else if (isInserting) {
      context.missing(_markdownMeta);
    }
    if (data.containsKey('generated_at_ms')) {
      context.handle(
        _generatedAtMsMeta,
        generatedAtMs.isAcceptableOrUnknown(data['generated_at_ms']!, _generatedAtMsMeta),
      );
    } else if (isInserting) {
      context.missing(_generatedAtMsMeta);
    }
    if (data.containsKey('model')) {
      context.handle(_modelMeta, model.isAcceptableOrUnknown(data['model']!, _modelMeta));
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    }
    if (data.containsKey('feishu_doc_url')) {
      context.handle(
        _feishuDocUrlMeta,
        feishuDocUrl.isAcceptableOrUnknown(data['feishu_doc_url']!, _feishuDocUrlMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  SummaryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SummaryRow(
      day: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}day'])!,
      markdown: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}markdown'],
      )!,
      generatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generated_at_ms'],
      )!,
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      ),
      feishuDocUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}feishu_doc_url'],
      ),
    );
  }

  @override
  $SummariesTable createAlias(String alias) {
    return $SummariesTable(attachedDatabase, alias);
  }
}

class SummaryRow extends DataClass implements Insertable<SummaryRow> {
  /// 所属日期（本地时区），格式 `YYYY-MM-DD`。
  final String day;
  final String markdown;

  /// 生成时间，Unix 毫秒。
  final int generatedAtMs;

  /// 生成所用的模型名，如 `glm-4.7`。
  final String model;

  /// 本地 markdown 文件路径。
  final String? localPath;

  /// 推送到飞书后得到的云文档链接。
  final String? feishuDocUrl;
  const SummaryRow({
    required this.day,
    required this.markdown,
    required this.generatedAtMs,
    required this.model,
    this.localPath,
    this.feishuDocUrl,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<String>(day);
    map['markdown'] = Variable<String>(markdown);
    map['generated_at_ms'] = Variable<int>(generatedAtMs);
    map['model'] = Variable<String>(model);
    if (!nullToAbsent || localPath != null) {
      map['local_path'] = Variable<String>(localPath);
    }
    if (!nullToAbsent || feishuDocUrl != null) {
      map['feishu_doc_url'] = Variable<String>(feishuDocUrl);
    }
    return map;
  }

  SummariesCompanion toCompanion(bool nullToAbsent) {
    return SummariesCompanion(
      day: Value(day),
      markdown: Value(markdown),
      generatedAtMs: Value(generatedAtMs),
      model: Value(model),
      localPath: localPath == null && nullToAbsent ? const Value.absent() : Value(localPath),
      feishuDocUrl: feishuDocUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(feishuDocUrl),
    );
  }

  factory SummaryRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SummaryRow(
      day: serializer.fromJson<String>(json['day']),
      markdown: serializer.fromJson<String>(json['markdown']),
      generatedAtMs: serializer.fromJson<int>(json['generatedAtMs']),
      model: serializer.fromJson<String>(json['model']),
      localPath: serializer.fromJson<String?>(json['localPath']),
      feishuDocUrl: serializer.fromJson<String?>(json['feishuDocUrl']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<String>(day),
      'markdown': serializer.toJson<String>(markdown),
      'generatedAtMs': serializer.toJson<int>(generatedAtMs),
      'model': serializer.toJson<String>(model),
      'localPath': serializer.toJson<String?>(localPath),
      'feishuDocUrl': serializer.toJson<String?>(feishuDocUrl),
    };
  }

  SummaryRow copyWith({
    String? day,
    String? markdown,
    int? generatedAtMs,
    String? model,
    Value<String?> localPath = const Value.absent(),
    Value<String?> feishuDocUrl = const Value.absent(),
  }) => SummaryRow(
    day: day ?? this.day,
    markdown: markdown ?? this.markdown,
    generatedAtMs: generatedAtMs ?? this.generatedAtMs,
    model: model ?? this.model,
    localPath: localPath.present ? localPath.value : this.localPath,
    feishuDocUrl: feishuDocUrl.present ? feishuDocUrl.value : this.feishuDocUrl,
  );
  SummaryRow copyWithCompanion(SummariesCompanion data) {
    return SummaryRow(
      day: data.day.present ? data.day.value : this.day,
      markdown: data.markdown.present ? data.markdown.value : this.markdown,
      generatedAtMs: data.generatedAtMs.present ? data.generatedAtMs.value : this.generatedAtMs,
      model: data.model.present ? data.model.value : this.model,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      feishuDocUrl: data.feishuDocUrl.present ? data.feishuDocUrl.value : this.feishuDocUrl,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SummaryRow(')
          ..write('day: $day, ')
          ..write('markdown: $markdown, ')
          ..write('generatedAtMs: $generatedAtMs, ')
          ..write('model: $model, ')
          ..write('localPath: $localPath, ')
          ..write('feishuDocUrl: $feishuDocUrl')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, markdown, generatedAtMs, model, localPath, feishuDocUrl);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SummaryRow &&
          other.day == this.day &&
          other.markdown == this.markdown &&
          other.generatedAtMs == this.generatedAtMs &&
          other.model == this.model &&
          other.localPath == this.localPath &&
          other.feishuDocUrl == this.feishuDocUrl);
}

class SummariesCompanion extends UpdateCompanion<SummaryRow> {
  final Value<String> day;
  final Value<String> markdown;
  final Value<int> generatedAtMs;
  final Value<String> model;
  final Value<String?> localPath;
  final Value<String?> feishuDocUrl;
  final Value<int> rowid;
  const SummariesCompanion({
    this.day = const Value.absent(),
    this.markdown = const Value.absent(),
    this.generatedAtMs = const Value.absent(),
    this.model = const Value.absent(),
    this.localPath = const Value.absent(),
    this.feishuDocUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SummariesCompanion.insert({
    required String day,
    required String markdown,
    required int generatedAtMs,
    required String model,
    this.localPath = const Value.absent(),
    this.feishuDocUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       markdown = Value(markdown),
       generatedAtMs = Value(generatedAtMs),
       model = Value(model);
  static Insertable<SummaryRow> custom({
    Expression<String>? day,
    Expression<String>? markdown,
    Expression<int>? generatedAtMs,
    Expression<String>? model,
    Expression<String>? localPath,
    Expression<String>? feishuDocUrl,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (markdown != null) 'markdown': markdown,
      if (generatedAtMs != null) 'generated_at_ms': generatedAtMs,
      if (model != null) 'model': model,
      if (localPath != null) 'local_path': localPath,
      if (feishuDocUrl != null) 'feishu_doc_url': feishuDocUrl,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SummariesCompanion copyWith({
    Value<String>? day,
    Value<String>? markdown,
    Value<int>? generatedAtMs,
    Value<String>? model,
    Value<String?>? localPath,
    Value<String?>? feishuDocUrl,
    Value<int>? rowid,
  }) {
    return SummariesCompanion(
      day: day ?? this.day,
      markdown: markdown ?? this.markdown,
      generatedAtMs: generatedAtMs ?? this.generatedAtMs,
      model: model ?? this.model,
      localPath: localPath ?? this.localPath,
      feishuDocUrl: feishuDocUrl ?? this.feishuDocUrl,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (markdown.present) {
      map['markdown'] = Variable<String>(markdown.value);
    }
    if (generatedAtMs.present) {
      map['generated_at_ms'] = Variable<int>(generatedAtMs.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (feishuDocUrl.present) {
      map['feishu_doc_url'] = Variable<String>(feishuDocUrl.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SummariesCompanion(')
          ..write('day: $day, ')
          ..write('markdown: $markdown, ')
          ..write('generatedAtMs: $generatedAtMs, ')
          ..write('model: $model, ')
          ..write('localPath: $localPath, ')
          ..write('feishuDocUrl: $feishuDocUrl, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WeeklySummariesTable extends WeeklySummaries
    with TableInfo<$WeeklySummariesTable, WeeklySummaryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WeeklySummariesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _weekStartMeta = const VerificationMeta('weekStart');
  @override
  late final GeneratedColumn<String> weekStart = GeneratedColumn<String>(
    'week_start',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _markdownMeta = const VerificationMeta('markdown');
  @override
  late final GeneratedColumn<String> markdown = GeneratedColumn<String>(
    'markdown',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _generatedAtMsMeta = const VerificationMeta('generatedAtMs');
  @override
  late final GeneratedColumn<int> generatedAtMs = GeneratedColumn<int>(
    'generated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
    'model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta('localPath');
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _feishuDocUrlMeta = const VerificationMeta('feishuDocUrl');
  @override
  late final GeneratedColumn<String> feishuDocUrl = GeneratedColumn<String>(
    'feishu_doc_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    weekStart,
    markdown,
    generatedAtMs,
    model,
    localPath,
    feishuDocUrl,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'weekly_summaries';
  @override
  VerificationContext validateIntegrity(
    Insertable<WeeklySummaryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('week_start')) {
      context.handle(
        _weekStartMeta,
        weekStart.isAcceptableOrUnknown(data['week_start']!, _weekStartMeta),
      );
    } else if (isInserting) {
      context.missing(_weekStartMeta);
    }
    if (data.containsKey('markdown')) {
      context.handle(
        _markdownMeta,
        markdown.isAcceptableOrUnknown(data['markdown']!, _markdownMeta),
      );
    } else if (isInserting) {
      context.missing(_markdownMeta);
    }
    if (data.containsKey('generated_at_ms')) {
      context.handle(
        _generatedAtMsMeta,
        generatedAtMs.isAcceptableOrUnknown(data['generated_at_ms']!, _generatedAtMsMeta),
      );
    } else if (isInserting) {
      context.missing(_generatedAtMsMeta);
    }
    if (data.containsKey('model')) {
      context.handle(_modelMeta, model.isAcceptableOrUnknown(data['model']!, _modelMeta));
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    }
    if (data.containsKey('feishu_doc_url')) {
      context.handle(
        _feishuDocUrlMeta,
        feishuDocUrl.isAcceptableOrUnknown(data['feishu_doc_url']!, _feishuDocUrlMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {weekStart};
  @override
  WeeklySummaryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WeeklySummaryRow(
      weekStart: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}week_start'],
      )!,
      markdown: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}markdown'],
      )!,
      generatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generated_at_ms'],
      )!,
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      ),
      feishuDocUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}feishu_doc_url'],
      ),
    );
  }

  @override
  $WeeklySummariesTable createAlias(String alias) {
    return $WeeklySummariesTable(attachedDatabase, alias);
  }
}

class WeeklySummaryRow extends DataClass implements Insertable<WeeklySummaryRow> {
  /// 该周周一（本地时区），格式 `YYYY-MM-DD`。
  final String weekStart;
  final String markdown;

  /// 生成时间，Unix 毫秒。
  final int generatedAtMs;

  /// 生成所用的模型名；未调用模型（本周无任何日总结）时为空串。
  final String model;

  /// 本地 markdown 文件路径（`summaries/weekly-YYYY-MM-DD.md`）。
  final String? localPath;

  /// 推送到飞书后得到的云文档链接。
  final String? feishuDocUrl;
  const WeeklySummaryRow({
    required this.weekStart,
    required this.markdown,
    required this.generatedAtMs,
    required this.model,
    this.localPath,
    this.feishuDocUrl,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['week_start'] = Variable<String>(weekStart);
    map['markdown'] = Variable<String>(markdown);
    map['generated_at_ms'] = Variable<int>(generatedAtMs);
    map['model'] = Variable<String>(model);
    if (!nullToAbsent || localPath != null) {
      map['local_path'] = Variable<String>(localPath);
    }
    if (!nullToAbsent || feishuDocUrl != null) {
      map['feishu_doc_url'] = Variable<String>(feishuDocUrl);
    }
    return map;
  }

  WeeklySummariesCompanion toCompanion(bool nullToAbsent) {
    return WeeklySummariesCompanion(
      weekStart: Value(weekStart),
      markdown: Value(markdown),
      generatedAtMs: Value(generatedAtMs),
      model: Value(model),
      localPath: localPath == null && nullToAbsent ? const Value.absent() : Value(localPath),
      feishuDocUrl: feishuDocUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(feishuDocUrl),
    );
  }

  factory WeeklySummaryRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WeeklySummaryRow(
      weekStart: serializer.fromJson<String>(json['weekStart']),
      markdown: serializer.fromJson<String>(json['markdown']),
      generatedAtMs: serializer.fromJson<int>(json['generatedAtMs']),
      model: serializer.fromJson<String>(json['model']),
      localPath: serializer.fromJson<String?>(json['localPath']),
      feishuDocUrl: serializer.fromJson<String?>(json['feishuDocUrl']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'weekStart': serializer.toJson<String>(weekStart),
      'markdown': serializer.toJson<String>(markdown),
      'generatedAtMs': serializer.toJson<int>(generatedAtMs),
      'model': serializer.toJson<String>(model),
      'localPath': serializer.toJson<String?>(localPath),
      'feishuDocUrl': serializer.toJson<String?>(feishuDocUrl),
    };
  }

  WeeklySummaryRow copyWith({
    String? weekStart,
    String? markdown,
    int? generatedAtMs,
    String? model,
    Value<String?> localPath = const Value.absent(),
    Value<String?> feishuDocUrl = const Value.absent(),
  }) => WeeklySummaryRow(
    weekStart: weekStart ?? this.weekStart,
    markdown: markdown ?? this.markdown,
    generatedAtMs: generatedAtMs ?? this.generatedAtMs,
    model: model ?? this.model,
    localPath: localPath.present ? localPath.value : this.localPath,
    feishuDocUrl: feishuDocUrl.present ? feishuDocUrl.value : this.feishuDocUrl,
  );
  WeeklySummaryRow copyWithCompanion(WeeklySummariesCompanion data) {
    return WeeklySummaryRow(
      weekStart: data.weekStart.present ? data.weekStart.value : this.weekStart,
      markdown: data.markdown.present ? data.markdown.value : this.markdown,
      generatedAtMs: data.generatedAtMs.present ? data.generatedAtMs.value : this.generatedAtMs,
      model: data.model.present ? data.model.value : this.model,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      feishuDocUrl: data.feishuDocUrl.present ? data.feishuDocUrl.value : this.feishuDocUrl,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WeeklySummaryRow(')
          ..write('weekStart: $weekStart, ')
          ..write('markdown: $markdown, ')
          ..write('generatedAtMs: $generatedAtMs, ')
          ..write('model: $model, ')
          ..write('localPath: $localPath, ')
          ..write('feishuDocUrl: $feishuDocUrl')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(weekStart, markdown, generatedAtMs, model, localPath, feishuDocUrl);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WeeklySummaryRow &&
          other.weekStart == this.weekStart &&
          other.markdown == this.markdown &&
          other.generatedAtMs == this.generatedAtMs &&
          other.model == this.model &&
          other.localPath == this.localPath &&
          other.feishuDocUrl == this.feishuDocUrl);
}

class WeeklySummariesCompanion extends UpdateCompanion<WeeklySummaryRow> {
  final Value<String> weekStart;
  final Value<String> markdown;
  final Value<int> generatedAtMs;
  final Value<String> model;
  final Value<String?> localPath;
  final Value<String?> feishuDocUrl;
  final Value<int> rowid;
  const WeeklySummariesCompanion({
    this.weekStart = const Value.absent(),
    this.markdown = const Value.absent(),
    this.generatedAtMs = const Value.absent(),
    this.model = const Value.absent(),
    this.localPath = const Value.absent(),
    this.feishuDocUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WeeklySummariesCompanion.insert({
    required String weekStart,
    required String markdown,
    required int generatedAtMs,
    required String model,
    this.localPath = const Value.absent(),
    this.feishuDocUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : weekStart = Value(weekStart),
       markdown = Value(markdown),
       generatedAtMs = Value(generatedAtMs),
       model = Value(model);
  static Insertable<WeeklySummaryRow> custom({
    Expression<String>? weekStart,
    Expression<String>? markdown,
    Expression<int>? generatedAtMs,
    Expression<String>? model,
    Expression<String>? localPath,
    Expression<String>? feishuDocUrl,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (weekStart != null) 'week_start': weekStart,
      if (markdown != null) 'markdown': markdown,
      if (generatedAtMs != null) 'generated_at_ms': generatedAtMs,
      if (model != null) 'model': model,
      if (localPath != null) 'local_path': localPath,
      if (feishuDocUrl != null) 'feishu_doc_url': feishuDocUrl,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WeeklySummariesCompanion copyWith({
    Value<String>? weekStart,
    Value<String>? markdown,
    Value<int>? generatedAtMs,
    Value<String>? model,
    Value<String?>? localPath,
    Value<String?>? feishuDocUrl,
    Value<int>? rowid,
  }) {
    return WeeklySummariesCompanion(
      weekStart: weekStart ?? this.weekStart,
      markdown: markdown ?? this.markdown,
      generatedAtMs: generatedAtMs ?? this.generatedAtMs,
      model: model ?? this.model,
      localPath: localPath ?? this.localPath,
      feishuDocUrl: feishuDocUrl ?? this.feishuDocUrl,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (weekStart.present) {
      map['week_start'] = Variable<String>(weekStart.value);
    }
    if (markdown.present) {
      map['markdown'] = Variable<String>(markdown.value);
    }
    if (generatedAtMs.present) {
      map['generated_at_ms'] = Variable<int>(generatedAtMs.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (feishuDocUrl.present) {
      map['feishu_doc_url'] = Variable<String>(feishuDocUrl.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WeeklySummariesCompanion(')
          ..write('weekStart: $weekStart, ')
          ..write('markdown: $markdown, ')
          ..write('generatedAtMs: $generatedAtMs, ')
          ..write('model: $model, ')
          ..write('localPath: $localPath, ')
          ..write('feishuDocUrl: $feishuDocUrl, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings with TableInfo<$SettingsTable, SettingsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta('payload');
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, payload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('payload')) {
      context.handle(_payloadMeta, payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta));
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SettingsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingsRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class SettingsRow extends DataClass implements Insertable<SettingsRow> {
  /// 恒为 1：保证整表只有一行。
  final int id;

  /// [AppSettings.toJson] 的结果。
  final String payload;
  const SettingsRow({required this.id, required this.payload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(id: Value(id), payload: Value(payload));
  }

  factory SettingsRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingsRow(
      id: serializer.fromJson<int>(json['id']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'payload': serializer.toJson<String>(payload),
    };
  }

  SettingsRow copyWith({int? id, String? payload}) =>
      SettingsRow(id: id ?? this.id, payload: payload ?? this.payload);
  SettingsRow copyWithCompanion(SettingsCompanion data) {
    return SettingsRow(
      id: data.id.present ? data.id.value : this.id,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingsRow(')
          ..write('id: $id, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingsRow && other.id == this.id && other.payload == this.payload);
}

class SettingsCompanion extends UpdateCompanion<SettingsRow> {
  final Value<int> id;
  final Value<String> payload;
  const SettingsCompanion({this.id = const Value.absent(), this.payload = const Value.absent()});
  SettingsCompanion.insert({this.id = const Value.absent(), required String payload})
    : payload = Value(payload);
  static Insertable<SettingsRow> custom({Expression<int>? id, Expression<String>? payload}) {
    return RawValuesInsertable({if (id != null) 'id': id, if (payload != null) 'payload': payload});
  }

  SettingsCompanion copyWith({Value<int>? id, Value<String>? payload}) {
    return SettingsCompanion(id: id ?? this.id, payload: payload ?? this.payload);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('id: $id, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }
}

class $AppConfigEntriesTable extends AppConfigEntries
    with TableInfo<$AppConfigEntriesTable, AppConfigRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppConfigEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_config';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppConfigRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(_keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppConfigRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppConfigRow(
      key: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppConfigEntriesTable createAlias(String alias) {
    return $AppConfigEntriesTable(attachedDatabase, alias);
  }
}

class AppConfigRow extends DataClass implements Insertable<AppConfigRow> {
  final String key;
  final String value;
  const AppConfigRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppConfigEntriesCompanion toCompanion(bool nullToAbsent) {
    return AppConfigEntriesCompanion(key: Value(key), value: Value(value));
  }

  factory AppConfigRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppConfigRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppConfigRow copyWith({String? key, String? value}) =>
      AppConfigRow(key: key ?? this.key, value: value ?? this.value);
  AppConfigRow copyWithCompanion(AppConfigEntriesCompanion data) {
    return AppConfigRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppConfigRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppConfigRow && other.key == this.key && other.value == this.value);
}

class AppConfigEntriesCompanion extends UpdateCompanion<AppConfigRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppConfigEntriesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppConfigEntriesCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppConfigRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppConfigEntriesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppConfigEntriesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppConfigEntriesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MigratedSecretsTable extends MigratedSecrets
    with TableInfo<$MigratedSecretsTable, MigratedSecretRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MigratedSecretsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'migrated_secrets';
  @override
  VerificationContext validateIntegrity(
    Insertable<MigratedSecretRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MigratedSecretRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MigratedSecretRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $MigratedSecretsTable createAlias(String alias) {
    return $MigratedSecretsTable(attachedDatabase, alias);
  }
}

class MigratedSecretRow extends DataClass implements Insertable<MigratedSecretRow> {
  /// 原 app_config 键名（含 `secret.` 前缀，如 `secret.llm.api_key`）。
  final String id;

  /// 原键的明文值。
  final String value;
  const MigratedSecretRow({required this.id, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['value'] = Variable<String>(value);
    return map;
  }

  MigratedSecretsCompanion toCompanion(bool nullToAbsent) {
    return MigratedSecretsCompanion(id: Value(id), value: Value(value));
  }

  factory MigratedSecretRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MigratedSecretRow(
      id: serializer.fromJson<String>(json['id']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'value': serializer.toJson<String>(value),
    };
  }

  MigratedSecretRow copyWith({String? id, String? value}) =>
      MigratedSecretRow(id: id ?? this.id, value: value ?? this.value);
  MigratedSecretRow copyWithCompanion(MigratedSecretsCompanion data) {
    return MigratedSecretRow(
      id: data.id.present ? data.id.value : this.id,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MigratedSecretRow(')
          ..write('id: $id, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MigratedSecretRow && other.id == this.id && other.value == this.value);
}

class MigratedSecretsCompanion extends UpdateCompanion<MigratedSecretRow> {
  final Value<String> id;
  final Value<String> value;
  final Value<int> rowid;
  const MigratedSecretsCompanion({
    this.id = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MigratedSecretsCompanion.insert({
    required String id,
    required String value,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       value = Value(value);
  static Insertable<MigratedSecretRow> custom({
    Expression<String>? id,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MigratedSecretsCompanion copyWith({Value<String>? id, Value<String>? value, Value<int>? rowid}) {
    return MigratedSecretsCompanion(
      id: id ?? this.id,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MigratedSecretsCompanion(')
          ..write('id: $id, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$EchoDatabase extends GeneratedDatabase {
  _$EchoDatabase(QueryExecutor e) : super(e);
  $EchoDatabaseManager get managers => $EchoDatabaseManager(this);
  late final $RecordingsTable recordings = $RecordingsTable(this);
  late final $UtterancesTable utterances = $UtterancesTable(this);
  late final $SummariesTable summaries = $SummariesTable(this);
  late final $WeeklySummariesTable weeklySummaries = $WeeklySummariesTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  late final $AppConfigEntriesTable appConfigEntries = $AppConfigEntriesTable(this);
  late final $MigratedSecretsTable migratedSecrets = $MigratedSecretsTable(this);
  late final Index idxRecordingsStartedAt = Index(
    'idx_recordings_started_at',
    'CREATE INDEX idx_recordings_started_at ON recordings (started_at_ms)',
  );
  late final Index idxRecordingsStatus = Index(
    'idx_recordings_status',
    'CREATE INDEX idx_recordings_status ON recordings (status)',
  );
  late final Index idxRecordingsTriage = Index(
    'idx_recordings_triage',
    'CREATE INDEX idx_recordings_triage ON recordings (triage)',
  );
  late final Index idxUtterancesRecording = Index(
    'idx_utterances_recording',
    'CREATE INDEX idx_utterances_recording ON utterances (recording_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    recordings,
    utterances,
    summaries,
    weeklySummaries,
    settings,
    appConfigEntries,
    migratedSecrets,
    idxRecordingsStartedAt,
    idxRecordingsStatus,
    idxRecordingsTriage,
    idxUtterancesRecording,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName('recordings', limitUpdateKind: UpdateKind.delete),
      result: [TableUpdate('utterances', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$RecordingsTableCreateCompanionBuilder = RecordingsCompanion Function({
  required String id,
  required int startedAtMs,
  required int durationMs,
  required String rawPath,
  Value<String?> denoisedPath,
  required ProcessingStatus status,
  Value<String?> error,
  Value<TriageStatus> triage,
  Value<String?> triageNote,
  Value<int?> trashedAtMs,
  Value<int?> trashRetentionDays,
  Value<String?> title,
  Value<int> rowid,
});
typedef $$RecordingsTableUpdateCompanionBuilder = RecordingsCompanion Function({
  Value<String> id,
  Value<int> startedAtMs,
  Value<int> durationMs,
  Value<String> rawPath,
  Value<String?> denoisedPath,
  Value<ProcessingStatus> status,
  Value<String?> error,
  Value<TriageStatus> triage,
  Value<String?> triageNote,
  Value<int?> trashedAtMs,
  Value<int?> trashRetentionDays,
  Value<String?> title,
  Value<int> rowid,
});

final class $$RecordingsTableReferences
    extends BaseReferences<_$EchoDatabase, $RecordingsTable, RecordingRow> {
  $$RecordingsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$UtterancesTable, List<UtteranceRow>> _utterancesRefsTable(
    _$EchoDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.utterances,
    aliasName: 'recordings__id__utterances__recording_id',
  );

  $$UtterancesTableProcessedTableManager get utterancesRefs {
    final manager = $$UtterancesTableTableManager(
      $_db,
      $_db.utterances,
    ).filter((f) => f.recordingId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_utterancesRefsTable($_db));
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$RecordingsTableFilterComposer extends Composer<_$EchoDatabase, $RecordingsTable> {
  $$RecordingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startedAtMs =>
      $composableBuilder(column: $table.startedAtMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get rawPath =>
      $composableBuilder(column: $table.rawPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get denoisedPath =>
      $composableBuilder(column: $table.denoisedPath, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<ProcessingStatus, ProcessingStatus, int> get status =>
      $composableBuilder(
        column: $table.status,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<TriageStatus, TriageStatus, int> get triage => $composableBuilder(
    column: $table.triage,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get triageNote =>
      $composableBuilder(column: $table.triageNote, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get trashedAtMs =>
      $composableBuilder(column: $table.trashedAtMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get trashRetentionDays => $composableBuilder(
    column: $table.trashRetentionDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnFilters(column));

  Expression<bool> utterancesRefs(Expression<bool> Function($$UtterancesTableFilterComposer f) f) {
    final $$UtterancesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.utterances,
      getReferencedColumn: (t) => t.recordingId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$UtterancesTableFilterComposer(
            $db: $db,
            $table: $db.utterances,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecordingsTableOrderingComposer extends Composer<_$EchoDatabase, $RecordingsTable> {
  $$RecordingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startedAtMs =>
      $composableBuilder(column: $table.startedAtMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get rawPath =>
      $composableBuilder(column: $table.rawPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get denoisedPath =>
      $composableBuilder(column: $table.denoisedPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get triage =>
      $composableBuilder(column: $table.triage, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get triageNote =>
      $composableBuilder(column: $table.triageNote, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get trashedAtMs =>
      $composableBuilder(column: $table.trashedAtMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get trashRetentionDays => $composableBuilder(
    column: $table.trashRetentionDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnOrderings(column));
}

class $$RecordingsTableAnnotationComposer extends Composer<_$EchoDatabase, $RecordingsTable> {
  $$RecordingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get startedAtMs =>
      $composableBuilder(column: $table.startedAtMs, builder: (column) => column);

  GeneratedColumn<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => column);

  GeneratedColumn<String> get rawPath =>
      $composableBuilder(column: $table.rawPath, builder: (column) => column);

  GeneratedColumn<String> get denoisedPath =>
      $composableBuilder(column: $table.denoisedPath, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ProcessingStatus, int> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumnWithTypeConverter<TriageStatus, int> get triage =>
      $composableBuilder(column: $table.triage, builder: (column) => column);

  GeneratedColumn<String> get triageNote =>
      $composableBuilder(column: $table.triageNote, builder: (column) => column);

  GeneratedColumn<int> get trashedAtMs =>
      $composableBuilder(column: $table.trashedAtMs, builder: (column) => column);

  GeneratedColumn<int> get trashRetentionDays =>
      $composableBuilder(column: $table.trashRetentionDays, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  Expression<T> utterancesRefs<T extends Object>(
    Expression<T> Function($$UtterancesTableAnnotationComposer a) f,
  ) {
    final $$UtterancesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.utterances,
      getReferencedColumn: (t) => t.recordingId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$UtterancesTableAnnotationComposer(
            $db: $db,
            $table: $db.utterances,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecordingsTableTableManager
    extends
        RootTableManager<
          _$EchoDatabase,
          $RecordingsTable,
          RecordingRow,
          $$RecordingsTableFilterComposer,
          $$RecordingsTableOrderingComposer,
          $$RecordingsTableAnnotationComposer,
          $$RecordingsTableCreateCompanionBuilder,
          $$RecordingsTableUpdateCompanionBuilder,
          (RecordingRow, $$RecordingsTableReferences),
          RecordingRow,
          PrefetchHooks Function({bool utterancesRefs})
        > {
  $$RecordingsTableTableManager(_$EchoDatabase db, $RecordingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$RecordingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$RecordingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> startedAtMs = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String> rawPath = const Value.absent(),
                Value<String?> denoisedPath = const Value.absent(),
                Value<ProcessingStatus> status = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<TriageStatus> triage = const Value.absent(),
                Value<String?> triageNote = const Value.absent(),
                Value<int?> trashedAtMs = const Value.absent(),
                Value<int?> trashRetentionDays = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordingsCompanion(
                id: id,
                startedAtMs: startedAtMs,
                durationMs: durationMs,
                rawPath: rawPath,
                denoisedPath: denoisedPath,
                status: status,
                error: error,
                triage: triage,
                triageNote: triageNote,
                trashedAtMs: trashedAtMs,
                trashRetentionDays: trashRetentionDays,
                title: title,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int startedAtMs,
                required int durationMs,
                required String rawPath,
                Value<String?> denoisedPath = const Value.absent(),
                required ProcessingStatus status,
                Value<String?> error = const Value.absent(),
                Value<TriageStatus> triage = const Value.absent(),
                Value<String?> triageNote = const Value.absent(),
                Value<int?> trashedAtMs = const Value.absent(),
                Value<int?> trashRetentionDays = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordingsCompanion.insert(
                id: id,
                startedAtMs: startedAtMs,
                durationMs: durationMs,
                rawPath: rawPath,
                denoisedPath: denoisedPath,
                status: status,
                error: error,
                triage: triage,
                triageNote: triageNote,
                trashedAtMs: trashedAtMs,
                trashRetentionDays: trashRetentionDays,
                title: title,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordingsTable, RecordingRow>(table),
                  $$RecordingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({utterancesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (utterancesRefs) db.utterances],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (utterancesRefs)
                    await $_getPrefetchedData<RecordingRow, $RecordingsTable, UtteranceRow>(
                      currentTable: table,
                      referencedTable: $$RecordingsTableReferences._utterancesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$RecordingsTableReferences(db, table, p0).utterancesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.recordingId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$RecordingsTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoDatabase,
      $RecordingsTable,
      RecordingRow,
      $$RecordingsTableFilterComposer,
      $$RecordingsTableOrderingComposer,
      $$RecordingsTableAnnotationComposer,
      $$RecordingsTableCreateCompanionBuilder,
      $$RecordingsTableUpdateCompanionBuilder,
      (RecordingRow, $$RecordingsTableReferences),
      RecordingRow,
      PrefetchHooks Function({bool utterancesRefs})
    >;
typedef $$UtterancesTableCreateCompanionBuilder = UtterancesCompanion Function({
  required String recordingId,
  required int idx,
  required int startMs,
  required int endMs,
  required String body,
  Value<int?> speaker,
  Value<int> rowid,
});
typedef $$UtterancesTableUpdateCompanionBuilder = UtterancesCompanion Function({
  Value<String> recordingId,
  Value<int> idx,
  Value<int> startMs,
  Value<int> endMs,
  Value<String> body,
  Value<int?> speaker,
  Value<int> rowid,
});

final class $$UtterancesTableReferences
    extends BaseReferences<_$EchoDatabase, $UtterancesTable, UtteranceRow> {
  $$UtterancesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RecordingsTable _recordingIdTable(_$EchoDatabase db) =>
      db.recordings.createAlias('utterances__recording_id__recordings__id');

  $$RecordingsTableProcessedTableManager get recordingId {
    final $_column = $_itemColumn<String>('recording_id')!;

    final manager = $$RecordingsTableTableManager(
      $_db,
      $_db.recordings,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$UtterancesTableFilterComposer extends Composer<_$EchoDatabase, $UtterancesTable> {
  $$UtterancesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get idx =>
      $composableBuilder(column: $table.idx, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get endMs =>
      $composableBuilder(column: $table.endMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get speaker =>
      $composableBuilder(column: $table.speaker, builder: (column) => ColumnFilters(column));

  $$RecordingsTableFilterComposer get recordingId {
    final $$RecordingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$RecordingsTableFilterComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$UtterancesTableOrderingComposer extends Composer<_$EchoDatabase, $UtterancesTable> {
  $$UtterancesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get idx =>
      $composableBuilder(column: $table.idx, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get endMs =>
      $composableBuilder(column: $table.endMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get speaker =>
      $composableBuilder(column: $table.speaker, builder: (column) => ColumnOrderings(column));

  $$RecordingsTableOrderingComposer get recordingId {
    final $$RecordingsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$RecordingsTableOrderingComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$UtterancesTableAnnotationComposer extends Composer<_$EchoDatabase, $UtterancesTable> {
  $$UtterancesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get idx =>
      $composableBuilder(column: $table.idx, builder: (column) => column);

  GeneratedColumn<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => column);

  GeneratedColumn<int> get endMs =>
      $composableBuilder(column: $table.endMs, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<int> get speaker =>
      $composableBuilder(column: $table.speaker, builder: (column) => column);

  $$RecordingsTableAnnotationComposer get recordingId {
    final $$RecordingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordingId,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$RecordingsTableAnnotationComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$UtterancesTableTableManager
    extends
        RootTableManager<
          _$EchoDatabase,
          $UtterancesTable,
          UtteranceRow,
          $$UtterancesTableFilterComposer,
          $$UtterancesTableOrderingComposer,
          $$UtterancesTableAnnotationComposer,
          $$UtterancesTableCreateCompanionBuilder,
          $$UtterancesTableUpdateCompanionBuilder,
          (UtteranceRow, $$UtterancesTableReferences),
          UtteranceRow,
          PrefetchHooks Function({bool recordingId})
        > {
  $$UtterancesTableTableManager(_$EchoDatabase db, $UtterancesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$UtterancesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$UtterancesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UtterancesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> recordingId = const Value.absent(),
                Value<int> idx = const Value.absent(),
                Value<int> startMs = const Value.absent(),
                Value<int> endMs = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int?> speaker = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UtterancesCompanion(
                recordingId: recordingId,
                idx: idx,
                startMs: startMs,
                endMs: endMs,
                body: body,
                speaker: speaker,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String recordingId,
                required int idx,
                required int startMs,
                required int endMs,
                required String body,
                Value<int?> speaker = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UtterancesCompanion.insert(
                recordingId: recordingId,
                idx: idx,
                startMs: startMs,
                endMs: endMs,
                body: body,
                speaker: speaker,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UtterancesTable, UtteranceRow>(table),
                  $$UtterancesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordingId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (recordingId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.recordingId,
                        referencedTable: $$UtterancesTableReferences._recordingIdTable(db),
                        referencedColumn: $$UtterancesTableReferences._recordingIdTable(db).id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$UtterancesTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoDatabase,
      $UtterancesTable,
      UtteranceRow,
      $$UtterancesTableFilterComposer,
      $$UtterancesTableOrderingComposer,
      $$UtterancesTableAnnotationComposer,
      $$UtterancesTableCreateCompanionBuilder,
      $$UtterancesTableUpdateCompanionBuilder,
      (UtteranceRow, $$UtterancesTableReferences),
      UtteranceRow,
      PrefetchHooks Function({bool recordingId})
    >;
typedef $$SummariesTableCreateCompanionBuilder = SummariesCompanion Function({
  required String day,
  required String markdown,
  required int generatedAtMs,
  required String model,
  Value<String?> localPath,
  Value<String?> feishuDocUrl,
  Value<int> rowid,
});
typedef $$SummariesTableUpdateCompanionBuilder = SummariesCompanion Function({
  Value<String> day,
  Value<String> markdown,
  Value<int> generatedAtMs,
  Value<String> model,
  Value<String?> localPath,
  Value<String?> feishuDocUrl,
  Value<int> rowid,
});

class $$SummariesTableFilterComposer extends Composer<_$EchoDatabase, $SummariesTable> {
  $$SummariesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get markdown =>
      $composableBuilder(column: $table.markdown, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get generatedAtMs =>
      $composableBuilder(column: $table.generatedAtMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get feishuDocUrl =>
      $composableBuilder(column: $table.feishuDocUrl, builder: (column) => ColumnFilters(column));
}

class $$SummariesTableOrderingComposer extends Composer<_$EchoDatabase, $SummariesTable> {
  $$SummariesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get markdown =>
      $composableBuilder(column: $table.markdown, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get generatedAtMs => $composableBuilder(
    column: $table.generatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get feishuDocUrl =>
      $composableBuilder(column: $table.feishuDocUrl, builder: (column) => ColumnOrderings(column));
}

class $$SummariesTableAnnotationComposer extends Composer<_$EchoDatabase, $SummariesTable> {
  $$SummariesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get markdown =>
      $composableBuilder(column: $table.markdown, builder: (column) => column);

  GeneratedColumn<int> get generatedAtMs =>
      $composableBuilder(column: $table.generatedAtMs, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<String> get feishuDocUrl =>
      $composableBuilder(column: $table.feishuDocUrl, builder: (column) => column);
}

class $$SummariesTableTableManager
    extends
        RootTableManager<
          _$EchoDatabase,
          $SummariesTable,
          SummaryRow,
          $$SummariesTableFilterComposer,
          $$SummariesTableOrderingComposer,
          $$SummariesTableAnnotationComposer,
          $$SummariesTableCreateCompanionBuilder,
          $$SummariesTableUpdateCompanionBuilder,
          (SummaryRow, BaseReferences<_$EchoDatabase, $SummariesTable, SummaryRow>),
          SummaryRow,
          PrefetchHooks Function()
        > {
  $$SummariesTableTableManager(_$EchoDatabase db, $SummariesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SummariesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SummariesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SummariesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> day = const Value.absent(),
                Value<String> markdown = const Value.absent(),
                Value<int> generatedAtMs = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String?> feishuDocUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummariesCompanion(
                day: day,
                markdown: markdown,
                generatedAtMs: generatedAtMs,
                model: model,
                localPath: localPath,
                feishuDocUrl: feishuDocUrl,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String day,
                required String markdown,
                required int generatedAtMs,
                required String model,
                Value<String?> localPath = const Value.absent(),
                Value<String?> feishuDocUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummariesCompanion.insert(
                day: day,
                markdown: markdown,
                generatedAtMs: generatedAtMs,
                model: model,
                localPath: localPath,
                feishuDocUrl: feishuDocUrl,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SummariesTable, SummaryRow>(table),
                  BaseReferences<_$EchoDatabase, $SummariesTable, SummaryRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SummariesTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoDatabase,
      $SummariesTable,
      SummaryRow,
      $$SummariesTableFilterComposer,
      $$SummariesTableOrderingComposer,
      $$SummariesTableAnnotationComposer,
      $$SummariesTableCreateCompanionBuilder,
      $$SummariesTableUpdateCompanionBuilder,
      (SummaryRow, BaseReferences<_$EchoDatabase, $SummariesTable, SummaryRow>),
      SummaryRow,
      PrefetchHooks Function()
    >;
typedef $$WeeklySummariesTableCreateCompanionBuilder = WeeklySummariesCompanion Function({
  required String weekStart,
  required String markdown,
  required int generatedAtMs,
  required String model,
  Value<String?> localPath,
  Value<String?> feishuDocUrl,
  Value<int> rowid,
});
typedef $$WeeklySummariesTableUpdateCompanionBuilder = WeeklySummariesCompanion Function({
  Value<String> weekStart,
  Value<String> markdown,
  Value<int> generatedAtMs,
  Value<String> model,
  Value<String?> localPath,
  Value<String?> feishuDocUrl,
  Value<int> rowid,
});

class $$WeeklySummariesTableFilterComposer extends Composer<_$EchoDatabase, $WeeklySummariesTable> {
  $$WeeklySummariesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get weekStart =>
      $composableBuilder(column: $table.weekStart, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get markdown =>
      $composableBuilder(column: $table.markdown, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get generatedAtMs =>
      $composableBuilder(column: $table.generatedAtMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get feishuDocUrl =>
      $composableBuilder(column: $table.feishuDocUrl, builder: (column) => ColumnFilters(column));
}

class $$WeeklySummariesTableOrderingComposer
    extends Composer<_$EchoDatabase, $WeeklySummariesTable> {
  $$WeeklySummariesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get weekStart =>
      $composableBuilder(column: $table.weekStart, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get markdown =>
      $composableBuilder(column: $table.markdown, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get generatedAtMs => $composableBuilder(
    column: $table.generatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get feishuDocUrl =>
      $composableBuilder(column: $table.feishuDocUrl, builder: (column) => ColumnOrderings(column));
}

class $$WeeklySummariesTableAnnotationComposer
    extends Composer<_$EchoDatabase, $WeeklySummariesTable> {
  $$WeeklySummariesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get weekStart =>
      $composableBuilder(column: $table.weekStart, builder: (column) => column);

  GeneratedColumn<String> get markdown =>
      $composableBuilder(column: $table.markdown, builder: (column) => column);

  GeneratedColumn<int> get generatedAtMs =>
      $composableBuilder(column: $table.generatedAtMs, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<String> get feishuDocUrl =>
      $composableBuilder(column: $table.feishuDocUrl, builder: (column) => column);
}

class $$WeeklySummariesTableTableManager
    extends
        RootTableManager<
          _$EchoDatabase,
          $WeeklySummariesTable,
          WeeklySummaryRow,
          $$WeeklySummariesTableFilterComposer,
          $$WeeklySummariesTableOrderingComposer,
          $$WeeklySummariesTableAnnotationComposer,
          $$WeeklySummariesTableCreateCompanionBuilder,
          $$WeeklySummariesTableUpdateCompanionBuilder,
          (
            WeeklySummaryRow,
            BaseReferences<_$EchoDatabase, $WeeklySummariesTable, WeeklySummaryRow>,
          ),
          WeeklySummaryRow,
          PrefetchHooks Function()
        > {
  $$WeeklySummariesTableTableManager(_$EchoDatabase db, $WeeklySummariesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WeeklySummariesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WeeklySummariesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WeeklySummariesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> weekStart = const Value.absent(),
                Value<String> markdown = const Value.absent(),
                Value<int> generatedAtMs = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String?> feishuDocUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WeeklySummariesCompanion(
                weekStart: weekStart,
                markdown: markdown,
                generatedAtMs: generatedAtMs,
                model: model,
                localPath: localPath,
                feishuDocUrl: feishuDocUrl,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String weekStart,
                required String markdown,
                required int generatedAtMs,
                required String model,
                Value<String?> localPath = const Value.absent(),
                Value<String?> feishuDocUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WeeklySummariesCompanion.insert(
                weekStart: weekStart,
                markdown: markdown,
                generatedAtMs: generatedAtMs,
                model: model,
                localPath: localPath,
                feishuDocUrl: feishuDocUrl,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WeeklySummariesTable, WeeklySummaryRow>(table),
                  BaseReferences<_$EchoDatabase, $WeeklySummariesTable, WeeklySummaryRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WeeklySummariesTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoDatabase,
      $WeeklySummariesTable,
      WeeklySummaryRow,
      $$WeeklySummariesTableFilterComposer,
      $$WeeklySummariesTableOrderingComposer,
      $$WeeklySummariesTableAnnotationComposer,
      $$WeeklySummariesTableCreateCompanionBuilder,
      $$WeeklySummariesTableUpdateCompanionBuilder,
      (WeeklySummaryRow, BaseReferences<_$EchoDatabase, $WeeklySummariesTable, WeeklySummaryRow>),
      WeeklySummaryRow,
      PrefetchHooks Function()
    >;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  Value<int> id,
  required String payload,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<int> id,
  Value<String> payload,
});

class $$SettingsTableFilterComposer extends Composer<_$EchoDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => ColumnFilters(column));
}

class $$SettingsTableOrderingComposer extends Composer<_$EchoDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => ColumnOrderings(column));
}

class $$SettingsTableAnnotationComposer extends Composer<_$EchoDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$EchoDatabase,
          $SettingsTable,
          SettingsRow,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (SettingsRow, BaseReferences<_$EchoDatabase, $SettingsTable, SettingsRow>),
          SettingsRow,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$EchoDatabase db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> payload = const Value.absent(),
          }) => SettingsCompanion(id: id, payload: payload),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String payload,
          }) => SettingsCompanion.insert(id: id, payload: payload),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, SettingsRow>(table),
                  BaseReferences<_$EchoDatabase, $SettingsTable, SettingsRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoDatabase,
      $SettingsTable,
      SettingsRow,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (SettingsRow, BaseReferences<_$EchoDatabase, $SettingsTable, SettingsRow>),
      SettingsRow,
      PrefetchHooks Function()
    >;
typedef $$AppConfigEntriesTableCreateCompanionBuilder = AppConfigEntriesCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$AppConfigEntriesTableUpdateCompanionBuilder = AppConfigEntriesCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$AppConfigEntriesTableFilterComposer
    extends Composer<_$EchoDatabase, $AppConfigEntriesTable> {
  $$AppConfigEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$AppConfigEntriesTableOrderingComposer
    extends Composer<_$EchoDatabase, $AppConfigEntriesTable> {
  $$AppConfigEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$AppConfigEntriesTableAnnotationComposer
    extends Composer<_$EchoDatabase, $AppConfigEntriesTable> {
  $$AppConfigEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppConfigEntriesTableTableManager
    extends
        RootTableManager<
          _$EchoDatabase,
          $AppConfigEntriesTable,
          AppConfigRow,
          $$AppConfigEntriesTableFilterComposer,
          $$AppConfigEntriesTableOrderingComposer,
          $$AppConfigEntriesTableAnnotationComposer,
          $$AppConfigEntriesTableCreateCompanionBuilder,
          $$AppConfigEntriesTableUpdateCompanionBuilder,
          (AppConfigRow, BaseReferences<_$EchoDatabase, $AppConfigEntriesTable, AppConfigRow>),
          AppConfigRow,
          PrefetchHooks Function()
        > {
  $$AppConfigEntriesTableTableManager(_$EchoDatabase db, $AppConfigEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppConfigEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppConfigEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppConfigEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppConfigEntriesCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => AppConfigEntriesCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppConfigEntriesTable, AppConfigRow>(table),
                  BaseReferences<_$EchoDatabase, $AppConfigEntriesTable, AppConfigRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppConfigEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoDatabase,
      $AppConfigEntriesTable,
      AppConfigRow,
      $$AppConfigEntriesTableFilterComposer,
      $$AppConfigEntriesTableOrderingComposer,
      $$AppConfigEntriesTableAnnotationComposer,
      $$AppConfigEntriesTableCreateCompanionBuilder,
      $$AppConfigEntriesTableUpdateCompanionBuilder,
      (AppConfigRow, BaseReferences<_$EchoDatabase, $AppConfigEntriesTable, AppConfigRow>),
      AppConfigRow,
      PrefetchHooks Function()
    >;
typedef $$MigratedSecretsTableCreateCompanionBuilder = MigratedSecretsCompanion Function({
  required String id,
  required String value,
  Value<int> rowid,
});
typedef $$MigratedSecretsTableUpdateCompanionBuilder = MigratedSecretsCompanion Function({
  Value<String> id,
  Value<String> value,
  Value<int> rowid,
});

class $$MigratedSecretsTableFilterComposer extends Composer<_$EchoDatabase, $MigratedSecretsTable> {
  $$MigratedSecretsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$MigratedSecretsTableOrderingComposer
    extends Composer<_$EchoDatabase, $MigratedSecretsTable> {
  $$MigratedSecretsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$MigratedSecretsTableAnnotationComposer
    extends Composer<_$EchoDatabase, $MigratedSecretsTable> {
  $$MigratedSecretsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$MigratedSecretsTableTableManager
    extends
        RootTableManager<
          _$EchoDatabase,
          $MigratedSecretsTable,
          MigratedSecretRow,
          $$MigratedSecretsTableFilterComposer,
          $$MigratedSecretsTableOrderingComposer,
          $$MigratedSecretsTableAnnotationComposer,
          $$MigratedSecretsTableCreateCompanionBuilder,
          $$MigratedSecretsTableUpdateCompanionBuilder,
          (
            MigratedSecretRow,
            BaseReferences<_$EchoDatabase, $MigratedSecretsTable, MigratedSecretRow>,
          ),
          MigratedSecretRow,
          PrefetchHooks Function()
        > {
  $$MigratedSecretsTableTableManager(_$EchoDatabase db, $MigratedSecretsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MigratedSecretsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MigratedSecretsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MigratedSecretsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => MigratedSecretsCompanion(id: id, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String id,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => MigratedSecretsCompanion.insert(id: id, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MigratedSecretsTable, MigratedSecretRow>(table),
                  BaseReferences<_$EchoDatabase, $MigratedSecretsTable, MigratedSecretRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MigratedSecretsTableProcessedTableManager =
    ProcessedTableManager<
      _$EchoDatabase,
      $MigratedSecretsTable,
      MigratedSecretRow,
      $$MigratedSecretsTableFilterComposer,
      $$MigratedSecretsTableOrderingComposer,
      $$MigratedSecretsTableAnnotationComposer,
      $$MigratedSecretsTableCreateCompanionBuilder,
      $$MigratedSecretsTableUpdateCompanionBuilder,
      (MigratedSecretRow, BaseReferences<_$EchoDatabase, $MigratedSecretsTable, MigratedSecretRow>),
      MigratedSecretRow,
      PrefetchHooks Function()
    >;

class $EchoDatabaseManager {
  final _$EchoDatabase _db;
  $EchoDatabaseManager(this._db);
  $$RecordingsTableTableManager get recordings =>
      $$RecordingsTableTableManager(_db, _db.recordings);
  $$UtterancesTableTableManager get utterances =>
      $$UtterancesTableTableManager(_db, _db.utterances);
  $$SummariesTableTableManager get summaries => $$SummariesTableTableManager(_db, _db.summaries);
  $$WeeklySummariesTableTableManager get weeklySummaries =>
      $$WeeklySummariesTableTableManager(_db, _db.weeklySummaries);
  $$SettingsTableTableManager get settings => $$SettingsTableTableManager(_db, _db.settings);
  $$AppConfigEntriesTableTableManager get appConfigEntries =>
      $$AppConfigEntriesTableTableManager(_db, _db.appConfigEntries);
  $$MigratedSecretsTableTableManager get migratedSecrets =>
      $$MigratedSecretsTableTableManager(_db, _db.migratedSecrets);
}
