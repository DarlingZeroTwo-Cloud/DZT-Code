import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dzt_code/ai/ai_controller.dart';
import 'package:dzt_code/ai/ai_models.dart';
import 'package:dzt_code/ai/ai_panel.dart';
import 'package:dzt_code/main.dart';

void main() {
  test('任务状态辅助文案格式化', () {
    expect(formatElapsedSeconds(0), '0s');
    expect(formatElapsedSeconds(59), '59s');
    expect(formatElapsedSeconds(60), '1m');
    expect(formatElapsedSeconds(400), '6m 40s');
    expect(summarizeCommand('echo hi && date'), 'echo hi && date');
    expect(summarizeCommand('${'x' * 80}'), '${'x' * 48}…');
    expect(compactCommandMeta('退出码: 0  耗时: 128ms'), '0 · 128ms');
    expect(compactCommandMeta('退出码: 1  耗时: 3ms'), '1 · 3ms');
  });

  testWidgets('思考动画与单行命令工具条', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('dzt_activity_test_');
    final controller =
        (await tester.runAsync(() => AiController.create(home: tmp.path)))!;
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(DztCodeApp(controller: controller));
    await tester.pump();

    // 思考阶段：无命令运行，显示动画思考点与已处理耗时
    controller.turnStartedAt = DateTime.now();
    controller.turnFinishedAt = null;
    controller.notifyListeners();
    await tester.pump();

    expect(find.textContaining('已处理'), findsOneWidget);
    expect(find.text('正在思考'), findsOneWidget);

    // 命令执行阶段：状态头 + 单行工具条；输出默认折叠
    controller.messages.add(ChatMessage(
      role: 'user',
      content: '$kCommandResultTag\n\n\$ echo DZT-EXEC-OK\n\n'
          '退出码: 0  耗时: 18ms\n\n--- stdout ---\n'
          'LINE_ONE\nLINE_TWO\nLINE_THREE\nLINE_FOUR',
    ));
    controller.runningCommands = 1;
    controller.activeCommand = 'echo DZT-EXEC-OK';
    controller.notifyListeners();
    await tester.pump();

    expect(find.text('1 个后台任务运行中'), findsOneWidget);
    expect(find.textContaining('执行命令：echo DZT-EXEC-OK'), findsNWidgets(2));
    expect(find.text('0 · 18ms'), findsOneWidget);
    expect(find.byIcon(Icons.expand_more), findsWidgets);
    bool hasFullOutput() => tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .any((w) => (w.data ?? '').contains('LINE_FOUR'));
    expect(hasFullOutput(), isFalse);

    // 点击单行工具条展开完整输出
    await tester.tap(find.text('0 · 18ms'));
    await tester.pump();
    expect(hasFullOutput(), isTrue);

    controller.runningCommands = 0;
    controller.activeCommand = null;
    controller.turnFinishedAt = DateTime.now();
    controller.notifyListeners();
    await tester.pump();
    expect(find.text('1 个后台任务运行中'), findsNothing);

    await tester.binding.setSurfaceSize(null);
    tmp.deleteSync(recursive: true);
  });
}
