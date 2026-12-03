/// 远程流式实时转写：录制中把音频经 WebSocket 推给用户自部署的 ASR 服务
///（伪流式：服务端每轮把当前窗口整段重编码，客户端只管推音频）。
///
/// 与 SherpaLiveTranscriber（本机档）同实现 [LiveTranscriber] 契约，引擎装配可互换：
/// - `push` 接收 AutoRecorder 已条件化的 PCM，**不再做任何增益归一化**（B5：
///   远程档不额外挂一层 normalizer），只把 float 转 16-bit LE PCM 发送；
/// - 把 float 采样转 16-bit LE PCM，攒约 160ms 一包发出；连接未就绪或
///   正在重连时帧只进会话缓冲不丢；
/// - 服务端每条消息为 `{"type":"partial","committed":"...","pending":"..."}`：
///   committed 只增不改（按句末标点切成 final 行），pending 每次整段替换
///  （作末尾一条 partial 行）；`final` 表示本轮全部提交（等价 pending 为空的
///   partial，之后连接继续可用）；
/// - 断线按退避重连（1s 起、上限 15s），重连成功后把整个会话缓冲从头重发，
///   服务端按新波形重算；显示去重见 [_mergeCommitted]；
/// - `reset`（新片段开始）先把当前文本定稿为 final 行发出，再异步收口：
///   旧连接发 `flush`、限时等 `final`、补上的尾部字并入 final 行重发一次、
///   最后发空表并关闭；一条连接一条波形，片段边界即连接边界。
///
/// 稳定出字晚 1~2 秒属服务端正常行为（LocalAgreement-2 需连续两轮一致）。
/// 协议未要求心跳，不做自定义 ping；服务端不校验鉴权，apiKey 非空时仅按
/// Bearer 头带上（与 RemoteTranscriber 同口径，预留收紧用）。
library;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart'
    show EchoLog, LiveTranscriber, LiveUtterance, echoLog, echoLogOrigin;
import 'package:flutter/foundation.dart' show listEquals;

/// 服务端流式 ASR 的 WebSocket 实时转写器。
final class RemoteLiveTranscriber implements LiveTranscriber {
  /// [baseUrl] 为服务根地址（https→wss、http→ws，端点固定 `/v1/asr/ws`，
  /// query 带 [lang]）；[apiKey] 非空时握手带 `Authorization: Bearer` 头。
  ///
  /// [reconnectBaseDelay] / [maxReconnectDelay] 供测试缩短退避；生产默认
  /// 1s 起、15s 封顶。
  RemoteLiveTranscriber({
    required String baseUrl,
    this.lang = 'Chinese',
    this.apiKey,
    this.reconnectBaseDelay = const Duration(seconds: 1),
    this.maxReconnectDelay = const Duration(seconds: 15),
  }) {
    _wsUrl = _webSocketUrlOf(baseUrl.trim(), lang);
    EchoLog.debug(
      '语音',
      '远程实时字幕配置：${echoLogOrigin(_wsUrl.toString())}，语言 $lang，'
          '重连 ${reconnectBaseDelay.inMilliseconds}ms 起',
    );
  }

  /// 识别语言（服务端 `lang` query 参数，默认中文）。
  final String lang;

  /// 可选鉴权 key（服务端当前不校验，预留收紧时使用）。
  final String? apiKey;

  final Duration reconnectBaseDelay;
  final Duration maxReconnectDelay;

  late final Uri _wsUrl;

  static const _sampleRate = 16000;

  /// 约 160ms 一包（分包只影响网络，不按包出字）。
  static const _chunkSamples = 2560;

  /// flush 指令（协议约定文本帧 `flush` 或 `{"type":"flush"}`，取简式）。
  static const _flushCommand = 'flush';

  /// 会话缓冲上限：超过丢最旧并记录（VAD 片段默认静音超时 3 分钟，正常远
  /// 达不到；单段 60 分钟上限的极端情况兜底防内存无界）。
  static const _maxSessionBytes = 64 * 1024 * 1024;

  /// reset 收口等 final 的限时。
  static const _closingTimeout = Duration(seconds: 3);

