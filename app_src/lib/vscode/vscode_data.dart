/// DZT Code 演示工作区：文件树与示例内容。
/// 后续接入真正的工作区文件系统时，只需替换这份数据源。
class WorkspaceNode {
  final String name;
  final String path;
  final bool isFolder;
  final List<WorkspaceNode> children;

  /// 语言标识：dart / markdown / yaml / json / python / image / plaintext
  final String language;
  final String content;

  const WorkspaceNode.file(
    this.name,
    this.path, {
    this.language = 'plaintext',
    this.content = '',
  })  : isFolder = false,
        children = const [];

  const WorkspaceNode.folder(this.name, this.path, this.children)
      : isFolder = true,
        language = '',
        content = '';
}

class WorkspaceFileRef {
  final String name;
  final String path;
  final String language;
  final String content;
  const WorkspaceFileRef(this.name, this.path, this.language, this.content);
}

const String kReadmeContent = '''# DZT Code

DZT Code 是一个 VS Code 风格的本地 AI 编程工作台。
本版本先完成了 **深色 IDE 界面** 的重构，AI 能力将在后续版本接入。

## 当前能力

- 资源管理器、搜索、源代码管理、运行与调试、扩展五个侧边视图
- 标签页、面包屑、语法高亮、代码缩略图与行号
- 集成面板：问题、输出、调试控制台、终端
- 命令面板（Ctrl+Shift+P）与深色 / 浅色主题切换
- 状态栏：分支、问题数、行列、编码、语言模式

## 后续计划

- 接入 DZT AI 对话与代码补全
- 工作区真实文件读写
- 内置终端与任务运行
- 插件系统

> 这是从 darling-ai 重构而来的新项目。
''';

const String kMainDartContent = '''import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bridge.dart';
import 'state.dart';
import 'vscode/vscode_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ensureBackend();
  final state = AppState(BridgeClient());
  await state.load();
  runApp(DztCodeApp(state: state));
}

/// DZT Code 桌面应用入口
class DztCodeApp extends StatelessWidget {
  final AppState state;
  const DztCodeApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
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
''';

const String kShellSnippet = '''import 'package:flutter/material.dart';

import 'vscode_theme.dart';

/// VS Code 风格主框架：标题栏 + 活动栏 + 侧边栏 + 编辑器 + 面板 + 状态栏
class VSCodeShell extends StatefulWidget {
  final AppState state;
  const VSCodeShell({super.key, required this.state});

  @override
  State<VSCodeShell> createState() => _VSCodeShellState();
}

class _VSCodeShellState extends State<VSCodeShell> {
  int _activity = 0;
  bool _sidebarVisible = true;
  bool _panelVisible = true;

  @override
  Widget build(BuildContext context) {
    final palette = VSCodePalette.of(context);
    return Scaffold(
      backgroundColor: palette.editorBg,
      body: Column(
        children: [
          TitleMenuBar(palette: palette),
          Expanded(child: _buildWorkbench(palette)),
          StatusBar(palette: palette),
        ],
      ),
    );
  }
}
''';

const String kPubspecContent = '''name: dzt_code
description: "DZT Code - a VS Code style local AI coding workspace."
publish_to: 'none'
version: 1.0.0+1

environment:
  sdk: '>=3.4.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter
  http: ^1.2.0
  file_selector: ^1.0.3
  flutter_markdown_plus: ^1.0.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^4.0.0

flutter:
  uses-material-design: true
''';

const String kBuildYmlContent = '''name: build-dzt-code

on:
  workflow_dispatch:
  push:
    tags:
      - 'v*'

permissions:
  contents: write

jobs:
  build-windows:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
      - name: Build Flutter Windows
        run: |
          cd app
          flutter pub get
          flutter build windows --release
      - name: Upload artifact
        uses: actions/upload-artifact@v4
        with:
          name: dzt-code-windows
          path: app/build/windows/x64/runner/Release/
''';

const String kBridgeSnippet = '''"""DZT Code 本地桥接服务（示例片段）。"""

from fastapi import FastAPI
from pydantic import BaseModel

app = FastAPI(title="DZT Code Bridge")


class ChatRequest(BaseModel):
    model_id: str
    text: str


@app.get("/api/ping")
def ping():
    return {"ok": True, "name": "dzt-code"}


@app.post("/api/chat")
def chat(req: ChatRequest):
    # AI 对话逻辑将在后续版本接入
    return {"job": "pending"}
''';

const String kReleaseNotes = '''# DZT Code 发布说明

## v1.0.0 — 界面重构

- 全新的应用图标：DZT Code 深蓝色代码风格图标
- 重构为 VS Code 风格界面：
  - 自定义标题栏与菜单栏
  - 活动栏 + 可切换侧边栏（资源管理器 / 搜索 / 源代码管理 / 运行 / 扩展）
  - 编辑器标签页、面包屑、行号、语法高亮、代码缩略图
  - 集成面板（问题 / 输出 / 调试控制台 / 终端）
  - 状态栏与命令面板（Ctrl+Shift+P）
- 支持深色 / 浅色主题
- AI 对话、补全与终端执行将在后续版本接入
''';

