import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpClient;

import 'package:http/http.dart' as http;

import 'ai_models.dart';

class AiException implements Exception {
  final String message;
  AiException(this.message);
  @override
  String toString() => message;
}

/// OpenAI 兼容接口客户端：支持 SSE 流式对话、非流式补全、模型列表、连接测试。
class AiClient {
  HttpClient? _activeIo;
  StreamSubscription<String>? _streamSub;
  StreamController<String>? _streamOut;

  /// 跨阶段取消标记：cancel() 可能发生在流式传输尚未建立时
  /// （请求还在落盘/组装阶段），此时没有可关闭的 out/sub，
  /// 用该标记保证新建立的流立即结束，避免当轮永久挂起。
  bool _cancelRequested = false;

  /// 仅供测试注入：替代真实 SSE 传输的增量内容流（跳过网络层）。
  Stream<String> Function(
    AiProviderConfig provider,
    String model,
    List<Map<String, String>> messages,
    double temperature,
  )? streamFactoryForTest;

  bool get busy => _activeIo != null || _streamSub != null;

  /// 每轮对话开始时调用：重置取消标记。
  void beginTurn() {
    _cancelRequested = false;
  }

  /// 由用户显式点击“停止”或“直接插话”时调用。
  /// 立即中止底层流式响应（包括尚未收到响应头的请求）；
  /// 已生成的部分内容会作为正常结束返回（不抛错），
  /// 由调用方负责保存并写入本地上下文。
  void cancel() {
    _cancelRequested = true;
    final out = _streamOut;
    final sub = _streamSub;
    final io = _activeIo;
    _streamOut = null;
    _streamSub = null;
    _activeIo = null;
    try {
      out?.close();
    } catch (_) {}
    try {
      sub?.cancel();
    } catch (_) {}
    // force: true 才能中止进行中的连接（默认 close 不会断开活跃请求）
    try {
      io?.close(force: true);
    } catch (_) {}
  }

  Map<String, String> _headers(AiProviderConfig p) {
    final h = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (p.apiKey.trim().isNotEmpty) {
      h['Authorization'] = 'Bearer ${p.apiKey.trim()}';
    }
    return h;
  }

  String _extractError(int status, String body) {
    String detail = '';
    try {
      final j = jsonDecode(body);
      if (j is Map) {
        final err = j['error'];
        if (err is Map && err['message'] != null) {
          detail = err['message'].toString();
        } else if (err is String) {
          detail = err;
        } else if (j['message'] != null) {
          detail = j['message'].toString();
        }
      }
    } catch (_) {}
    if (detail.isEmpty) detail = body.trim();
    if (detail.length > 240) detail = '${detail.substring(0, 240)}…';
    String hint;
    if (status == 401 || status == 403) {
      hint = 'API Key 无效或没有权限';
    } else if (status == 404) {
      hint = '接口地址或模型不存在';
    } else if (status == 429) {
      hint = '请求过于频繁或额度不足';
    } else if (status >= 500) {
      hint = '服务端错误';
    } else {
      hint = '请求失败';
    }
    return 'HTTP $status · $hint${detail.isEmpty ? '' : '：$detail'}';
  }

  String _friendlyNetworkError(Object e) {
    final s = e.toString();
    if (s.contains('TimeoutException')) return '请求超时，请检查网络或接口地址';
    if (s.contains('SocketException') || s.contains('Connection refused')) {
      return '无法连接到 API 服务，请检查接口地址与网络';
    }
    if (s.contains('HandshakeException') || s.contains('CERTIFICATE')) {
      return 'TLS/证书握手失败：$s';
    }
    return '网络请求异常：$s';
  }

