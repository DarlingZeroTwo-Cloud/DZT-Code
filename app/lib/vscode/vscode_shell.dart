import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ai/ai_controller.dart';
import '../ai/ai_panel.dart';
import '../ai/settings_dialog.dart';
import '../preview/preview_pane.dart';
import 'vscode_data.dart';
import 'vscode_editor.dart';
import 'vscode_panel.dart';
import 'vscode_sidebar.dart';
import 'vscode_theme.dart';
import 'vscode_titlebar.dart';
import 'vscode_widgets.dart';
import '../window_channel.dart';

/// VS Code 风格工作台主界面。
/// 目前只负责界面层，AI 对话与真实文件系统将在后续版本接入。
class VSCodeShell extends StatefulWidget {
  final AiController ai;
  const VSCodeShell({super.key, required this.ai});

  @override
  State<VSCodeShell> createState() => _VSCodeShellState();
}

class _VSCodeShellState extends State<VSCodeShell> {
  // 活动栏 / 侧边栏（AI 优先布局：默认收起）
  int _activity = 0;
  bool _sidebarVisible = false;
  double _sidebarWidth = 250;

  // 底部面板（默认收起，可随时打开终端）
  bool _panelVisible = false;
  bool _panelMaximized = false;
  String _panelTab = 'terminal';
  double _panelHeight = 228;

  // 预览分区 & 右侧 AI 分区
  bool _previewVisible = true;
  double _previewWidth = 344;
  bool _aiVisible = true;
  double _aiWidth = 372;

  // 编辑器控制器（每个文件标签一个）
  final Map<String, CodeEditingController> _editControllers = {};
  bool _aiCompleting = false;
  int _statusLine = 1;
  int _statusCol = 1;

  // 编辑器标签页
  final List<EditorTab> _tabs = [
    EditorTab(
      id: 'welcome',
      name: '欢迎',
      path: '',
      language: 'markdown',
      content: '',
      isWelcome: true,
    ),
  ];
  String _activeTabId = 'welcome';
  int _cursorLine = 0;
  int _untitledSeq = 0;

  // 命令面板
  bool _paletteOpen = false;
  String _paletteMode = 'commands';
  String _paletteQuery = '';
  final TextEditingController _paletteCtrl = TextEditingController();
  final FocusNode _paletteFocus = FocusNode();

  // 右下角通知
  String? _notification;
  Timer? _notificationTimer;

