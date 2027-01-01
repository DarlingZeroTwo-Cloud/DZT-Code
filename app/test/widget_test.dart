import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dzt_code/ai/ai_controller.dart';
import 'package:dzt_code/ai/ai_models.dart';
import 'package:dzt_code/ai/ai_store.dart';
import 'package:dzt_code/main.dart';
import 'package:dzt_code/vscode/vscode_shell.dart';

void main() {
  testWidgets('DZT Code 工作台基础渲染（AI 面板 + 预览 + 编辑器）', (WidgetTester tester) async {
    final tmp = Directory.systemTemp.createTempSync('dzt_code_test_');
    final controller = (await tester.runAsync(() => AiController.create(home: tmp.path)))!;
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(DztCodeApp(controller: controller));
    await tester.pump();

    expect(find.byType(VSCodeShell), findsOneWidget);
    expect(find.text('DZT AI'), findsOneWidget);
    expect(find.text('预览'), findsOneWidget);
    expect(find.text('开始'), findsOneWidget);
    expect(find.text('尚未配置 AI 提供商。设置接口地址、密钥与模型后即可开始对话。'), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('资源管理器打开 README 并进入可编辑代码视图', (WidgetTester tester) async {
    final tmp = Directory.systemTemp.createTempSync('dzt_code_test_');
    final controller = (await tester.runAsync(() => AiController.create(home: tmp.path)))!;
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(DztCodeApp(controller: controller));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.file_copy_outlined));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('README.md').first);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('开始'), findsNothing);
    expect(find.text('AI 补全'), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);
    await tester.binding.setSurfaceSize(null);
  });

  test('本地无限上下文：追加存储并按时间升序读取', () async {
    final tmp = await Directory.systemTemp.createTemp('dzt_store_test_');
    final store = await LocalStore.open(homeOverride: tmp.path);
    const id = 'conv_test';
    final base = DateTime(2026, 1, 1).millisecondsSinceEpoch.toDouble();
    await store.appendMessage(id, ChatMessage(role: 'user', content: '时间较晚的消息', ts: base + 2000));
    await store.appendMessage(id, ChatMessage(role: 'user', content: '时间较早的消息', ts: base + 1000));
    final msgs = await store.loadMessages(id);
    expect(msgs.length, 2);
    expect(msgs.first.content, '时间较早的消息');
    expect(msgs.last.content, '时间较晚的消息');
    final stats = await store.contextStats();
    expect(stats.messages, 2);
    expect(stats.bytes, greaterThan(0));
  });

  test('预览管线 JSON 可从 AI 代码块中解析', () {
    final p = PreviewPipeline.tryParse(
      '```json\n{"model":"builtin:cube","speed":45,"autoRotate":true,"color":"#4FC3F7"}\n```',
    );
    expect(p, isNotNull);
    expect(p!.model, 'builtin:cube');
    expect(p.speed, 45);
    expect(p.autoRotate, isTrue);
    expect(p.color, '#4FC3F7');
  });
}
