import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:dzt_code/ai/ai_controller.dart';
import 'package:dzt_code/ai/ai_models.dart';

/// 每次请求都回复一个 bash 命令块（用于验证自动执行深度上限）。
Future<void> _alwaysCommandHandler(HttpRequest req) async {
  try {
    if (!req.uri.path.endsWith('/chat/completions')) {
      req.response.statusCode = 404;
      await req.response.close();
      return;
    }
    await utf8.decoder.bind(req).join();
    req.response.headers.contentType =
        ContentType('text', 'event-stream', charset: 'utf-8');
    final payload = jsonEncode({
      'choices': [
        {
          'delta': {
            'content': '执行：\n```bash\necho auto-run\n```\n',
          },
          'index': 0,
        },
      ],
    });
    req.response.write('data: $payload\n\n');
    await req.response.flush();
    req.response.write('data: [DONE]\n\n');
    await req.response.close();
  } catch (_) {
    try {
      req.response.close();
    } catch (_) {}
  }
}

void main() {
  group('本地命令执行：命令块提取与权限', () {
    test('提取 bash / sh / run 块，忽略普通代码块', () {
      const text = '先看代码：\n```dart\nvoid main() {}\n```\n'
          '然后执行：\n```bash\necho hello\n```\n'
          '再执行：\n```sh\nls -la\n```\n'
          '不要执行这个：\n```python\nprint("hi")\n```\n'
          '最后：\n```run\npwd\n```';
      final cmds = extractRunnableCommands(text);
      expect(cmds, ['echo hello', 'ls -la', 'pwd']);
    });

    test('无围栏命令时返回空', () {
      expect(extractRunnableCommands('没有代码块'), isEmpty);
      expect(extractRunnableCommands('```\nbare\n```'), isEmpty);
    });

    test('可执行语言判定', () {
      expect(isRunnableLanguage('bash'), isTrue);
      expect(isRunnableLanguage('SH'), isTrue);
      expect(isRunnableLanguage('run'), isTrue);
      expect(isRunnableLanguage('powershell'), isTrue);
      expect(isRunnableLanguage('dart'), isFalse);
      expect(isRunnableLanguage(''), isFalse);
    });

    test('权限默认为按需请求，可切换并允许未知值回落', () async {
      final ai = AiController.createForTest();
      expect(ai.toolPermission, kToolAsk);
      await ai.setToolPermission(kToolFull);
      expect(ai.toolPermission, kToolFull);
      expect(ai.effectiveSystemPrompt, contains('完全访问'));
      await ai.setToolPermission(kToolNone);
      expect(ai.toolPermission, kToolNone);
      expect(ai.effectiveSystemPrompt, contains('不要请求执行任何命令'));
      await ai.setToolPermission('bogus');
      expect(ai.toolPermission, kToolAsk);
      ai.dispose();
    });

    test('预览管线默认为空白视口', () {
      final p = PreviewPipeline();
      expect(p.model, isEmpty);
      // JSON 解析兼容旧字段
      final p2 = PreviewPipeline.fromJson({'model': 'builtin:cube'});
      expect(p2.model, 'builtin:cube');
    });

    test('提供商可切换模型集合：勾选 + 默认去重保序', () {
      final p = AiProviderConfig(
        id: 'p1',
        name: '测试',
        baseUrl: 'http://x/v1',
        model: 'default-model',
        selectedModels: ['a', 'default-model', 'b', 'a'],
      );
      expect(p.switchableModels, ['a', 'default-model', 'b']);
      // 反序列化兼容
      final p2 = AiProviderConfig.fromJson(p.toJson());
      expect(p2.selectedModels, ['a', 'default-model', 'b', 'a']);
    });

    test('完全访问：自动执行命令并回灌，深度上限 6 轮后停止', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen(_alwaysCommandHandler);
      final tmp = await Directory.systemTemp.createTemp('dzt_tool_test_');
      final ai = await AiController.create(home: tmp.path);
      await ai.setToolPermission(kToolFull);
      final provider = AiProviderConfig(
        id: 'p1',
        name: 'Fake',
        baseUrl: 'http://127.0.0.1:${server.port}/v1',
        apiKey: 'k',
        model: 'fake-chat',
      );
      await ai.saveProvider(provider, makeActive: true);
      try {
        await ai.send('执行任务');
        // 自动执行链在轮与轮之间会短暂空闲，轮询直到上下文消息数稳定 1.5s
        int lastCount = -1;
        DateTime stableSince = DateTime.now();
        final deadline = DateTime.now().add(const Duration(seconds: 25));
        while (DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          final saved = await ai.store.loadMessages(ai.conversationId);
          if (saved.length != lastCount) {
            lastCount = saved.length;
            stableSince = DateTime.now();
          } else if (DateTime.now().difference(stableSince).inMilliseconds > 1500) {
            break;
          }
        }
        final saved = await ai.store.loadMessages(ai.conversationId);
        final results =
            saved.where((m) => m.content.startsWith('[本地命令执行结果]')).length;
        final assistants =
            saved.where((m) => m.role == 'assistant').length;
        // 自动执行循环最多 6 轮：1 手动 + 6 自动 = 7 条 assistant
        expect(results, 6, reason: '命令应被执行 6 次（深度上限）');
        expect(assistants, 7, reason: '深度上限后应停止继续自动执行');
        expect(ai.isStreaming, isFalse);
      } finally {
        ai.dispose();
        await server.close(force: true);
        try {
          tmp.deleteSync(recursive: true);
        } catch (_) {}
      }
    }, timeout: const Timeout(Duration(seconds: 60)));
  });
}