  @override
  void initState() {
    super.initState();
    // 全局快捷键：不依赖当前焦点（点击侧边栏输入框后仍可触发）
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
    widget.ai.settingsRevision.addListener(_onSettingsChanged);
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    widget.ai.settingsRevision.removeListener(_onSettingsChanged);
    _notificationTimer?.cancel();
    _paletteCtrl.dispose();
    _paletteFocus.dispose();
    for (final c in _editControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  CodeEditingController? _controllerFor(EditorTab? tab, VSCodePalette p) {
    if (tab == null || tab.isWelcome || tab.language == 'image') return null;
    final existing = _editControllers[tab.id];
    if (existing != null) return existing;
    final c = CodeEditingController(
      text: tab.content,
      palette: p,
      language: tab.language,
      fontSize: widget.ai.editorFontSize,
    );
    _editControllers[tab.id] = c;
    return c;
  }

  void _onContentChanged(String text) {
    final tab = _activeTab;
    if (tab == null || tab.isWelcome) return;
    final wasDirty = tab.dirty;
    tab.content = text;
    tab.dirty = true;
    widget.ai.updateFileContent(tab.path, text);
    if (!wasDirty && mounted) setState(() {});
  }

  void _onCursorMoved(int line, int column) {
    if (_statusLine == line && _statusCol == column) return;
    setState(() {
      _statusLine = line;
      _statusCol = column;
    });
  }

  String _langFromCodeLabel(String label) {
    switch (label.trim().toLowerCase()) {
      case 'dart':
        return 'dart';
      case 'json':
        return 'json';
      case 'yaml':
      case 'yml':
        return 'yaml';
      case 'python':
      case 'py':
        return 'python';
      case 'markdown':
      case 'md':
        return 'markdown';
      default:
        return 'plaintext';
    }
  }

  void _applyAiCode(String code, String language) {
    final p = VSCodePalette.of(context);
    EditorTab? tab = _activeTab;
    if (tab == null || tab.isWelcome || tab.language == 'image') {
      _untitledSeq++;
      final lang = _langFromCodeLabel(language);
      String ext = 'txt';
      if (lang == 'dart') ext = 'dart';
      if (lang == 'json') ext = 'json';
      if (lang == 'yaml') ext = 'yaml';
      if (lang == 'python') ext = 'py';
      if (lang == 'markdown') ext = 'md';
      final id = 'ai-${DateTime.now().millisecondsSinceEpoch}';
      tab = EditorTab(
        id: id,
        name: 'AI生成-$_untitledSeq.$ext',
        path: id,
        language: lang,
        content: code,
        dirty: true,
      );
      _tabs.add(tab);
      _activeTabId = id;
      _editControllers[id] = CodeEditingController(
        text: code,
        palette: p,
        language: lang,
        fontSize: widget.ai.editorFontSize,
      );
      widget.ai.updateFileContent(id, code);
    } else {
      final ctrl = _controllerFor(tab, p);
      if (ctrl != null) {
        ctrl.value = TextEditingValue(
          text: code,
          selection: TextSelection.collapsed(offset: code.length),
        );
        tab.content = code;
        tab.dirty = true;
        widget.ai.updateFileContent(tab.path, code);
      }
    }
    setState(() {
      _cursorLine = 0;
      _statusLine = 1;
      _statusCol = 1;
    });
    _showNotification('AI 代码已应用到编辑器：${tab.name}');
  }

  Future<void> _aiComplete() async {
    if (_aiCompleting) return;
    final tab = _activeTab;
    if (tab == null || tab.isWelcome || tab.language == 'image') {
      _showNotification('请先打开一个代码文件，再使用 AI 补全');
      return;
    }
    if (!widget.ai.isConfigured) {
      _showNotification('请先在设置中配置 AI 提供商与模型');
      return;
    }
    final p = VSCodePalette.of(context);
    final ctrl = _controllerFor(tab, p);
    if (ctrl == null) return;
    final text = ctrl.text;
    final sel = ctrl.selection;
    final start = sel.isValid ? sel.start.clamp(0, text.length) : text.length;
    final end = sel.isValid ? sel.end.clamp(0, text.length) : text.length;
    setState(() => _aiCompleting = true);
    try {
      final completion = await widget.ai.completeCode(
        language: tab.language,
        filePath: tab.path,
        before: text.substring(0, start),
        after: text.substring(end),
      );
      if (!mounted) return;
      if (completion.trim().isEmpty) {
        _showNotification('AI 没有返回补全内容');
        return;
      }
      final newText = text.substring(0, start) + completion + text.substring(end);
      final newOffset = start + completion.length;
      ctrl.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newOffset),
      );
      tab.content = newText;
      tab.dirty = true;
      widget.ai.updateFileContent(tab.path, newText);
      _showNotification('已插入 AI 补全内容（${completion.length} 字符）');
    } catch (e) {
      if (mounted) _showNotification('AI 补全失败：$e');
    } finally {
      if (mounted) setState(() => _aiCompleting = false);
    }
  }

  void _askAiPipeline() {
    final current = const JsonEncoder.withIndent('  ').convert(widget.ai.pipeline.toJson());
    if (!_aiVisible) setState(() => _aiVisible = true);
    widget.ai.send(
      '请优化/修改当前的 3D 预览管线。只返回一个 JSON 代码块，字段包括 model、autoRotate、speed、yaw、pitch、zoom、scale、color、background、wireframe。当前管线：\n```json\n$current\n```',
    );
  }

  void _openSettings({int category = 0}) {
    showDialog<void>(
      context: context,
      builder: (_) => SettingsDialog(ai: widget.ai, initialCategory: category),
    );
  }

  EditorTab? get _activeTab {
    for (final t in _tabs) {
      if (t.id == _activeTabId) return t;
    }
    return null;
  }