  /// dispose 尽力 flush 的限时。
  static const _disposeFlushTimeout = Duration(seconds: 1);

  final _linesController = StreamController<List<LiveUtterance>>.broadcast(sync: true);

  // ---------------------------------------------------------------------------
  // 当前片段状态（reset 时整体换新）
  // ---------------------------------------------------------------------------

  /// 已并入显示的 committed 文本（跨重连累计，只追加；重连去重后在此续接）。
  var _displayCommitted = '';

  /// 当前连接服务端已确认的 committed 前缀（重连去重的比较基准）。
  var _shownCommitted = '';

  /// 服务端最新一轮的 pending（每次整段替换，不追加）。
  var _pending = '';

  /// 各行起始采样（push 侧近似，行出现那一刻的已推采样数）。
  var _lineStartSamples = <int>[];

  /// 自 reset 以来累计喂入的采样数（行 start 的近似来源）。
  var _samples = 0;

  /// 新片段开始后是否已发出过非空行（收口补发只在新片段无内容时进行）。
  var _segmentEmitted = false;

  /// 上次发出的行（服务端可能重发相同内容，去重避免刷流）。
  List<LiveUtterance> _lastEmitted = const [];

  // ---------------------------------------------------------------------------
  // 连接与会话缓冲
  // ---------------------------------------------------------------------------

  WebSocket? _ws;
  var _connecting = false;
  Timer? _reconnectTimer;
  var _reconnectAttempts = 0;

  /// 本连接会话缓冲（断线重连时整段重发；服务端按新波形重算）。
  final _sessionChunks = ListQueue<Uint8List>();
  var _sessionBytes = 0;

  /// 当前连接已发送的缓冲块数（新连接置 0，从头全量重发）。
  var _sentChunks = 0;

  /// 采样 → PCM 字节的攒包器。
  final _pcm = BytesBuilder(copy: true);

  /// reset 收口中的旧片段上下文（至多一个：连发片段时旧的直接放弃）。
  _Closing? _closing;

  var _disposed = false;

  @override
  Stream<List<LiveUtterance>> get lines => _linesController.stream;

  // ---------------------------------------------------------------------------
  // 契约：push / reset / dispose
  // ---------------------------------------------------------------------------

  @override
  void push(Float32List frame) {
    // 契约要求永不抛错：识别故障不能中断录音。
    if (_disposed) {
      return;
    }
    try {
      _samples += frame.length;
      _appendPcm(frame);
      if (_pcm.length >= _chunkSamples * 2) {
        _offerChunk(_pcm.takeBytes());
      }
      _ensureConnection();
    } catch (error, stackTrace) {
      EchoLog.error('语音', '实时字幕推送失败（忽略）', error, stackTrace);
    }
  }

