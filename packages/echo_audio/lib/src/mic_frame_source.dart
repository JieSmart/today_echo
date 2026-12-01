/// 麦克风采集源：基于 record 插件输出 16 kHz 单声道 float 采样流。
///
/// - record 配置：pcm16bits / 16 kHz / 单声道，Android 用
///   [AndroidAudioSource.voiceRecognition]（远场会议场景、不启用系统通话处理），
///   并关闭 autoGain / echoCancel / noiseSuppress——降噪与增益由离线流水线负责，
///   原始录音保真。
/// - [AudioRecorder] 通过构造参数注入，测试用 mocktail 替身驱动字节流。
/// - PCM16 -> float 的转换委托给 [Pcm16Decoder]，支持跨事件的奇数字节拼接。
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:record/record.dart';

import 'pcm16_decoder.dart';

/// 真实麦克风的 [AudioFrameSource] 实现。
final class MicFrameSource implements AudioFrameSource {
  /// 创建麦克风源；[recorder] 缺省时新建真实录音器（测试时注入替身）。
  ///
  /// [device] 为设置里选用的输入设备；null = 系统默认。设备 id 失效时
  /// [start] 会回退系统默认重试一次，保证不影响开始监听。
  MicFrameSource({AudioRecorder? recorder, this.device, this.sampleRate = defaultSampleRate})
    : _recorder = recorder ?? AudioRecorder();

  /// 默认采样率：sherpa-onnx 各模型统一要求 16 kHz。
  static const int defaultSampleRate = 16000;

  final AudioRecorder _recorder;
  final Pcm16Decoder _decoder = Pcm16Decoder();

  /// 选用的输入设备；null = 系统默认。
  final InputDevice? device;

  @override
  final int sampleRate;

  StreamController<Float32List>? _controller;
  StreamSubscription<Uint8List>? _subscription;
  bool _running = false;

  /// 组装 record 配置：16 kHz 单声道 PCM16，关闭系统 AGC/回声消除/降噪，
  /// Android 音源用 voiceRecognition（远场、避免通话音源的激进处理）。
  static RecordConfig buildConfig({int sampleRate = defaultSampleRate, InputDevice? device}) {
    return RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: sampleRate,
      numChannels: 1,
      device: device,
      autoGain: false,
      echoCancel: false,
      noiseSuppress: false,
      androidConfig: const AndroidRecordConfig(audioSource: AndroidAudioSource.voiceRecognition),
    );
  }

  /// 枚举当前平台可用的输入设备（设置页用；失败由调用方兜底）。
  Future<List<InputDevice>> listInputDevices() => _recorder.listInputDevices();

  /// 释放底层录音器（UI 临时枚举设备时创建，用完释放）。
  Future<void> dispose() => _recorder.dispose();

  /// 检查（并可选请求）麦克风权限。
  Future<bool> hasPermission({bool request = true}) {
    return _recorder.hasPermission(request: request);
  }

  @override
  Future<Stream<Float32List>> start() async {
    if (_running) {
      throw StateError('MicFrameSource 已在采集中，重复 start 前须先 stop');
    }
    _running = true;
    _decoder.reset();
    final StreamController<Float32List> controller = StreamController<Float32List>();
    _controller = controller;
    final Stream<Uint8List> raw;
    try {
      raw = await _startWithFallback();
    } catch (error) {
      // 启动失败要回滚状态：否则同一引擎再点「开始监听」会抛
      // 「已在采集中」，用户以为按钮坏了。
      _running = false;
      _controller = null;
      if (!controller.isClosed) {
        unawaited(controller.close());
      }
      rethrow;
    }
    _subscription = raw.listen(
      (Uint8List bytes) {
        final Float32List samples = _decoder.decode(bytes);
        if (samples.isNotEmpty && !controller.isClosed) {
          controller.add(samples);
        }
      },
      onError: controller.addError,
      onDone: () {
        _running = false;
        if (!controller.isClosed) {
          controller.close();
        }
      },
    );
    return controller.stream;
  }

  /// 优先用选定设备启动；选定设备启动失败（id 失效 / 设备被拔掉）时
  /// 记日志并回退系统默认重试一次。默认设备也失败则把第二次错误抛给上层。
  Future<Stream<Uint8List>> _startWithFallback() async {
    final selected = device;
    if (selected == null) {
      return _recorder.startStream(buildConfig(sampleRate: sampleRate));
    }
    try {
      return await _recorder.startStream(buildConfig(sampleRate: sampleRate, device: selected));
    } catch (error) {
      echoLog('录音', '所选麦克风不可用（${selected.label} / ${selected.id}），回退系统默认：$error');
      return _recorder.startStream(buildConfig(sampleRate: sampleRate));
    }
  }

  @override
  Future<void> stop() async {
    final StreamSubscription<Uint8List>? subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    await _recorder.stop();
    _running = false;
    final StreamController<Float32List>? controller = _controller;
    _controller = null;
    if (controller != null && !controller.isClosed) {
      // 不能 await：若消费方尚未监听，close() 的 future 永不完成。
      unawaited(controller.close());
    }
  }
}
