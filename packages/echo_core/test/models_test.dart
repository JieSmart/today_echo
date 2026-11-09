/// 领域模型与配置的单元测试：id 生成、时长换算、设置的 JSON 往返与容错。
library;

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

void main() {
  group('Recording', () {
    test('idFor 生成可排序、补零的 id', () {
      expect(Recording.idFor(DateTime(2026, 1, 2, 3, 4, 5, 6)), '20260102-030405-006');
    });

    test('endedAt = startedAt + duration', () {
      final r = Recording(
        id: 'x',
        startedAt: DateTime(2026, 10, 12, 9),
        duration: const Duration(minutes: 3),
        rawPath: '/a.wav',
      );
      expect(r.endedAt, DateTime(2026, 10, 12, 9, 3));
    });

    test('copyWith 只改指定字段，error 未传时保留，clearError 才清空', () {
      final r = Recording(
        id: 'x',
        startedAt: DateTime(2026),
        duration: Duration.zero,
        rawPath: '/a.wav',
        status: ProcessingStatus.failed,
        error: 'boom',
      );
      final r2 = r.copyWith(status: ProcessingStatus.recorded);
      expect(r2.status, ProcessingStatus.recorded);
      expect(r2.error, 'boom');
      expect(r2.rawPath, '/a.wav');
      final r3 = r.copyWith(status: ProcessingStatus.recorded, clearError: true);
      expect(r3.error, isNull);
    });
  });

  group('TriageVerdict.status 映射（宁可慢一步，也不误删）', () {
    test('yes → confirmed', () {
      expect(TriageVerdict.yes.status, TriageStatus.confirmed);
    });

    test('no → rejected', () {
      expect(TriageVerdict.no.status, TriageStatus.rejected);
    });

    test('maybe 与 unknown 都暂存为 pending，绝不落 rejected', () {
      expect(TriageVerdict.maybe.status, TriageStatus.pending);
      expect(TriageVerdict.unknown.status, TriageStatus.pending);
    });
  });

  group('Recording.trashSchedule', () {
    final trashedAt = DateTime(2026, 10, 1, 9);

    Recording rejectedRecording({int? retentionDays}) => Recording(
      id: 'x',
      startedAt: trashedAt,
      duration: Duration.zero,
      rawPath: '/a.wav',
      status: ProcessingStatus.completed,
      triage: TriageStatus.rejected,
      trashedAt: trashedAt,
      trashRetentionDays: retentionDays,
    );

    test('rejected 且有 trashedAt 时给出到期信息', () {
      final schedule = rejectedRecording(retentionDays: 7).trashSchedule!;
      expect(schedule.trashedAt, trashedAt);
      expect(schedule.retentionDays, 7);
      expect(schedule.expiresAt, trashedAt.add(const Duration(days: 7)));
    });

    test('trashRetentionDays 为 null 时按 30 天兜底', () {
      expect(rejectedRecording().trashSchedule!.retentionDays, 30);
    });

    test('triage 非 rejected 时即使 trashedAt 残留也不算数（恢复/改判后）', () {
      // 恢复回 pending：trashedAt 残留不构成到期计划。
      final recovered = rejectedRecording().copyWith(triage: TriageStatus.pending);
      expect(recovered.trashSchedule, isNull);
      // copyWith 未清 trashedAt 本身，但 getter 不认。
      expect(recovered.trashedAt, isNotNull);
    });

    test('trashedAt 为 null 时（从未进过最近删除）无到期信息', () {
      final r = Recording(
        id: 'x',
        startedAt: trashedAt,
        duration: Duration.zero,
        rawPath: '/a.wav',
        triage: TriageStatus.rejected,
      );
      expect(r.trashSchedule, isNull);
    });
  });

  group('TrashSchedule 倒计时', () {
    test('daysLeft：还剩整 2 天 → 2；还剩 1 秒 → 1（不足一天按一天）；已过期 → 0', () {
      final now = DateTime(2026, 10, 13, 9);
      DateTime trashedDaysBefore(int days) => now.subtract(Duration(days: days));

      // 保留 5 天，3 天前进的 → 还剩整 2 天。
      final two = TrashSchedule(trashedAt: trashedDaysBefore(3), retentionDays: 5);
      expect(two.daysLeftAt(now), 2);

      // 还剩恰好 1 秒 → 按 1 天（到期时刻 = now + 1 秒）。
      final one = TrashSchedule(
        trashedAt: now.add(const Duration(seconds: 1)).subtract(const Duration(days: 5)),
        retentionDays: 5,
      );
      expect(one.daysLeftAt(now), 1);

      // 已到期 1 秒 → 0。
      final expired = TrashSchedule(
        trashedAt: now.subtract(const Duration(days: 5, seconds: 1)),
        retentionDays: 5,
      );
      expect(expired.daysLeftAt(now), 0);
    });

    test('fractionLeft：刚开始 1 → 过半 0.5 → 到期 0，并 clamp 到 0..1', () {
      final now = DateTime(2026, 10, 13, 9);
      final trashedAt = now.subtract(const Duration(days: 5));

      // 保留 10 天、刚进 5 天 → 剩一半。
      final fresh = TrashSchedule(trashedAt: trashedAt, retentionDays: 10);
      expect(fresh.fractionLeftAt(now), closeTo(0.5, 1e-9));

      // 刚进 1 秒、保留 10 天 → 接近 1。
      final justTrashed = TrashSchedule(
        trashedAt: now.subtract(const Duration(seconds: 1)),
        retentionDays: 10,
      );
      expect(justTrashed.fractionLeftAt(now), greaterThan(0.99));

      // 已到期 → 0。
      final expired = TrashSchedule(trashedAt: trashedAt, retentionDays: 3);
      expect(expired.fractionLeftAt(now), 0.0);
    });
  });

  group('Recording.copyWith 三分类元数据', () {
    Recording trashed() => Recording(
      id: 'x',
      startedAt: DateTime(2026),
      duration: Duration.zero,
      rawPath: '/a.wav',
      status: ProcessingStatus.completed,
      triage: TriageStatus.rejected,
      triageNote: '判定第 1 次请求失败',
      trashedAt: DateTime(2026, 10, 1),
      trashRetentionDays: 7,
      title: '晨会对齐',
    );

    test('clearTriageMeta 清空 triageNote/trashedAt/trashRetentionDays（恢复时用）', () {
      final recovered = trashed().copyWith(triage: TriageStatus.pending, clearTriageMeta: true);
      expect(recovered.triage, TriageStatus.pending);
      expect(recovered.triageNote, isNull);
      expect(recovered.trashedAt, isNull);
      expect(recovered.trashRetentionDays, isNull);
      // 其余字段保留。
      expect(recovered.title, '晨会对齐');
      expect(recovered.status, ProcessingStatus.completed);
    });

    test('未传 triageNote 时保留原值；显式传入时覆盖', () {
      final kept = trashed().copyWith(triage: TriageStatus.confirmed);
      expect(kept.triageNote, '判定第 1 次请求失败');
      final replaced = trashed().copyWith(triageNote: '用户手动改判');
      expect(replaced.triageNote, '用户手动改判');
    });

    test('copyWith 不传 trash 字段时原样保留（非 clear 模式下不丢最近删除信息）', () {
      final same = trashed().copyWith(status: ProcessingStatus.completed);
      expect(same.trashedAt, DateTime(2026, 10, 1));
      expect(same.trashRetentionDays, 7);
    });

    test('copyWith 未传 error 时保留原值；clearError 才清空', () {
      final withError = Recording(
        id: 'r',
        startedAt: DateTime(2026, 10, 12, 9),
        duration: const Duration(minutes: 1),
        error: '降噪失败：模型缺失',
      );
      // 归置更新（确认/改判）不应抹掉「降噪失败」说明。
      expect(withError.copyWith(triage: TriageStatus.confirmed).error, '降噪失败：模型缺失');
      expect(withError.copyWith(clearError: true).error, isNull);
      expect(withError.copyWith(error: '转写失败').error, '转写失败');
    });
  });

  group('RecorderConfig', () {
    test('默认值符合需求', () {
      const c = RecorderConfig();
      expect(c.sampleRate, 16000);
      expect(c.silenceTimeout, const Duration(minutes: 3));
      expect(c.preRoll, const Duration(seconds: 5));
      expect(c.maxSegment, const Duration(minutes: 60));
    });

    test('samplesOf 按采样率换算', () {
      const c = RecorderConfig();
      expect(c.samplesOf(const Duration(seconds: 1)), 16000);
      expect(c.samplesOf(const Duration(milliseconds: 500)), 8000);
    });

    test('copyWith 修改静音超时', () {
      final c = const RecorderConfig().copyWith(silenceTimeout: const Duration(minutes: 2));
      expect(c.silenceTimeout, const Duration(minutes: 2));
      expect(c.preRoll, const Duration(seconds: 5));
    });
  });

  group('AppSettings', () {
    test('JSON 往返保持一致', () {
      const s = AppSettings(silenceTimeoutMinutes: 3, glossary: ['Flutter', 'sherpa-onnx']);
      final back = AppSettings.fromJson(s.toJson());
      expect(back.toJson(), s.toJson());
    });

    test('缺失或类型错误的字段回落到默认值', () {
      final s = AppSettings.fromJson({
        'summaryHour': 'oops',
        'glossary': [1, 'GLM'],
      });
      expect(s.summaryHour, 22);
      expect(s.glossary, ['GLM']);
      expect(s.silenceTimeoutMinutes, 3);
    });

    test('主色调变体：默认灯下誊写，JSON 往返保持所选变体', () {
      expect(const AppSettings().themeVariant, AppThemeVariant.lamp);

      const moon = AppSettings(themeVariant: AppThemeVariant.moon);
      final back = AppSettings.fromJson(moon.toJson());
      expect(back.themeVariant, AppThemeVariant.moon);
      expect(back.toJson()['themeVariant'], 'moon');
      expect(back, moon);
    });

    test('主色调变体：未知字符串回落到灯下誊写（升级/脏数据可读）', () {
      expect(AppThemeVariant.fromName('aurora'), AppThemeVariant.lamp);
      expect(AppThemeVariant.fromName(null), AppThemeVariant.lamp);
      expect(AppThemeVariant.fromName('moon'), AppThemeVariant.moon);
      expect(AppSettings.fromJson({'themeVariant': 'sepia'}).themeVariant, AppThemeVariant.lamp);
    });

    test('连续记录提醒开关：默认开，JSON 往返保持，老数据缺失回落到开', () {
      expect(const AppSettings().streakReminderEnabled, isTrue);

      const off = AppSettings(streakReminderEnabled: false);
      final back = AppSettings.fromJson(off.toJson());
      expect(back.streakReminderEnabled, isFalse);
      expect(back, off);

      // 老版本存档没有该字段：升级后默认开。
      expect(AppSettings.fromJson({'silenceTimeoutMinutes': 5}).streakReminderEnabled, isTrue);
      // 类型错误同样回落默认值。
      expect(AppSettings.fromJson({'streakReminderEnabled': 'yes'}).streakReminderEnabled, isTrue);
    });
  });

  test('Transcript.plainText 按行拼接', () {
    const t = Transcript(
      recordingId: 'r',
      utterances: [
        Utterance(start: Duration.zero, end: Duration(seconds: 1), text: '你好'),
        Utterance(start: Duration(seconds: 1), end: Duration(seconds: 2), text: 'world'),
      ],
    );
    expect(t.plainText, '你好\nworld');
  });

  test('AppIdentity 使用 cn.jiedev 前缀', () {
    expect(AppIdentity.org, 'cn.jiedev');
  });
}