  @override
  void reset() {
    if (_disposed) {
      return;
    }
    try {
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      EchoLog.debug(
        '语音',
        '实时字幕 reset：定稿 ${_displayCommitted.length} 字 + 末尾 ${_pending.length} 字，'
            '连接 ${_ws == null ? '无' : '有'}',
      );

      // 1) 同步定稿：当前 committed+pending 全部转 final 行发出（保住尾句显示）。
      final shownText = _displayCommitted + _pending;
      final hadText = shownText.isNotEmpty;
      var snapshotLines = const <LiveUtterance>[];
      if (hadText) {
        _rebuildAndEmit(finalize: true);
        snapshotLines = _lastEmitted;
      }
      // 定稿属于旧片段的谢幕；从这里起新片段还没有内容（收口补发据此判断）。
      _segmentEmitted = false;

      // 2) 旧连接异步收口：flush → 等 final（限时）→ 补尾字重发 → 空表 → 关闭。
      //    等待期间新 push 的帧属于新片段（进新会话缓冲），不会混入旧连接。
      final closingWs = _ws;
      _ws = null;
      _sentChunks = 0;
      final stale = _closing;
      _closing = null;
      _abandonClosing(stale);
      if (hadText || closingWs != null) {
        final closing = _Closing(lines: List.of(snapshotLines), shownText: shownText);
        _closing = closing;
        if (closingWs == null) {
          // 无连接可 flush（未连上/已断）：等不到 final，立即收尾。
          _finishClosing(closing);
        } else {
          closing.socket = closingWs;
          try {
            closingWs.add(_flushCommand);
            closing.timer = Timer(_closingTimeout, () => _finishClosing(closing));
          } catch (error) {
            EchoLog.warning('语音', '实时字幕 flush 发送失败，直接收口：$error');
            _finishClosing(closing);
          }
        }
      } else if (!_linesController.isClosed) {
        _linesController.add(const []);
      }

      // 3) 清空片段状态：新片段从零计数、零缓冲开始。
      _displayCommitted = '';
      _shownCommitted = '';
      _pending = '';
      _lineStartSamples = <int>[];
      _samples = 0;
      _sessionChunks.clear();
      _sessionBytes = 0;
      _lastEmitted = const [];
    } catch (error, stackTrace) {
      EchoLog.error('语音', '实时字幕 reset 失败（忽略）', error, stackTrace);
    }
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    try {
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      final stale = _closing;
      _closing = null;
      _abandonClosing(stale);
      final ws = _ws;
      _ws = null;
      if (!_linesController.isClosed) {
        _linesController.close();
      }
      if (ws != null) {
        // 尽力 flush（限时后关闭）：尾部字交给服务端定稿，结果无人消费（流
        // 已关闭），这里只为协议礼貌；正式文字稿走片段的后处理转写。
        try {
          ws.add(_flushCommand);
        } catch (_) {}
        Timer(_disposeFlushTimeout, () {
          try {
            ws.close();
          } catch (_) {}
        });
      }
      echoLog('语音', '远程实时字幕已释放');
    } catch (error, stackTrace) {
      EchoLog.error('语音', '实时字幕释放失败（忽略）', error, stackTrace);
    }
  }

  // ---------------------------------------------------------------------------
  // 发送：攒包、会话缓冲、连接管理
  // ---------------------------------------------------------------------------

  /// float 采样（[-1,1]）转 16-bit LE PCM 字节追加进攒包器。
  void _appendPcm(Float32List frame) {
    final bytes = ByteData(frame.length * 2);
    for (var i = 0; i < frame.length; i++) {
      final v = (frame[i] * 32767).round().clamp(-32768, 32767);
      bytes.setInt16(i * 2, v, Endian.little);
    }
    _pcm.add(bytes.buffer.asUint8List());
  }

  /// 一包 PCM 进入会话缓冲；连接就绪则发出，否则只缓冲（不丢帧）。
  void _offerChunk(Uint8List chunk) {
    _sessionChunks.addLast(chunk);
    _sessionBytes += chunk.length;
    while (_sessionBytes > _maxSessionBytes && _sessionChunks.length > 1) {
      final dropped = _sessionChunks.removeFirst();
      _sessionBytes -= dropped.length;
      if (_sentChunks > 0) {
        _sentChunks--; // 丢的是最旧（早已发出的）块，已发送游标同步回退。
      }
      EchoLog.warning('语音', '实时字幕会话缓冲超 64MB，丢弃最旧 ${dropped.length} 字节');
    }
    _sendNewChunks();
  }

  /// 把缓冲中未发送的块按序发出；新连接建立后也是从这里从头全量重发。
  void _sendNewChunks() {
    final ws = _ws;
    if (ws == null) {
      return;
    }
    try {
      while (_sentChunks < _sessionChunks.length) {
        ws.add(_sessionChunks.elementAt(_sentChunks));
        _sentChunks++;
      }
    } catch (error) {
      _handleSocketClosed(ws, '发送失败：$error');
    }
  }

  /// 首次 push 或断线后建连（幂等：已有连接 / 连接中 / 重连排程中则跳过）。
  void _ensureConnection() {
    if (_disposed || _ws != null || _connecting || _reconnectTimer != null) {
      return;
    }
    unawaited(_connect());
  }

