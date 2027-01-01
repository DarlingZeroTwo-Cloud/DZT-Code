import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:dzt_code/ai/ai_controller.dart';
import 'package:dzt_code/ai/ai_models.dart';

/// 伪造 OpenAI SSE 服务（真实传输层覆盖用）：5 片快速返回。
Future<void> _fakeSseHandler(HttpRequest req) async {
  try {
    if (!req.uri.path.endsWith('/chat/completions')) {
      req.response.statusCode = 404;
      await req.response.close();
      return;
    }
    await utf8.decoder.bind(req).join();
    req.response.headers.contentType =
        ContentType('text', 'event-stream', charset: 'utf-8');
    for (var i = 0; i < 5; i++) {
      final payload = jsonEncode({
        'choices': [
          {
            'delta': {'content': 'fast$i '},
            'index': 0,
          }
        ],
      });
      req.response.write('data: $payload\n\n');
      await req.response.flush();
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
    req.response.write('data: [DONE]\n\n');
    await req.response.close();
  } catch (_) {
    try {
      req.response.close();
    } catch (_) {}
  }
}

/// 脚本化 AI：慢请求返回由测试手动控制的流，其余请求返回固定 5 片。
/// 绕过真实网络（部分测试沙箱会缓冲回环流量），确定性地验证取消语义。
class _ScriptedAi {
  final List<String> requests = [];
  StreamController<String>? slowCtrl;

  Stream<String> handle(
    AiProviderConfig provider,
    String model,
    List<Map<String, String>> messages,
    double temperature,
  ) {
    var lastUser = '';
    for (final m in messages.reversed) {
      if (m['role'] == 'user') {
        lastUser = m['content'] ?? '';
        break;
      }
    }
    requests.add(lastUser);
    if (lastUser.contains('长任务')) {
      slowCtrl = StreamController<String>();
      return slowCtrl!.stream;
    }
    return Stream<String>.fromIterable(
        const ['fast0 ', 'fast1 ', 'fast2 ', 'fast3 ', 'fast4 ']);
  }
}

void main() {
  late HttpServer server;
  late AiController controller;
  late Directory tmp;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(_fakeSseHandler);
    tmp = await Directory.systemTemp.createTemp('dzt_busy_test_');
    controller = await AiController.create(home: tmp.path);
    final provider = AiProviderConfig(
      id: 'p1',
      name: 'Fake SSE',
      baseUrl: 'http://127.0.0.1:${server.port}/v1',
      apiKey: 'k',
      model: 'fake-chat',
    );
    await controller.saveProvider(provider, makeActive: true);
  });

  tearDown(() async {
    await server.close(force: true);
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> waitIdle({int seconds = 20}) async {
    final deadline = DateTime.now().add(Duration(seconds: seconds));
    while ((controller.isStreaming || controller.queuedTexts.isNotEmpty) &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<void> waitStreaming() async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (!controller.isStreaming && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(controller.isStreaming, isTrue);
  }

  List<String> userTexts() => controller.messages
      .where((m) => m.role == 'user')
      .map((m) => m.content)
      .toList();

  test('默认排队：生成中发送不打断，结束后依次处理（真实传输层）', () async {
    await controller.send('第一条');
    await waitStreaming();
    await controller.send('第二条');
    await controller.send('第三条');
    expect(controller.queuedTexts, ['第二条', '第三条']);

    await waitIdle();

    expect(controller.isStreaming, isFalse);
    expect(controller.queuedTexts, isEmpty);
    expect(userTexts(), ['第一条', '第二条', '第三条']);
    // 三轮对话完整写入本地上下文（3 用户 + 3 助手）
    final saved = await controller.store.loadMessages(controller.conversationId);
    expect(saved.length, 6);
    // 默认行为设置生效
    expect(controller.busySendMode, 'queue');
  }, timeout: const Timeout(Duration(seconds: 40)));

  test('直接插话：立即打断当前生成并执行新消息，已生成部分保留', () async {
    final scripted = _ScriptedAi();
    controller.client.streamFactoryForTest = scripted.handle;
    final sw = Stopwatch()..start();

    await controller.send('长任务一');
    await waitStreaming();
    // 等待脚本化传输被真正订阅（流式请求已发出）
    final ctrlDeadline = DateTime.now().add(const Duration(seconds: 5));
    while (scripted.slowCtrl == null) {
      expect(DateTime.now().isBefore(ctrlDeadline), isTrue,
          reason: '脚本化传输未被订阅');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    scripted.slowCtrl!.add('PARTIAL-SENTINEL ');
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!controller.streamText.contains('PARTIAL-SENTINEL')) {
      expect(DateTime.now().isBefore(deadline), isTrue,
          reason: '流式内容未到达');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    await controller.send('插话！', interject: true);
    expect(controller.queuedTexts.first, '插话！');

    await waitIdle();
    // 打断是立即生效的，不会等待慢回复
    expect(sw.elapsedMilliseconds, lessThan(5000));
    expect(controller.isStreaming, isFalse);
    expect(controller.queuedTexts, isEmpty);
    // 插话消息按顺序成为第二个用户消息
    expect(userTexts(), ['长任务一', '插话！']);
    // 插话不算错误
    expect(controller.lastError, isNull);
    // 被打断的一轮保留已生成的部分内容
    final assistants =
        controller.messages.where((m) => m.role == 'assistant').toList();
    expect(assistants.length, 2);
    expect(assistants.first.content, 'PARTIAL-SENTINEL ');
    // 插话的一轮完整结束（5 片）
    expect(
      assistants.last.content.split(' ').where((s) => s.isNotEmpty).length,
      5,
    );
    // 共发出两次请求，第二次的最后用户消息是插话内容
    expect(scripted.requests, ['长任务一', '插话！']);
  }, timeout: const Timeout(Duration(seconds: 40)));

  test('插话只插到队首，不清空已排队消息；stop 才会全部清空', () async {
    final scripted = _ScriptedAi();
    controller.client.streamFactoryForTest = scripted.handle;

    await controller.send('长任务一');
    await waitStreaming();
    await controller.send('排队A');
    await controller.send('排队B');
    await controller.send('插话X', interject: true);
    expect(controller.queuedTexts, ['插话X', '排队A', '排队B']);

    controller.stop();
    await waitIdle();
    expect(controller.isStreaming, isFalse);
    expect(controller.queuedTexts, isEmpty);
    // 已排队与插队的消息都被清除，只有已落盘的第一条
    expect(userTexts(), ['长任务一']);
  }, timeout: const Timeout(Duration(seconds: 40)));

  test('busySendMode 可切换并持久化', () async {
    await controller.setBusySendMode('interject');
    expect(controller.busySendMode, 'interject');

    final controller2 = await AiController.create(home: tmp.path);
    expect(controller2.busySendMode, 'interject');
    await controller2.setBusySendMode('queue');
    expect(controller2.busySendMode, 'queue');
  });
}