  Future<List<String>> fetchModels(AiProviderConfig p) async {
    final client = http.Client();
    try {
      final resp = await client
          .get(Uri.parse(p.modelsEndpoint), headers: _headers(p))
          .timeout(const Duration(seconds: 25));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw AiException(_extractError(resp.statusCode, utf8.decode(resp.bodyBytes)));
      }
      final data = jsonDecode(utf8.decode(resp.bodyBytes));
      final list = data is Map ? (data['data'] ?? data['models']) : data;
      if (list is List) {
        final ids = <String>[];
        for (final e in list) {
          if (e is Map) {
            final id = (e['id'] ?? e['name'] ?? e['model'] ?? '').toString();
            if (id.isNotEmpty) ids.add(id);
          } else if (e != null) {
            ids.add(e.toString());
          }
        }
        ids.sort();
        return ids;
      }
      return [];
    } on AiException {
      rethrow;
    } catch (e) {
      throw AiException(_friendlyNetworkError(e));
    } finally {
      client.close();
    }
  }

  Future<String> testConnection(AiProviderConfig p, String model) async {
    if (p.baseUrl.trim().isEmpty) throw AiException('请先填写 API 地址');
    if (model.trim().isEmpty) throw AiException('请先填写模型名称');
    final reply = await complete(
      provider: p,
      model: model.trim(),
      messages: const [
        {'role': 'user', 'content': '回复 ok'}
      ],
      temperature: 0,
      maxTokens: 8,
      timeout: const Duration(seconds: 30),
    );
    return reply.trim().isEmpty ? 'ok' : reply.trim();
  }

  /// 流式对话：仅抛出异常，不主动中断；停止只由 cancel() 触发。
  ///
  /// 结构：真实传输 [_ioSseStream]（或测试注入流）→ 转发控制器 out → 消费方。
  /// cancel() 关闭转发流 → 消费方（await for）正常结束并拿到已生成的部分内容，
  /// 同时取消订阅并以 force 模式中止底层连接，不再等待服务器推送完整回复。
  Stream<String> streamChat({
    required AiProviderConfig provider,
    required String model,
    required List<Map<String, String>> messages,
    double temperature = 0.7,
  }) async* {
    if (provider.baseUrl.trim().isEmpty) {
      throw AiException('尚未配置 API 地址');
    }
    if (model.trim().isEmpty) {
      throw AiException('尚未选择模型');
    }
    // cancel() 可能在本轮流建立前发生：立即结束本轮，避免挂起
    if (_cancelRequested) {
      _cancelRequested = false;
      return;
    }
    final out = StreamController<String>();
    _streamOut = out;
    StreamSubscription<String>? sub;
    try {
      final src = streamFactoryForTest != null
          ? streamFactoryForTest!(provider, model, messages, temperature)
          : _ioSseStream(provider, model, messages, temperature);
      sub = src.listen(
        (content) {
          if (!out.isClosed) out.add(content);
        },
        onError: (Object e, StackTrace st) {
          if (!out.isClosed) {
            out.addError(
              e is AiException ? e : AiException(_friendlyNetworkError(e)),
              st,
            );
          }
        },
        onDone: () {
          if (!out.isClosed) out.close();
        },
        cancelOnError: true,
      );
      _streamSub = sub;
      yield* out.stream;
    } on AiException {
      rethrow;
    } catch (e) {
      throw e is AiException ? e : AiException(_friendlyNetworkError(e));
    } finally {
      if (identical(_streamSub, sub)) _streamSub = null;
      if (identical(_streamOut, out)) _streamOut = null;
      try {
        await sub?.cancel();
      } catch (_) {}
      try {
        await out.close();
      } catch (_) {}
    }
  }

  /// 真实 SSE 传输：dart:io HttpClient，增量产出内容片段。
  Stream<String> _ioSseStream(
    AiProviderConfig provider,
    String model,
    List<Map<String, String>> messages,
    double temperature,
  ) async* {
    final io = HttpClient();
    io.connectionTimeout = const Duration(seconds: 30);
    _activeIo = io;
    try {
      final req = await io.openUrl('POST', Uri.parse(provider.chatEndpoint));
      _headers(provider).forEach((k, v) => req.headers.set(k, v));
      final bodyBytes = utf8.encode(jsonEncode({
        'model': model.trim(),
        'messages': messages,
        'stream': true,
        'temperature': temperature,
      }));
      // 显式设置 Content-Length，避免 dart:io 在长度未知时改用 chunked 编码
      // （部分服务端无法解码 chunked 请求体）
      req.contentLength = bodyBytes.length;
      req.add(bodyBytes);
      final resp = await req.close().timeout(const Duration(seconds: 60));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        final body = await utf8.decoder.bind(resp).join();
        throw AiException(_extractError(resp.statusCode, body));
      }
      // allowMalformed: true 防止单个网络分片截断多字节 UTF-8 字符时抛异常丢内容
      final lines = resp
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter());
      await for (final line in lines) {
        final t = line.trim();
        if (t.isEmpty || t.startsWith(':')) continue;
        if (!t.startsWith('data:')) continue;
        final data = t.substring(5).trim();
        if (data == '[DONE]') return;
        try {
          final decoded = jsonDecode(data);
          if (decoded is! Map) continue;
          final choices = decoded['choices'];
          if (choices is List && choices.isNotEmpty && choices[0] is Map) {
            final choice = choices[0] as Map;
            final delta = choice['delta'];
            if (delta is Map && delta['content'] is String) {
              final c = delta['content'] as String;
              if (c.isNotEmpty) yield c;
            } else {
              final msg = choice['message'];
              if (msg is Map && msg['content'] is String) {
                final c = msg['content'] as String;
                if (c.isNotEmpty) yield c;
              }
            }
          }
        } catch (_) {
          // 忽略单条解析失败的分片，继续读取后续内容
        }
      }
    } finally {
      if (identical(_activeIo, io)) _activeIo = null;
      try {
        io.close(force: true);
      } catch (_) {}
    }
  }

  Future<String> complete({
    required AiProviderConfig provider,
    required String model,
    required List<Map<String, String>> messages,
    double temperature = 0.2,
    int? maxTokens,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    if (provider.baseUrl.trim().isEmpty) throw AiException('尚未配置 API 地址');
    if (model.trim().isEmpty) throw AiException('尚未选择模型');
    final client = http.Client();
    try {
      final body = <String, dynamic>{
        'model': model.trim(),
        'messages': messages,
        'stream': false,
        'temperature': temperature,
      };
      if (maxTokens != null) body['max_tokens'] = maxTokens;
      final resp = await client
          .post(
            Uri.parse(provider.chatEndpoint),
            headers: _headers(provider),
            body: jsonEncode(body),
          )
          .timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw AiException(_extractError(resp.statusCode, utf8.decode(resp.bodyBytes)));
      }
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is Map) {
        final choices = decoded['choices'];
        if (choices is List && choices.isNotEmpty && choices[0] is Map) {
          final msg = (choices[0] as Map)['message'];
          if (msg is Map && msg['content'] is String) {
            return msg['content'] as String;
          }
          final txt = (choices[0] as Map)['text'];
          if (txt is String) return txt;
        }
      }
      return '';
    } on AiException {
      rethrow;
    } catch (e) {
      throw AiException(_friendlyNetworkError(e));
    } finally {
      client.close();
    }
  }
}
