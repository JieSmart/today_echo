/// 远程 ASR 转写：把整段 WAV 上传到用户自部署的 HTTP 服务（Qwen3-ASR），
/// 服务返回整段文本，本地按 WAV 头还原时长，拼成覆盖全片的单句 Utterance。
///
/// 与本地 TieredTranscriber 走同一个 Transcriber 契约，调用方（PostProcessor）
/// 无感知；失败一律抛 [RemoteAsrException]，由上层决定是否回退本机模型。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:echo_core/echo_core.dart';

/// 远程转写失败：音频文件缺失、网络不通、非 200 响应或返回体不合约定。
final class RemoteAsrException implements Exception {
  const RemoteAsrException(this.message, {this.statusCode});

  /// 人读的原因；服务端带 error 字段时已并入。
  final String message;

  /// HTTP 状态码；网络层失败（连不上、超时、DNS）为 null。
  final int? statusCode;

  @override
  String toString() => statusCode == null
      ? 'RemoteAsrException: $message'
      : 'RemoteAsrException($statusCode): $message';
}

/// 把 WAV 上传到 `{baseUrl}/v1/asr` 的转写实现。
///
/// 请求是 multipart 的 WAV 文件上传；响应约定
/// `{"text": "...", "duration_ms": <音频时长毫秒>, "infer_ms": <推理耗时毫秒>}`。
/// [apiKey] 非空时带 `Authorization: Bearer` 头（当前服务端不校验，预留收紧用）。
final class RemoteTranscriber implements Transcriber {
  RemoteTranscriber({
    required String baseUrl,
    this.apiKey,
    Dio? dio,
    this.connectTimeout = const Duration(seconds: 15),
    this.receiveTimeout = const Duration(minutes: 10),
  }) : _dio =
           dio ?? Dio(BaseOptions(connectTimeout: connectTimeout, receiveTimeout: receiveTimeout)),
       _root = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

  final Dio _dio;

  /// 服务根地址（已去掉尾斜杠），端点为 `$_root/v1/asr`。
  final String _root;

  final String? apiKey;
  final Duration connectTimeout;
  final Duration receiveTimeout;

  @override
  Future<List<Utterance>> transcribe(String wavPath) async {
    final file = File(wavPath);
    if (!file.existsSync()) {
      throw RemoteAsrException('音频文件不存在：$wavPath');
    }
    final watch = Stopwatch()..start();
    final fileName = file.uri.pathSegments.last;
    EchoLog.debug('语音', '远程 ASR 上传开始（文件 $fileName，${file.lengthSync()} 字节）');

    final form = FormData();
    form.files.add(
      MapEntry(
        'file',
        await MultipartFile.fromFile(
          wavPath,
          filename: file.uri.pathSegments.last,
          contentType: DioMediaType('audio', 'wav'),
        ),
      ),
    );

    final Response<String> response;
    try {
      response = await _dio.post<String>(
        '$_root/v1/asr',
        data: form,
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          headers: {
            if (apiKey != null && apiKey!.isNotEmpty)
              HttpHeaders.authorizationHeader: 'Bearer $apiKey',
          },
        ),
      );
    } on DioException catch (e) {
      EchoLog.error('语音', '远程 ASR 请求失败（${e.type.name}）', e);
      throw RemoteAsrException('远程 ASR 请求失败：${e.message}');
    }

    final status = response.statusCode;
    if (status != 200) {
      EchoLog.error('语音', '远程 ASR 返回异常状态：HTTP $status');
      throw RemoteAsrException(
        '远程 ASR 返回 ${status ?? '无状态码'}：${_errorText(response.data)}',
        statusCode: status,
      );
    }

    final Map<String, Object?> body;
    try {
      body = jsonDecode(response.data ?? '') as Map<String, Object?>;
    } catch (error) {
      EchoLog.error('语音', '远程 ASR 返回体不是约定的 JSON', error);
      throw RemoteAsrException('远程 ASR 返回体不是约定的 JSON：${_preview(response.data)}');
    }
    final text = body['text'];
    if (text is! String) {
      EchoLog.error('语音', '远程 ASR 返回缺少 text 字段');
      throw RemoteAsrException('远程 ASR 返回缺少 text 字段：${_preview(response.data)}');
    }
    if (text.trim().isEmpty) {
      // 整段无语音：空文字稿是合法结果，不出空文本的句子。
      EchoLog.debug('语音', '远程 ASR 返回空文本（${watch.elapsedMilliseconds}ms）');
      return const [];
    }

    final duration = _wavDuration(wavPath) ?? _durationFromMs(body['duration_ms']) ?? Duration.zero;
    EchoLog.debug(
      '语音',
      '远程 ASR 完成：${text.length} 字，音频 ${duration.inSeconds}s，'
          '耗时 ${watch.elapsedMilliseconds}ms',
    );
    return [Utterance(start: Duration.zero, end: duration, text: text)];
  }

  String _errorText(String? body) {
    if (body == null || body.isEmpty) return '空响应';
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is String) {
        return decoded['error'] as String;
      }
    } catch (_) {}
    return _preview(body);
  }

  String _preview(String? body) {
    if (body == null) return '空响应';
    return body.length > 200 ? '${body.substring(0, 200)}…' : body;
  }

  Duration? _durationFromMs(Object? value) =>
      value is int && value > 0 ? Duration(milliseconds: value) : null;
}

/// 从 WAV 头读音频时长：遍历 RIFF 块取 fmt 的字节率与 data 的大小，
/// 只读文件头部，不把音频整段载入内存。解析不出（非 RIFF/块异常）返回 null。
Duration? _wavDuration(String path) {
  final RandomAccessFile raf;
  try {
    raf = File(path).openSync();
  } catch (_) {
    return null;
  }
  try {
    final header = raf.readSync(12);
    if (header.length < 12 ||
        String.fromCharCodes(header.sublist(0, 4)) != 'RIFF' ||
        String.fromCharCodes(header.sublist(8, 12)) != 'WAVE') {
      return null;
    }

    int? byteRate;
    int offset = 12;
    // 常规 WAV（我们自己的写入器产出）fmt+data 都在最前面；设个上限防异常文件死循环。
    for (var guard = 0; guard < 64; guard++) {
      raf.setPositionSync(offset);
      final head = raf.readSync(8);
      if (head.length < 8) return null;
      final id = String.fromCharCodes(head.sublist(0, 4));
      final size = ByteData.sublistView(head, 4, 8).getUint32(0, Endian.little);

      if (id == 'fmt ') {
        final body = raf.readSync(size.clamp(0, 16));
        if (body.length >= 16) {
          final data = ByteData.view(body.buffer, body.offsetInBytes, body.lengthInBytes);
          byteRate = data.getUint32(8, Endian.little); // sampleRate * blockAlign
        }
      } else if (id == 'data') {
        if (byteRate == null || byteRate <= 0) return null;
        return Duration(milliseconds: size * 1000 ~/ byteRate);
      }
      offset += 8 + size + (size.isOdd ? 1 : 0);
    }
    return null;
  } catch (_) {
    return null;
  } finally {
    raf.closeSync();
  }
}
