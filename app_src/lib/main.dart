import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'bridge.dart';
import 'state.dart';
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

/// 启动前确保后端桥接服务在线（打包后 backend/darling-backend 与 exe 同级）。
Process? _backendProc;

Future<void> ensureBackend() async {
  final api = BridgeClient();
  if (await api.ping()) return;

  // 定位后端可执行文件
  String? backend;
  final env = Platform.environment['DARLING_AI_BACKEND'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) {
    backend = env;
  } else {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final cands = [
      '$exeDir/backend/darling-backend.exe',
      '$exeDir/backend/darling-backend',
      '$exeDir/darling-backend.exe',
      '$exeDir/darling-backend',
    ];
    for (final c in cands) {
      if (File(c).existsSync()) {
        backend = c;
        break;
      }
    }
  }
  if (backend == null) {
    // 开发模式：未找到打包后端，依赖手动启动（当前 UI 阶段不阻塞启动）
    return;
  }
  try {
    // 不 detached：持有进程句柄，退出时能干净关闭（释放 GGUF 句柄）
    _backendProc =
        await Process.start(backend, [], mode: ProcessStartMode.normal);
  } catch (_) {}

  // 轮询等就绪（最长 15 秒）
  for (var i = 0; i < 50; i++) {
    await Future.delayed(const Duration(milliseconds: 300));
    if (await api.ping()) return;
  }
}

/// 关闭后端：先调 /api/shutdown 让它释放 GGUF 文件句柄，再杀进程
Future<void> shutdownBackend() async {
  // 仅当本进程拉起过后端时才需要关闭，避免在测试/外部后端场景下产生额外请求
  if (_backendProc == null) return;
  try {
    final uri = Uri.parse('http://127.0.0.1:19730/api/shutdown');
    await HttpClient().getUrl(uri).timeout(const Duration(seconds: 2));
  } catch (_) {}
  await Future.delayed(const Duration(milliseconds: 400));
  try {
    _backendProc?.kill();
  } catch (_) {}
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 构建异常可见化：显示带错误信息的红框，方便定位问题
  ErrorWidget.builder = (details) {
    return Material(
      color: const Color(0xFFFFF3F0),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '界面构建出错，请截图反馈：\n${details.exception}',
            style: const TextStyle(color: Color(0xFFB3261E), fontSize: 14),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  };
  await ensureBackend();
  final api = BridgeClient();
  final state = AppState(api);
  try {
    await state.load();
  } catch (_) {
    // 后端暂未启动：保留空状态，界面仍可正常展示
  }
  runApp(DztCodeApp(state: state));
}

class DztCodeApp extends StatefulWidget {
  final AppState state;
  const DztCodeApp({super.key, required this.state});

  @override
  State<DztCodeApp> createState() => _DztCodeAppState();
}

class _DztCodeAppState extends State<DztCodeApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // 退出时干净关闭后端，释放 GGUF 文件句柄（否则 Windows 删目录报占用）
    shutdownBackend();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      shutdownBackend();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return MaterialApp(
          title: 'DZT Code',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: state.themeMode,
          home: VSCodeShell(state: state),
        );
      },
    );
  }
}
