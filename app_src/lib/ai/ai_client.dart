import 'dart:async';
import 'dart:convert';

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
  http.Client? _active;

  bool get busy => _active != null;

  /// 仅由用户显式点击“停止”时调用；正常对话不会被打断。
  void cancel() {
    try {
      _active?.close();
    } catch (_) {}
    _active = null;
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
    final client = http.Client();
    _active = client;
    try {
      final req = http.Request('POST', Uri.parse(provider.chatEndpoint));
      req.headers.addAll(_headers(provider));
      req.body = jsonEncode({
        'model': model.trim(),
        'messages': messages,
        'stream': true,
        'temperature': temperature,
      });
      final resp = await client.send(req);
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        final body = await resp.stream.bytesToString();
        throw AiException(_extractError(resp.statusCode, body));
      }
      final lines =
          resp.stream.transform(utf8.decoder).transform(const LineSplitter());
      await for (final line in lines) {
        final t = line.trim();
        if (t.isEmpty || t.startsWith(':')) continue;
        if (!t.startsWith('data:')) continue;
        final data = t.substring(5).trim();
        if (data == '[DONE]') break;
        try {
          final decoded = jsonDecode(data);
          if (decoded is! Map) continue;
          final choices = decoded['choices'];
          if (choices is List && choices.isNotEmpty) {
            final choice = choices[0];
            if (choice is Map) {
              final delta = choice['delta'];
              if (delta is Map) {
                final content = delta['content'];
                if (content is String && content.isNotEmpty) yield content;
              } else {
                final msg = choice['message'];
                if (msg is Map && msg['content'] is String) {
                  final c = msg['content'] as String;
                  if (c.isNotEmpty) yield c;
                }
              }
            }
          }
        } catch (_) {
          // 忽略单条解析失败的分片，继续读取后续内容
        }
      }
    } on AiException {
      rethrow;
    } catch (e) {
      if (_active == null) {
        throw AiException('已停止生成');
      }
      throw AiException(_friendlyNetworkError(e));
    } finally {
      if (identical(_active, client)) _active = null;
      try {
        client.close();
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