const List<WorkspaceNode> kWorkspaceTree = [
  WorkspaceNode.folder('.github', '.github', [
    WorkspaceNode.folder('workflows', '.github/workflows', [
      WorkspaceNode.file('build.yml', '.github/workflows/build.yml',
          language: 'yaml', content: kBuildYmlContent),
    ]),
  ]),
  WorkspaceNode.folder('app', 'app', [
    WorkspaceNode.folder('lib', 'app/lib', [
      WorkspaceNode.file('main.dart', 'app/lib/main.dart',
          language: 'dart', content: kMainDartContent),
      WorkspaceNode.folder('vscode', 'app/lib/vscode', [
        WorkspaceNode.file('vscode_shell.dart', 'app/lib/vscode/vscode_shell.dart',
            language: 'dart', content: kShellSnippet),
      ]),
    ]),
    WorkspaceNode.file('pubspec.yaml', 'app/pubspec.yaml',
        language: 'yaml', content: kPubspecContent),
  ]),
  WorkspaceNode.folder('assets', 'assets', [
    WorkspaceNode.folder('icon', 'assets/icon', [
      WorkspaceNode.file('icon.png', 'assets/icon/icon.png',
          language: 'image'),
    ]),
  ]),
  WorkspaceNode.folder('backend', 'backend', [
    WorkspaceNode.file('bridge_server.py', 'backend/bridge_server.py',
        language: 'python', content: kBridgeSnippet),
  ]),
  WorkspaceNode.file('README.md', 'README.md',
      language: 'markdown', content: kReadmeContent),
  WorkspaceNode.file('release-notes.md', 'release-notes.md',
      language: 'markdown', content: kReleaseNotes),
];

/// 展平所有文件，供快速打开 / 搜索使用。
List<WorkspaceFileRef> flattenWorkspace() {
  final result = <WorkspaceFileRef>[];
  void walk(List<WorkspaceNode> nodes) {
    for (final n in nodes) {
      if (n.isFolder) {
        walk(n.children);
      } else {
        result.add(WorkspaceFileRef(n.name, n.path, n.language, n.content));
      }
    }
  }

  walk(kWorkspaceTree);
  return result;
}

/// 根据扩展名推断语言（新建文件 / 打开文件时使用）。
String languageForPath(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.dart')) return 'dart';
  if (lower.endsWith('.md')) return 'markdown';
  if (lower.endsWith('.yaml') || lower.endsWith('.yml')) return 'yaml';
  if (lower.endsWith('.json')) return 'json';
  if (lower.endsWith('.py')) return 'python';
  if (lower.endsWith('.png') || lower.endsWith('.jpg') || lower.endsWith('.ico')) {
    return 'image';
  }
  return 'plaintext';
}

/// 状态栏 / 面包屑使用的语言显示名。
String languageLabel(String language) {
  switch (language) {
    case 'dart':
      return 'Dart';
    case 'markdown':
      return 'Markdown';
    case 'yaml':
      return 'YAML';
    case 'json':
      return 'JSON';
    case 'python':
      return 'Python';
    case 'image':
      return '图像';
    default:
      return '纯文本';
  }
}

class ExtensionItem {
  final String name;
  final String publisher;
  final String description;
  final int downloads;
  final String initials;
  final int colorValue;
  final bool installed;

  const ExtensionItem({
    required this.name,
    required this.publisher,
    required this.description,
    required this.downloads,
    required this.initials,
    required this.colorValue,
    this.installed = false,
  });
}

const List<ExtensionItem> kExtensions = [
  ExtensionItem(
    name: 'DZT AI 助手',
    publisher: 'DZT',
    description: '本地 AI 对话、代码补全与重构，接入 DZT Code 工作台。',
    downloads: 1200000,
    initials: 'AI',
    colorValue: 0xFF0E639C,
    installed: true,
  ),
  ExtensionItem(
    name: '中文(简体)语言包',
    publisher: 'Microsoft',
    description: '为 VS Code 提供中文(简体)语言界面。',
    downloads: 8900000,
    initials: '中',
    colorValue: 0xFF007ACC,
    installed: true,
  ),
  ExtensionItem(
    name: 'Dart',
    publisher: 'Dart Code',
    description: 'Dart 语言支持与调试工具，提供代码补全和格式化。',
    downloads: 4200000,
    initials: 'D',
    colorValue: 0xFF00B4AB,
  ),
  ExtensionItem(
    name: 'Flutter',
    publisher: 'Dart Code',
    description: 'Flutter 移动端与桌面端开发支持。',
    downloads: 3800000,
    initials: 'F',
    colorValue: 0xFF02569B,
  ),
  ExtensionItem(
    name: 'GitLens',
    publisher: 'GitKraken',
    description: '增强 Git 能力，查看行内提交记录与历史。',
    downloads: 31000000,
    initials: 'G',
    colorValue: 0xFF764ABC,
  ),
  ExtensionItem(
    name: 'Prettier - Code formatter',
    publisher: 'Prettier',
    description: '代码格式化工具，支持多种语言。',
    downloads: 47000000,
    initials: 'P',
    colorValue: 0xFFC59600,
  ),
];
