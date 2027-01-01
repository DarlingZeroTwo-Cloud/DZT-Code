import 'package:flutter/material.dart';

import 'ai/ai_controller.dart';
import 'vscode/vscode_shell.dart';
import 'vscode/vscode_theme.dart';

/// DZT Code 主题（基于 VS Code Dark+ / Light+ 配色）。
ThemeData buildTheme(Brightness brightness) {
  final p = brightness == Brightness.dark
      ? VSCodePalette.dark
      : VSCodePalette.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.buttonBg,
    brightness: brightness,
  ).copyWith(
    primary: p.buttonBg,
    onPrimary: p.buttonFg,
    surface: p.editorBg,
    onSurface: p.editorFg,
    outline: p.widgetBorder,
    outlineVariant: p.widgetBorder,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.editorBg,
    canvasColor: p.menuBg,
    dividerColor: alphaColor(p.editorFg, 0.12),
    fontFamilyFallback: const [
      'Microsoft YaHei',
      'PingFang SC',
      'Segoe UI',
      'Noto Sans CJK SC',
      'DejaVu Sans',
    ],
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.editorFg,
      selectionColor: const Color(0xFF264F78),
      selectionHandleColor: p.focusBorder,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.menuBg,
        border: Border.all(color: p.widgetBorder),
        borderRadius: BorderRadius.circular(3),
      ),
      textStyle: TextStyle(fontSize: 12, color: p.menuFg),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      waitDuration: const Duration(milliseconds: 500),
    ),
  );
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (details) {
    return Material(
      color: const Color(0xFF1E1E1E),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '界面构建出错：\n${details.exception}',
            style: const TextStyle(color: Color(0xFFF48771), fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  };
  final controller = await AiController.create();
  runApp(DztCodeApp(controller: controller));
}

class DztCodeApp extends StatelessWidget {
  final AiController controller;
  const DztCodeApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: controller.settingsRevision,
      builder: (context, _, __) {
        final mode = controller.themeMode == 'light'
            ? ThemeMode.light
            : ThemeMode.dark;
        return MaterialApp(
          title: 'DZT Code',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: mode,
          home: VSCodeShell(ai: controller),
        );
      },
    );
  }
}