  Future<void> _connect() async {
    _connecting = true;
    final watch = Stopwatch()..start();
    EchoLog.debug(
      '语音',
      '远程实时字幕连接中：${echoLogOrigin(_wsUrl.toString())}，'
          '重发缓冲 ${_sessionChunks.length} 块',
    );
    WebSocket ws;
    try {
      ws = await WebSocket.connect(
        _wsUrl.toString(),
        headers: {
          if (apiKey != null && apiKey!.isNotEmpty)
            HttpHeaders.authorizationHeader: 'Bearer $apiKey',
        },
      );
    } catch (error) {
      _connecting = false;
      _handleSocketClosed(null, '连接失败：$error');
      return;
    }
    _connecting = false;
    if (_disposed) {
      try {
        unawaited(ws.close());
      } catch (_) {}
      return;
    }
    _ws = ws;
    _reconnectAttempts = 0;
    _sentChunks = 0;
    // 新连接从头重发整个会话缓冲（首连发积压，重连让服务端按新波形重算）。
    _sendNewChunks();
    ws.listen(
      (data) => _onSocketData(ws, data),
      onError: (Object error) => _handleSocketClosed(ws, '连接错误：$error'),
      onDone: () => _handleSocketClosed(ws, '服务端关闭连接'),
      cancelOnError: true,
    );
    echoLog(
      '语音',
      '实时字幕远程连接已建立（${echoLogOrigin(_wsUrl.toString())}，'
          '${watch.elapsedMilliseconds}ms）',
    );
  }

