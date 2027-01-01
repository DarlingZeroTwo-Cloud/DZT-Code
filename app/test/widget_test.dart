import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dzt_code/bridge.dart';
import 'package:dzt_code/main.dart';
import 'package:dzt_code/state.dart';
import 'package:dzt_code/vscode/vscode_shell.dart';

void main() {
  testWidgets('DZT Code 工作台基础渲染', (WidgetTester tester) async {
    final state = AppState(BridgeClient());
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(DztCodeApp(state: state));

    // 标题栏、活动栏与欢迎页
    expect(find.byType(VSCodeShell), findsOneWidget);
    expect(find.text('DZT Code'), findsWidgets);
    expect(find.text('资源管理器'), findsOneWidget);
    expect(find.text('DZT-CODE'), findsOneWidget);
    expect(find.text('开始'), findsOneWidget);
  });

  testWidgets('打开文件与切换标签页', (WidgetTester tester) async {
    final state = AppState(BridgeClient());
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    await tester.pumpWidget(DztCodeApp(state: state));

    // 点击资源管理器中的 README.md
    await tester.tap(find.text('README.md').first);
    await tester.pumpAndSettle();
    expect(find.text('读取'), findsNothing);
    expect(find.text('DZT-CODE'), findsOneWidget);
    expect(find.text('README.md'), findsWidgets);
    expect(find.text('开始'), findsNothing);
  });
}
