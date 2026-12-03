/// UI 外观偏好（`config/ui_prefs.json`）的读写。
///
/// 容错哲学与 `LlmConfigRepository` 对齐：文件缺失 / JSON 损坏 / 字段类型
/// 不符都回默认值（玻璃=standard、文字大小=null 跟随系统），绝不抛异常、
/// 绝不阻断启动；保存用原子写（先写 `.tmp` 再 rename 替换，断电不留截断
/// 的正文件）。读写归属 UI 层偏好服务（TECH §2.6，总指挥已批准触碰
/// services），dataRoot 从装配处（AppBootstrap）注入。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart' show EchoLog, EchoTag;
import 'package:echo_data/echo_data.dart' show EchoPaths;

/// 玻璃档位（UI.md §2.1：三档，双端默认 [standard]；[off] 时
/// PrismApp 不传 liquidGlass 即禁用玻璃）。
enum GlassMode { off, standard, ultra }

/// 外观偏好：玻璃档位 + 应用级文字大小（null = 跟随系统）。
final class UiPrefs {
  const UiPrefs({required this.glassMode, this.textScale});

  /// 零配置默认：玻璃 standard（拍板 2）、文字大小跟随系统（拍板 4）。
  const UiPrefs.defaults() : glassMode = GlassMode.standard, textScale = null;

  final GlassMode glassMode;

  /// 应用级文字缩放（PrismApp.textScale）；null = 跟随系统 textScaler。
  final double? textScale;

  UiPrefs copyWith({GlassMode? glassMode, double? textScale}) =>
      UiPrefs(glassMode: glassMode ?? this.glassMode, textScale: textScale ?? this.textScale);

  Map<String, Object?> toJson() => {
    'glass': glassMode.name,
    if (textScale != null) 'textScale': textScale,
  };

  /// 解析 JSON；缺失 / 未知档位一律回落默认（坏文件不阻断启动）。
  factory UiPrefs.fromJson(Map<String, Object?> json) => UiPrefs(
    glassMode: switch (json['glass']) {
      'off' => GlassMode.off,
      'ultra' => GlassMode.ultra,
      _ => GlassMode.standard,
    },
    textScale: switch (json['textScale']) {
      final double value => value,
      final int value => value.toDouble(),
      _ => null,
    },
  );
}

/// 偏好服务的文件实现。
base class UiPrefsService {
  /// 绑定数据目录（生产传装配处的 [EchoPaths]，测试注入临时目录）。
  UiPrefsService(this._paths);

  final EchoPaths _paths;

  /// `config/ui_prefs.json`（与 `llm.json` 同族，落在数据根 config/）。
  File get _file => File('${_paths.configDir.path}/ui_prefs.json');

  /// 写队列链尾：非空表示仍有写未完成；新 save 追加到其后，保证任意两次
  /// 写不交错访问同一 `ui_prefs.json.tmp` 路径（并发写会让两次 rename 打架，
  /// 先完成的 rename 把旧快照覆到正文件上，或后一次 rename 因 tmp 已被
  /// 移走而失败——P1 竞态）。
  Future<void>? _writeQueue;

  /// 同步读偏好：缺失 / 损坏 / 类型不符都回默认，不抛异常。
  ///
  /// provider 首次 build 时同步读取，保证 PrismApp 装配前拿到初值
  ///（零配置默认 standard / null，TECH §2.6）。
  UiPrefs loadSync() {
    EchoLog.verbose(EchoTag.config, '读取外观偏好（config/ui_prefs.json）');
    try {
      final decoded = jsonDecode(_file.readAsStringSync());
      if (decoded is Map<String, Object?>) {
        final prefs = UiPrefs.fromJson(decoded);
        EchoLog.verbose(
          EchoTag.config,
          '外观偏好：玻璃 ${prefs.glassMode.name}、文字缩放 ${prefs.textScale ?? '跟随系统'}',
        );
        return prefs;
      }
      EchoLog.warning(EchoTag.config, '外观偏好结构异常，回落默认值');
      return const UiPrefs.defaults();
    } on Exception catch (error) {
      // 文件不存在（常规）、读不了、JSON 损坏（FormatException）等。
      EchoLog.debug(EchoTag.config, '外观偏好不可读，回落默认值（${error.runtimeType}）');
      return const UiPrefs.defaults();
    }
  }

  /// 保存偏好（原子写）。调用方负责异常兜底（偏好可丢，不打断界面）。
  ///
  /// 落盘在服务内串行化：每次 save 把写追加到内部队列链尾，两次 save 不会
  /// 交错写同一 tmp 路径。快照在入队时固化——排队的先后即 set() 的先后，
  /// 最后一次落盘的一定是内存最新快照（旧快照不会覆盖新字段）。单个写
  /// 失败随返回的 Future 抛给本次调用方（调试可见），但不打断后续排队写。
  Future<void> save(UiPrefs prefs) {
    EchoLog.verbose(
      EchoTag.config,
      '保存外观偏好：玻璃 ${prefs.glassMode.name}、文字缩放 ${prefs.textScale ?? '跟随系统'}',
    );
    final write = (_writeQueue ?? Future<void>.value()).then((_) => _doSave(prefs));
    // 链尾吞掉单次失败（否则失败会中断链上后续写）；错误仍由 write 抛给
    // 本次调用的调用方处理。
    _writeQueue = write.then<void>((_) {}, onError: (_) {});
    return write;
  }

  /// 单次原子写：先写 `ui_prefs.json.tmp` 再 rename 替换，断电不留截断正文件。
  Future<void> _doSave(UiPrefs prefs) async {
    final watch = Stopwatch()..start();
    final file = _file;
    try {
      await file.parent.create(recursive: true);
      const encoder = JsonEncoder.withIndent('  ');
      final payload = encoder.convert(prefs.toJson());
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(payload);
      await tmp.rename(file.path);
      EchoLog.debug(EchoTag.config, '外观偏好已落盘（${payload.length} 字，${watch.elapsedMilliseconds}ms）');
    } catch (error, stackTrace) {
      final detail = error is FileSystemException
          ? (error.osError?.message ?? '文件系统错误')
          : error.runtimeType.toString();
      EchoLog.error(EchoTag.config, '保存外观偏好失败（$detail）', null, stackTrace);
      rethrow;
    }
  }
}