  /// 断线处理：清当前连接，按退避排程重连（1s 起、[maxReconnectDelay] 封顶）。
  void _scheduleReconnect(String reason) {
    final delay = Duration(
      milliseconds: math.min(
        maxReconnectDelay.inMilliseconds,
        reconnectBaseDelay.inMilliseconds * (1 << math.min(_reconnectAttempts, 8)),
      ),
    );
    EchoLog.warning(
      '语音',
      '实时字幕远程连接断开（$reason），第 ${_reconnectAttempts + 1} 次重连将在 '
          '${delay.inMilliseconds}ms 后发起',
    );
    _reconnectAttempts++;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      _ensureConnection();
    });
  }

  /// 套接字关闭 / 出错 / 发送失败的统一入口（按套接字身份分流）。
  void _handleSocketClosed(WebSocket? socket, String reason) {
    final closing = _closing;
    if (closing != null && identical(socket, closing.socket)) {
      // 收口中的旧连接断了：等不到 final，直接按收尾口径走（补发/空表/关闭）。
      _finishClosing(closing);
      return;
    }
    if (socket == null) {
      // 建连失败（尚无套接字）。
      if (!_disposed) {
        _scheduleReconnect(reason);
      }
      return;
    }
    if (!identical(socket, _ws)) {
      return; // 已被 reset 收编或替换的旧套接字：忽略。
    }
    _ws = null;
    _sentChunks = 0;
    try {
      socket.close();
    } catch (_) {}
    if (!_disposed) {
      _scheduleReconnect(reason);
    }
  }

  // ---------------------------------------------------------------------------
  // 接收：协议帧解析与分流
  // ---------------------------------------------------------------------------

  void _onSocketData(WebSocket socket, dynamic data) {
    if (_disposed) {
      return;
    }
    if (data is! String) {
      return; // 服务端只发文本帧，忽略二进制。
    }
    Map<String, Object?> msg;
    try {
      msg = jsonDecode(data) as Map<String, Object?>;
    } catch (_) {
      // 错误帧格式未定义：非约定 JSON 记日志并按断线处理。
      EchoLog.warning('语音', '实时字幕返回非约定 JSON（${_preview(data)}），按断线处理');
      _handleSocketClosed(socket, '返回非约定 JSON：${_preview(data)}');
      return;
    }
    final closing = _closing;
    if (closing != null && identical(socket, closing.socket)) {
      _onClosingMessage(closing, msg);
      return;
    }
    if (!identical(socket, _ws)) {
      return;
    }
    _onSegmentMessage(socket, msg);
  }

  void _onSegmentMessage(WebSocket socket, Map<String, Object?> msg) {
    final type = msg['type'];
    final committed = msg['committed'];
    final pending = msg['pending'];
    if (committed is! String || pending is! String || (type != 'partial' && type != 'final')) {
      EchoLog.warning('语音', '实时字幕返回帧不合约定（${_preview(jsonEncode(msg))}），按断线处理');
      _handleSocketClosed(socket, '返回帧不合约定：${_preview(jsonEncode(msg))}');
      return;
    }
    _mergeCommitted(committed);
    _pending = pending; // pending 整段替换，不可追加。
    _rebuildAndEmit();
  }

  /// 把服务端 committed 并入显示文本，带重连去重。
  ///
  /// 正常情况 committed 只增不改且是已显示前缀的延长，直接取新增；重连后
  /// 服务端按新波形整段重算，committed 可能变短或前缀变化——这是服务端
  /// 重算，已上屏的文字不回退、不重写，显示层以「只增不减」为准：只有
  /// committed 不短于已确认基准时才更新基准并续接超出部分；变短时保留旧
  /// 基准、不追加。前缀不一致时仍按已确认字数续接并记日志（降级策略），
  /// 只保证新字不丢；已知代价是重算改写过的尾部字可能与已显示内容重复。
  void _mergeCommitted(String committed) {
    if (committed.length >= _shownCommitted.length) {
      if (committed.length > _shownCommitted.length) {
        if (!committed.startsWith(_shownCommitted)) {
          EchoLog.warning('语音', '实时字幕远端 committed 前缀变化，按字数差续接');
        }
        _displayCommitted += committed.substring(_shownCommitted.length);
      }
      // 基准只增不减：服务端重连后变短是重算，不能把去重基准改小，否则
      // 下一轮恢复长度时会把已显示过的字再追加一遍。
      _shownCommitted = committed;
    }
  }

  /// [committed] 超出 [baseline] 字数的部分（收口补尾字与去重同口径）。
  static String _newCharsOf(String? committed, String baseline) {
    if (committed == null || committed.length <= baseline.length) {
      return '';
    }
    return committed.substring(baseline.length);
  }

  // ---------------------------------------------------------------------------
  // 行映射与发出
  // ---------------------------------------------------------------------------

  /// 把显示文本重建为行：committed 按句末标点切 final 行，句内残余 + pending
  /// 作末尾一条行（partial，或 [finalize] 时定稿为 final）。
  void _rebuildAndEmit({bool finalize = false}) {
    if (_linesController.isClosed) {
      return;
    }
    final lines = <LiveUtterance>[];
    var lineStart = 0;
    for (var i = 0; i < _displayCommitted.length; i++) {
      if (_isSentenceEnder(_displayCommitted[i])) {
        lines.add(_line(_displayCommitted.substring(lineStart, i + 1), lines.length, false));
        lineStart = i + 1;
      }
    }
    final tailText = _displayCommitted.substring(lineStart) + _pending;
    if (tailText.isNotEmpty) {
      lines.add(_line(tailText, lines.length, !finalize));
    }
    _emit(lines);
  }

  /// 句末标点（committed 切 final 行的边界）。
  static bool _isSentenceEnder(String char) =>
      char == '。' ||
      char == '！' ||
      char == '？' ||
      char == '!' ||
      char == '?' ||
      char == '；' ||
      char == ';' ||
      char == '\n';

  LiveUtterance _line(String text, int index, bool partial) => LiveUtterance(
    speaker: 1,
    text: text,
    start: Duration(
      microseconds: _startSampleOf(index) * Duration.microsecondsPerSecond ~/ _sampleRate,
    ),
    partial: partial,
  );

  /// 第 [index] 行的起始采样：行出现那一刻的已推采样数（展示用近似值，同
  /// SherpaLiveTranscriber 的 _lineStartSamples 做法；已出现的行保持不变）。
  int _startSampleOf(int index) {
    while (_lineStartSamples.length <= index) {
      _lineStartSamples.add(_samples);
    }
    return _lineStartSamples[index];
  }

  void _emit(List<LiveUtterance> lines) {
    if (_linesController.isClosed || listEquals(lines, _lastEmitted)) {
      return;
    }
    _lastEmitted = List.of(lines);
    if (lines.isNotEmpty) {
      _segmentEmitted = true;
    }
    _linesController.add(List.unmodifiable(lines));
  }

  // ---------------------------------------------------------------------------
  // reset 收口
  // ---------------------------------------------------------------------------

  void _onClosingMessage(_Closing closing, Map<String, Object?> msg) {
    // 收口只认 final（partial 属重编码尾巴，显示已定稿，忽略）。
    if (msg['type'] != 'final') {
      return;
    }
    final committed = msg['committed'];
    closing.finalCommitted = committed is String ? committed : null;
    _finishClosing(closing);
  }

  /// 收口收尾：补上的尾部字并入 final 行重发一次，然后发空表（契约要求），
  /// 关闭旧连接。新片段已有内容时跳过显示（旧尾句不该覆盖新片段的字）。
  void _finishClosing(_Closing closing) {
    if (closing.done) {
      return;
    }
    closing.done = true;
    closing.timer?.cancel();
    if (identical(_closing, closing)) {
      _closing = null;
    }
    final ws = closing.socket;
    closing.socket = null;
    if (ws != null) {
      try {
        ws.close();
      } catch (_) {}
    }
    if (_disposed || _linesController.isClosed || _segmentEmitted) {
      return;
    }
    var lines = closing.lines;
    final extra = _newCharsOf(closing.finalCommitted, closing.shownText);
    if (extra.isNotEmpty && lines.isNotEmpty) {
      final last = lines.last;
      lines = [...lines.sublist(0, lines.length - 1), last.copyWith(text: last.text + extra)];
    }
    EchoLog.debug('语音', '实时字幕收口：补尾字 ${extra.length} 字，发出 ${lines.length} 行');
    if (lines.isNotEmpty) {
      _linesController.add(List.unmodifiable(lines));
    }
    _linesController.add(const []);
  }

  /// 连发片段时旧的收口直接放弃（关闭套接字，不再补发——那是上上段的事）。
  void _abandonClosing(_Closing? closing) {
    if (closing == null) {
      return;
    }
    EchoLog.debug('语音', '实时字幕旧片段收口被放弃（新片段已开始）');
    closing.done = true;
    closing.timer?.cancel();
    final ws = closing.socket;
    closing.socket = null;
    if (ws != null) {
      try {
        ws.close();
      } catch (_) {}
    }
  }

  static String _preview(String text) => text.length > 120 ? '${text.substring(0, 120)}…' : text;

  /// 由服务根地址推导 WebSocket 端点：https→wss、http→ws（无 scheme 按
  /// https 处理），路径固定 `/v1/asr/ws`，query 带 `lang`。
  static Uri _webSocketUrlOf(String baseUrl, String lang) {
    if (baseUrl.isEmpty) {
      throw ArgumentError.value(baseUrl, 'baseUrl', '远程实时字幕的服务地址不能为空');
    }
    var root = baseUrl;
    while (root.endsWith('/')) {
      root = root.substring(0, root.length - 1);
    }
    final hasScheme = root.startsWith('http://') || root.startsWith('https://');
    final base = Uri.parse(hasScheme ? root : 'https://$root');
    return base.replace(
      scheme: base.scheme == 'http' ? 'ws' : 'wss',
      path: '/v1/asr/ws',
      queryParameters: {'lang': lang},
    );
  }
}

/// reset 收口的旧片段上下文：旧连接 flush 后等 final，补尾字重发后关闭。
final class _Closing {
  _Closing({required this.lines, required this.shownText});

  /// reset 时已定稿发出的全 final 行（补尾字在其末行上并入）。
  final List<LiveUtterance> lines;

  /// reset 时已显示的全部文本（final 超出部分视为补上的尾部字）。
  final String shownText;

  /// 收口所用的旧连接（无连接时为 null，立即收尾）。
  WebSocket? socket;

  /// 等 final 的限时器。
  Timer? timer;

  /// final 帧带来的 committed（超时 / 断线时为 null）。
  String? finalCommitted;

  var done = false;
}
