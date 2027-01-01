import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dzt_code/ai/ai_controller.dart';
import 'package:dzt_code/ai/ai_models.dart';
import 'package:dzt_code/ai/markdown_view.dart';
import 'package:dzt_code/vscode/vscode_theme.dart';
import 'package:dzt_code/window_channel.dart';

void main() {
  group('Markdown 渲染与文本清理', () {
    test('sanitizeDisplayText 去除控制字符、零宽字符与替换符', () {
      final raw = 'A\u0000B\u0007C\u200BD\uFFFD\uFFFD\n\n\n\n\nE\r\nF';
      final cleaned = sanitizeDisplayText(raw);
      expect(cleaned.contains('ABCD'), isTrue);
      expect(cleaned.contains('\u0000'), isFalse);
      expect(cleaned.contains('\u0007'), isFalse);
      expect(cleaned.contains('\u200B'), isFalse);
      expect(cleaned.contains('\uFFFD'), isFalse);
      expect(cleaned.contains('A'), isTrue);
      expect(cleaned.contains('E\nF'), isTrue);
      expect(cleaned.contains('\n\n\n\n'), isFalse);
    });

    testWidgets('MarkdownView 渲染标题/粗体/列表/引用/表格/行内代码', (tester) async {
      final md = '# 标题\n\n'
          '这是 **加粗** 与 `行内代码` 以及 [链接](https://example.com)。\n\n'
          '> 一条引用\n\n'
          '- 项目 A\n- 项目 B\n\n'
          '1. 第一\n2. 第二\n\n'
          '| 列一 | 列二 |\n| :--- | ---: |\n| 甲 | 乙 |\n\n'
          '---\n';
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MarkdownView(text: md, palette: VSCodePalette.light),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.text('标题'), findsOneWidget);
      expect(find.textContaining('一条引用'), findsOneWidget);
      expect(find.text('项目 A'), findsOneWidget);
      expect(find.text('第一'), findsOneWidget);
      expect(find.text('甲'), findsOneWidget);
      expect(find.text('乙'), findsOneWidget);
      expect(find.textContaining('行内代码'), findsWidgets);
    });

    test('ChatMessage.internal 序列化兼容旧数据', () {
      final m = ChatMessage(role: 'user', content: kInternalContinueText, internal: true);
      final back = ChatMessage.fromJson(m.toJson());
      expect(back.internal, isTrue);
      expect(back.content, kInternalContinueText);
      expect(ChatMessage.fromJson({'role': 'user', 'content': 'hi'}).internal, isFalse);
    });

    test('命令结果标记定义一致', () {
      expect(kCommandResultTag, '[本地命令执行结果]');
      expect(isRunnableLanguage('BASH'), isTrue);
      expect(extractRunnableCommands('```bash\necho ok\n```'), ['echo ok']);
    });

    test('WindowChannel 在无插件测试环境下安全忽略', () async {
      await WindowChannel.minimize();
      await WindowChannel.toggleMaximize();
      await WindowChannel.close();
      await WindowChannel.move(10, -5);
    });
  });
}