  bool _handleGlobalKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && _paletteOpen) {
      _closePalette();
      return true;
    }
    if (!keyboard.isControlPressed) return false;
    final shift = keyboard.isShiftPressed;
    if (key == LogicalKeyboardKey.keyP) {
      if (shift) {
        _openPalette();
      } else {
        _openQuickOpen();
      }
      return true;
    }
    if (key == LogicalKeyboardKey.space) {
      _aiComplete();
      return true;
    }
    if (shift) {
      if (key == LogicalKeyboardKey.keyA) {
        setState(() => _aiVisible = !_aiVisible);
        return true;
      }
      if (key == LogicalKeyboardKey.keyE) {
        _executeAction('activity.0');
        return true;
      }
      if (key == LogicalKeyboardKey.keyF) {
        _executeAction('activity.1');
        return true;
      }
      if (key == LogicalKeyboardKey.keyG) {
        _executeAction('activity.2');
        return true;
      }
      if (key == LogicalKeyboardKey.keyD) {
        _executeAction('activity.3');
        return true;
      }
      if (key == LogicalKeyboardKey.keyX) {
        _executeAction('activity.4');
        return true;
      }
      if (key == LogicalKeyboardKey.keyM) {
        _executeAction('panel.problems');
        return true;
      }
      return false;
    }
    if (key == LogicalKeyboardKey.keyB) {
      _toggleSidebar();
      return true;
    }
    if (key == LogicalKeyboardKey.keyJ) {
      _togglePanel();
      return true;
    }
    if (key == LogicalKeyboardKey.backquote) {
      _showPanel('terminal');
      return true;
    }
    if (key == LogicalKeyboardKey.keyS) {
      _saveActive();
      return true;
    }
    if (key == LogicalKeyboardKey.keyN) {
      _newUntitled();
      return true;
    }
    if (key == LogicalKeyboardKey.keyW) {
      _closeActive();
      return true;
    }
    return false;
  }

  // ---------------- 通知 ----------------
  void _showNotification(String text) {
    _notificationTimer?.cancel();
    setState(() => _notification = text);
    _notificationTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _notification = null);
    });
  }

  // ---------------- 标签页 ----------------
  void _openPath(String path) {
    for (final t in _tabs) {
      if (t.id == path) {
        setState(() {
          _activeTabId = path;
          _cursorLine = 0;
        });
        return;
      }
    }
    WorkspaceFileRef? ref;
    for (final f in flattenWorkspace()) {
      if (f.path == path) {
        ref = f;
        break;
      }
    }
    if (ref == null) {
      _showNotification('找不到文件：$path');
      return;
    }
    final file = ref;
    setState(() {
      _tabs.add(EditorTab(
        id: file.path,
        name: file.name,
        path: file.path,
        language: file.language,
        content: widget.ai.fileContent(file.path, file.content),
      ));
      _activeTabId = file.path;
      _cursorLine = 0;
      _statusLine = 1;
      _statusCol = 1;
    });
  }

  void _openWelcome() {
    for (final t in _tabs) {
      if (t.isWelcome) {
        setState(() {
          _activeTabId = t.id;
          _cursorLine = 0;
        });
        return;
      }
    }
    setState(() {
      _tabs.insert(
        0,
        EditorTab(
          id: 'welcome',
          name: '欢迎',
          path: '',
          language: 'markdown',
          content: '',
          isWelcome: true,
        ),
      );
      _activeTabId = 'welcome';
      _cursorLine = 0;
    });
  }

  void _newUntitled() {
    setState(() {
      _untitledSeq++;
      final id = 'untitled-$_untitledSeq';
      _tabs.add(EditorTab(
        id: id,
        name: '未命名-$_untitledSeq',
        path: id,
        language: 'plaintext',
        content: '',
      ));
      _activeTabId = id;
      _cursorLine = 0;
    });
  }

  void _activateTab(String id) {
    if (_activeTabId == id) return;
    setState(() {
      _activeTabId = id;
      _cursorLine = 0;
      _statusLine = 1;
      _statusCol = 1;
    });
  }

  void _closeTab(String id) {
    final index = _tabs.indexWhere((t) => t.id == id);
    if (index < 0) return;
    final wasActive = _activeTabId == id;
    final ctrl = _editControllers.remove(id);
    ctrl?.dispose();
    setState(() {
      _tabs.removeAt(index);
      if (wasActive) {
        if (_tabs.isEmpty) {
          _activeTabId = '';
        } else {
          _activeTabId = _tabs[math.min(index, _tabs.length - 1)].id;
        }
        _cursorLine = 0;
      }
    });
  }

  void _closeActive() {
    if (_activeTabId.isNotEmpty) _closeTab(_activeTabId);
  }

  void _saveActive() {
    final t = _activeTab;
    if (t == null || t.isWelcome) return;
    if (t.dirty) setState(() => t.dirty = false);
    _showNotification('已保存 ${t.name}');
  }

  // ---------------- 视图切换 ----------------
  void _selectActivity(int index) {
    setState(() {
      if (_activity == index && _sidebarVisible) {
        _sidebarVisible = false;
      } else {
        _activity = index;
        _sidebarVisible = true;
      }
    });
  }

  void _toggleSidebar() => setState(() => _sidebarVisible = !_sidebarVisible);

  void _togglePanel() => setState(() => _panelVisible = !_panelVisible);

  void _showPanel(String tab) {
    setState(() {
      _panelVisible = true;
      _panelTab = tab;
      _panelMaximized = false;
    });
  }

  void _toggleTheme() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final next = isDark ? 'light' : 'dark';
    widget.ai.setThemeMode(next);
    _showNotification('颜色主题已切换为 ${next == 'dark' ? 'Dark+' : 'Light+'}');
  }

  // ---------------- 命令面板 ----------------
  void _openPalette({String mode = 'commands'}) {
    setState(() {
      _paletteMode = mode;
      _paletteOpen = true;
      _paletteQuery = '';
      _paletteCtrl.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _paletteFocus.requestFocus();
    });
  }

  void _openQuickOpen() => _openPalette(mode: 'files');

  void _closePalette() {
    if (!_paletteOpen) return;
    setState(() => _paletteOpen = false);
  }

  List<_PaletteItem> _paletteSource() {
    if (_paletteMode == 'files') {
      return [
        for (final f in flattenWorkspace())
          _PaletteItem(
            label: f.name,
            subtitle: f.path,
            path: f.path,
            language: f.language,
          ),
      ];
    }
    return const [
      _PaletteItem(
        label: '文件: 新建文本文件',
        shortcut: 'Ctrl+N',
        action: 'file.new',
      ),
      _PaletteItem(
        label: '文件: 保存',
        shortcut: 'Ctrl+S',
        action: 'file.save',
      ),
      _PaletteItem(
        label: '文件: 关闭编辑器',
        shortcut: 'Ctrl+W',
        action: 'file.close',
      ),
      _PaletteItem(
        label: '首选项: 颜色主题（切换深色 / 浅色）',
        action: 'theme.toggle',
      ),
      _PaletteItem(
        label: '视图: 切换侧边栏可见性',
        shortcut: 'Ctrl+B',
        action: 'view.toggleSidebar',
      ),
      _PaletteItem(
        label: '视图: 切换面板',
        shortcut: 'Ctrl+J',
        action: 'view.togglePanel',
      ),
      _PaletteItem(
        label: '视图: 切换预览分区',
        action: 'view.togglePreview',
      ),
      _PaletteItem(
        label: '视图: 切换 AI 面板',
        shortcut: 'Ctrl+Shift+A',
        action: 'view.toggleAi',
      ),
      _PaletteItem(
        label: 'AI: 补全当前代码',
        shortcut: 'Ctrl+Space',
        action: 'ai.complete',
      ),
      _PaletteItem(
        label: 'AI: 打开设置',
        action: 'ai.settings',
      ),
      _PaletteItem(
        label: '转到: 转到文件…',
        shortcut: 'Ctrl+P',
        action: 'view.quickOpen',
      ),
      _PaletteItem(
        label: '终端: 新建终端',
        shortcut: 'Ctrl+Shift+`',
        action: 'terminal.new',
      ),
      _PaletteItem(
        label: '视图: 显示问题',
        shortcut: 'Ctrl+Shift+M',
        action: 'panel.problems',
      ),
      _PaletteItem(
        label: '视图: 显示输出',
        shortcut: 'Ctrl+Shift+U',
        action: 'panel.output',
      ),
      _PaletteItem(
        label: '视图: 显示资源管理器',
        shortcut: 'Ctrl+Shift+E',
        action: 'activity.0',
      ),
      _PaletteItem(
        label: '视图: 显示搜索',
        shortcut: 'Ctrl+Shift+F',
        action: 'activity.1',
      ),
      _PaletteItem(
        label: '视图: 显示源代码管理',
        shortcut: 'Ctrl+Shift+G',
        action: 'activity.2',
      ),
      _PaletteItem(
        label: '视图: 显示运行和调试',
        shortcut: 'Ctrl+Shift+D',
        action: 'activity.3',
      ),
      _PaletteItem(
        label: '视图: 显示扩展',
        shortcut: 'Ctrl+Shift+X',
        action: 'activity.4',
      ),
      _PaletteItem(
        label: '帮助: 欢迎',
        action: 'help.welcome',
      ),
      _PaletteItem(
        label: '帮助: 关于 DZT Code',
        action: 'help.about',
      ),
    ];
  }

  List<_PaletteItem> _filteredPaletteItems() {
    final source = _paletteSource();
    final q = _paletteQuery.trim().toLowerCase();
    if (q.isEmpty) return source;
    final tokens = q.split(RegExp(r'\s+'));
    return source.where((item) {
      final hay = '${item.label} ${item.subtitle ?? ''}'.toLowerCase();
      return tokens.every(hay.contains);
    }).toList();
  }

  void _runPaletteItem(_PaletteItem item) {
    _closePalette();
    if (item.path != null) {
      _openPath(item.path!);
    } else if (item.action != null) {
      _executeAction(item.action!);
    }
  }

  // ---------------- 菜单 / 命令动作 ----------------
  void _executeAction(String action) {
    switch (action) {
      case 'file.new':
        _newUntitled();
        break;
      case 'file.open':
        _openPalette(mode: 'files');
        break;
      case 'file.openFolder':
        _showNotification('打开文件夹：当前为演示工作区 DZT-CODE，真实文件系统将在后续版本接入');
        break;
      case 'file.save':
      case 'file.saveAs':
        _saveActive();
        break;
      case 'file.preferences':
        _openSettings(category: 1);
        break;
      case 'file.close':
        _closeActive();
        break;
      case 'app.exit':
        WindowChannel.close();
        break;
      case 'window.minimize':
        WindowChannel.minimize();
        break;
      case 'window.maximize':
        WindowChannel.toggleMaximize();
        break;
      case 'theme.toggle':
        _toggleTheme();
        break;
      case 'view.palette':
        _openPalette();
        break;
      case 'view.quickOpen':
        _openQuickOpen();
        break;
      case 'view.toggleSidebar':
        _toggleSidebar();
        break;
      case 'view.togglePanel':
        _togglePanel();
        break;
      case 'view.togglePreview':
        setState(() => _previewVisible = !_previewVisible);
        break;
      case 'view.toggleAi':
        setState(() => _aiVisible = !_aiVisible);
        break;
      case 'ai.complete':
        _aiComplete();
        break;
      case 'ai.settings':
        _openSettings();
        break;
      case 'view.openView':
        _showNotification('打开视图：请使用命令面板（Ctrl+Shift+P）');
        break;
      case 'view.appearance':
        _showNotification('外观：内置 Dark+ 与 Light+ 两套主题，可用“首选项: 颜色主题”切换');
        break;
      case 'panel.problems':
        _showPanel('problems');
        break;
      case 'panel.output':
        _showPanel('output');
        break;
      case 'terminal.new':
        _showPanel('terminal');
        break;
      case 'terminal.split':
        _showNotification('拆分终端：将在接入真实终端后提供');
        break;
      case 'terminal.runTask':
        _showNotification('运行任务：将在接入任务系统后提供');
        break;
      case 'help.welcome':
        _openWelcome();
        break;
      case 'help.about':
        _showAboutDialog();
        break;
      case 'help.docs':
        _showNotification('文档：当前为界面重构预览，后续补充使用文档');
        break;
      case 'run.start':
      case 'run.startNoDebug':
        setState(() {
          _activity = 3;
          _sidebarVisible = true;
        });
        _showNotification('启动调试：调试器将在后续版本接入');
        break;
      case 'run.breakpoint':
      case 'run.newBreakpoint':
        _showNotification('断点：待编辑器支持文本编辑与调试后可用');
        break;
      default:
        if (action.startsWith('activity.')) {
          final index = int.tryParse(action.substring('activity.'.length));
          if (index != null) {
            setState(() {
              _activity = index;
              _sidebarVisible = true;
            });
          }
        } else if (action.startsWith('window.')) {
          _showNotification('窗口控制：当前为界面演示版本');
        } else if (action.startsWith('edit.') ||
            action.startsWith('select.') ||
            action.startsWith('goto.')) {
          _showNotification('该编辑命令将在接入文本编辑器后可用');
        } else {
          _showNotification('该命令将在后续版本接入');
        }
    }
  }

  void _showAboutDialog() {
    final p = VSCodePalette.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: p.menuBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: p.widgetBorder),
        ),
        child: Container(
          width: 400,
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/icon.png', width: 64, height: 64),
              const SizedBox(height: 12),
              Text(
                'DZT Code',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: p.editorFg,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '版本 1.2.0 · AI 驱动的工作台',
                style: TextStyle(
                  fontSize: 12.5,
                  color: alphaColor(p.editorFg, 0.65),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '以 AI 为核心的本地编程工作台：右侧常驻 AI 面板、本地无限上下文、\nAI 代码补全、3D / VRM 预览与管线编辑。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.6,
                  color: alphaColor(p.editorFg, 0.72),
                ),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: TextButton.styleFrom(
                    foregroundColor: p.link,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('关闭', style: TextStyle(fontSize: 13)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- 构建 ----------------
  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    final tab = _activeTab;
    final windowTitle = (tab != null && !tab.isWelcome)
        ? '${tab.name} - DZT Code'
        : 'DZT Code';
    final language = (tab != null && !tab.isWelcome) ? tab.language : 'plaintext';

    return Scaffold(
      backgroundColor: p.editorBg,
      body: Focus(
        autofocus: true,
        child: Stack(
            children: [
              Column(
                children: [
                  VscodeTitleBar(
                    palette: p,
                    windowTitle: windowTitle,
                    onAction: _executeAction,
                    onToggleAi: () => setState(() => _aiVisible = !_aiVisible),
                    aiVisible: _aiVisible,
                    onTogglePreview: () => setState(() => _previewVisible = !_previewVisible),
                    previewVisible: _previewVisible,
                  ),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        VscodeActivityBar(
                          palette: p,
                          active: _activity,
                          sidebarVisible: _sidebarVisible,
                          onSelect: _selectActivity,
                          onAccount: () =>
                              _showNotification('账户：本地模式，无需登录'),
                          onSettings: () => _openPalette(),
                        ),
                        if (_sidebarVisible) ...[
                          Container(
                            width: _sidebarWidth,
                            decoration: BoxDecoration(
                              color: p.sideBarBg,
                              border: Border(
                                right: BorderSide(color: p.sideBarBorder),
                              ),
                            ),
                            child: VscodeSidebar(
                              palette: p,
                              activity: _activity,
                              tabs: _tabs,
                              activeTabId: _activeTabId,
                              onActivateTab: _activateTab,
                              onCloseTab: _closeTab,
                              onOpenPath: _openPath,
                              onNewFile: _newUntitled,
                              onToast: _showNotification,
                            ),
                          ),
                          _ResizeHandle(
                            axis: Axis.horizontal,
                            palette: p,
                            onDrag: (details) {
                              setState(() {
                                _sidebarWidth = (_sidebarWidth + details.delta.dx)
                                    .clamp(170.0, 480.0);
                              });
                            },
                          ),
                        ],
                        Expanded(child: _buildEditorColumn(p, tab)),
                        if (_aiVisible) ...[
                          _ResizeHandle(
                            axis: Axis.horizontal,
                            palette: p,
                            onDrag: (details) {
                              setState(() {
                                _aiWidth = (_aiWidth - details.delta.dx)
                                    .clamp(300.0, 620.0);
                              });
                            },
                          ),
                          SizedBox(
                            width: _aiWidth,
                            child: AiPanel(
                              ai: widget.ai,
                              onOpenSettings: () => _openSettings(),
                              onCollapse: () => setState(() => _aiVisible = false),
                              onApplyCode: _applyAiCode,
                              onCompleteCode: _aiComplete,
                              onAskPreview: _askAiPipeline,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  VscodeStatusBar(
                    palette: p,
                    panelVisible: _panelVisible,
                    language: language,
                    line: _statusLine,
                    column: _statusCol,
                    onTogglePanel: _togglePanel,
                    onShowProblems: () => _showPanel('problems'),
                    onLanguageTap: () => _openPalette(mode: 'commands'),
                    onToast: _showNotification,
                  ),
                ],
              ),
              if (_paletteOpen) _buildPaletteOverlay(p),
              if (_notification != null) _buildNotification(p),
            ],
          ),
      ),
    );
  }

  Widget _buildEditorColumn(VSCodePalette p, EditorTab? tab) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final maxPanel = math.max(90.0, h - 130.0);
        final rawPanel = _panelMaximized ? h * 0.64 : _panelHeight;
        final panelHeight = rawPanel.clamp(90.0, maxPanel).toDouble();
        final controller = _controllerFor(tab, p);
        final editor = VscodeEditorArea(
          palette: p,
          tabs: _tabs,
          activeTabId: tab?.id,
          cursorLine: _cursorLine,
          onActivate: _activateTab,
          onClose: _closeTab,
          onCursorLine: (line) => setState(() => _cursorLine = line),
          onNewFile: _newUntitled,
          onOpenFile: () => _openPalette(mode: 'files'),
          onOpenFolder: () => _executeAction('file.openFolder'),
          onCloneRepo: () => _showNotification('克隆 Git 仓库：后续版本接入'),
          onOpenPalette: () => _openPalette(),
          onOpenRecent: (name) =>
              _showNotification('打开最近项目：$name（界面演示）'),
          editingController: controller,
          onContentChanged: _onContentChanged,
          onCursorMoved: _onCursorMoved,
          onAiComplete: _aiComplete,
          aiCompleting: _aiCompleting,
          bgImagePath: widget.ai.bgImage,
          bgOpacity: widget.ai.bgOpacity,
          bgBlur: widget.ai.bgBlur,
          editorFontSize: widget.ai.editorFontSize,
          previewVisible: _previewVisible,
          onTogglePreview: () => setState(() => _previewVisible = !_previewVisible),
        );
        return Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: editor),
                  if (_previewVisible) ...[
                    _ResizeHandle(
                      axis: Axis.horizontal,
                      palette: p,
                      onDrag: (details) {
                        setState(() {
                          _previewWidth = (_previewWidth - details.delta.dx)
                              .clamp(260.0, 620.0);
                        });
                      },
                    ),
                    SizedBox(
                      width: _previewWidth,
                      child: PreviewPane(
                        ai: widget.ai,
                        onAskAi: _askAiPipeline,
                        onOpenSettings: () => _openSettings(category: 4),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_panelVisible) ...[
              _ResizeHandle(
                axis: Axis.vertical,
                palette: p,
                onDrag: (details) {
                  setState(() {
                    _panelMaximized = false;
                    _panelHeight = (_panelHeight - details.delta.dy)
                        .clamp(90.0, maxPanel)
                        .toDouble();
                  });
                },
              ),
              SizedBox(
                height: panelHeight,
                child: VscodePanel(
                  palette: p,
                  active: _panelTab,
                  onSelect: (t) => _showPanel(t),
                  onClose: () => setState(() => _panelVisible = false),
                  onToggleMaximize: () =>
                      setState(() => _panelMaximized = !_panelMaximized),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildPaletteOverlay(VSCodePalette p) {
    final items = _filteredPaletteItems();
    final isFiles = _paletteMode == 'files';
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _closePalette,
        child: Container(
          color: Colors.black.withAlpha(46),
          alignment: Alignment.topCenter,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: 620,
                  constraints: const BoxConstraints(maxHeight: 430),
                  decoration: BoxDecoration(
                    color: p.menuBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: p.widgetBorder),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(p.isDark ? 120 : 50),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: alphaColor(p.menuFg, 0.12),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            if (!isFiles)
                              Padding(
                                padding: const EdgeInsets.only(right: 7),
                                child: Text(
                                  '>',
                                  style: TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 15,
                                    color: alphaColor(p.menuFg, 0.7),
                                  ),
                                ),
                              ),
                            Expanded(
                              child: TextField(
                                controller: _paletteCtrl,
                                focusNode: _paletteFocus,
                                autofocus: true,
                                style: TextStyle(fontSize: 13, color: p.menuFg),
                                cursorColor: p.focusBorder,
                                cursorWidth: 1,
                                onChanged: (v) =>
                                    setState(() => _paletteQuery = v),
                                onSubmitted: (_) {
                                  final list = _filteredPaletteItems();
                                  if (list.isNotEmpty) _runPaletteItem(list.first);
                                },
                                decoration: InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  hintText: isFiles
                                      ? '按名称搜索文件'
                                      : '键入以搜索命令',
                                  hintStyle: TextStyle(
                                    fontSize: 13,
                                    color: alphaColor(p.menuFg, 0.45),
                                  ),
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            '没有匹配项',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: alphaColor(p.menuFg, 0.55),
                            ),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView.builder(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: items.length,
                            itemBuilder: (context, i) => _PaletteRow(
                              palette: p,
                              item: items[i],
                              onTap: () => _runPaletteItem(items[i]),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotification(VSCodePalette p) {
    return Positioned(
      right: 12,
      bottom: 34,
      child: Container(
        width: 340,
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: p.notificationBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: p.widgetBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(p.isDark ? 120 : 45),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(Icons.info_outline, size: 16, color: p.link),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _notification!,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: p.editorFg,
                ),
              ),
            ),
            const SizedBox(width: 4),
            _MiniIcon(
              icon: Icons.close,
              color: alphaColor(p.editorFg, 0.7),
              onTap: () => setState(() => _notification = null),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniIcon extends StatefulWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _MiniIcon({required this.icon, required this.color, required this.onTap});

  @override
  State<_MiniIcon> createState() => _MiniIconState();
}

class _MiniIconState extends State<_MiniIcon> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: _hover ? alphaColor(Colors.white, 0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(3),
          ),
          alignment: Alignment.center,
          child: Icon(widget.icon, size: 14, color: widget.color),
        ),
      ),
    );
  }
}

class _ResizeHandle extends StatefulWidget {
  final Axis axis;
  final VSCodePalette palette;
  final ValueChanged<DragUpdateDetails> onDrag;

  const _ResizeHandle({
    required this.axis,
    required this.palette,
    required this.onDrag,
  });

  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<_ResizeHandle> {
  bool _hover = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final horizontal = widget.axis == Axis.horizontal;
    final active = _hover || _dragging;
    return MouseRegion(
      cursor: horizontal
          ? SystemMouseCursors.resizeLeftRight
          : SystemMouseCursors.resizeUpDown,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: horizontal
            ? (_) => setState(() => _dragging = true)
            : null,
        onHorizontalDragEnd: horizontal
            ? (_) => setState(() => _dragging = false)
            : null,
        onHorizontalDragUpdate: horizontal ? widget.onDrag : null,
        onVerticalDragStart:
            horizontal ? null : (_) => setState(() => _dragging = true),
        onVerticalDragEnd:
            horizontal ? null : (_) => setState(() => _dragging = false),
        onVerticalDragUpdate: horizontal ? null : widget.onDrag,
        child: SizedBox(
          width: horizontal ? 4 : double.infinity,
          height: horizontal ? double.infinity : 4,
          child: Align(
            alignment: horizontal ? Alignment.centerRight : Alignment.bottomCenter,
            child: Container(
              width: horizontal ? (active ? 1.5 : 0.5) : double.infinity,
              height: horizontal ? double.infinity : (active ? 1.5 : 0.5),
              color: active ? p.focusBorder : alphaColor(p.sideBarBorder, 0.8),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaletteItem {
  final String label;
  final String? subtitle;
  final String? shortcut;
  final String? action;
  final String? path;
  final String? language;

  const _PaletteItem({
    required this.label,
    this.subtitle,
    this.shortcut,
    this.action,
    this.path,
    this.language,
  });
}

class _PaletteRow extends StatefulWidget {
  final VSCodePalette palette;
  final _PaletteItem item;
  final VoidCallback onTap;

  const _PaletteRow({
    required this.palette,
    required this.item,
    required this.onTap,
  });

  @override
  State<_PaletteRow> createState() => _PaletteRowState();
}

class _PaletteRowState extends State<_PaletteRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final item = widget.item;
    final isFile = item.path != null;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          color: _hover ? p.menuHoverBg : Colors.transparent,
          child: Row(
            children: [
              if (isFile) ...[
                FileTypeIcon(
                  name: item.label,
                  language: item.language ?? 'plaintext',
                  size: 15,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: item.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: _hover ? Colors.white : p.menuFg,
                        ),
                      ),
                      if (item.subtitle != null)
                        TextSpan(
                          text: '   ${item.subtitle!}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _hover
                                ? alphaColor(Colors.white, 0.7)
                                : alphaColor(p.menuFg, 0.45),
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (item.shortcut != null)
                Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Text(
                    item.shortcut!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: _hover
                          ? alphaColor(Colors.white, 0.75)
                          : alphaColor(p.menuFg, 0.55),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
