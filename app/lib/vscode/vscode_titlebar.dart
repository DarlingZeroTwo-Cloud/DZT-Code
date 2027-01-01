import 'package:flutter/material.dart';

import '../window_channel.dart';
import 'vscode_theme.dart';
import 'vscode_widgets.dart';

class _MenuEntry {
  final String label;
  final String? shortcut;
  final String action;
  final bool separator;
  const _MenuEntry(this.label, this.action, {this.shortcut, this.separator = false});
  const _MenuEntry.sep() : label = '', action = '', shortcut = null, separator = true;
}

const List<Map<String, dynamic>> _menus = [
  {
    'label': '文件',
    'items': [
      _MenuEntry('新建文本文件', 'file.new', shortcut: 'Ctrl+N'),
      _MenuEntry('打开文件…', 'file.open', shortcut: 'Ctrl+O'),
      _MenuEntry('打开文件夹…', 'file.openFolder'),
      _MenuEntry.sep(),
      _MenuEntry('保存', 'file.save', shortcut: 'Ctrl+S'),
      _MenuEntry('另存为…', 'file.saveAs', shortcut: 'Ctrl+Shift+S'),
      _MenuEntry.sep(),
      _MenuEntry('首选项', 'file.preferences'),
      _MenuEntry.sep(),
      _MenuEntry('关闭编辑器', 'file.close', shortcut: 'Ctrl+W'),
      _MenuEntry('退出', 'app.exit'),
    ],
  },
  {
    'label': '编辑',
    'items': [
      _MenuEntry('撤销', 'edit.undo', shortcut: 'Ctrl+Z'),
      _MenuEntry('重做', 'edit.redo', shortcut: 'Ctrl+Y'),
      _MenuEntry.sep(),
      _MenuEntry('剪切', 'edit.cut', shortcut: 'Ctrl+X'),
      _MenuEntry('复制', 'edit.copy', shortcut: 'Ctrl+C'),
      _MenuEntry('粘贴', 'edit.paste', shortcut: 'Ctrl+V'),
      _MenuEntry.sep(),
      _MenuEntry('查找', 'edit.find', shortcut: 'Ctrl+F'),
      _MenuEntry('替换', 'edit.replace', shortcut: 'Ctrl+H'),
    ],
  },
  {
    'label': '选择',
    'items': [
      _MenuEntry('全选', 'edit.selectAll', shortcut: 'Ctrl+A'),
      _MenuEntry.sep(),
      _MenuEntry('向上扩展选定内容', 'select.expandUp', shortcut: 'Shift+Alt+↑'),
      _MenuEntry('向下扩展选定内容', 'select.expandDown', shortcut: 'Shift+Alt+↓'),
      _MenuEntry.sep(),
      _MenuEntry('添加下一个匹配项', 'select.addNext', shortcut: 'Ctrl+D'),
    ],
  },
  {
    'label': '查看',
    'items': [
      _MenuEntry('命令面板…', 'view.palette', shortcut: 'Ctrl+Shift+P'),
      _MenuEntry('打开视图…', 'view.openView'),
      _MenuEntry.sep(),
      _MenuEntry('外观', 'view.appearance'),
      _MenuEntry('切换侧边栏', 'view.toggleSidebar', shortcut: 'Ctrl+B'),
      _MenuEntry('切换面板', 'view.togglePanel', shortcut: 'Ctrl+J'),
      _MenuEntry('切换主题（深色 / 浅色）', 'theme.toggle'),
      _MenuEntry.sep(),
      _MenuEntry('资源管理器', 'activity.0', shortcut: 'Ctrl+Shift+E'),
      _MenuEntry('搜索', 'activity.1', shortcut: 'Ctrl+Shift+F'),
      _MenuEntry('源代码管理', 'activity.2', shortcut: 'Ctrl+Shift+G'),
      _MenuEntry('运行和调试', 'activity.3', shortcut: 'Ctrl+Shift+D'),
      _MenuEntry('扩展', 'activity.4', shortcut: 'Ctrl+Shift+X'),
      _MenuEntry('问题', 'panel.problems', shortcut: 'Ctrl+Shift+M'),
    ],
  },
  {
    'label': '转到',
    'items': [
      _MenuEntry('转到文件…', 'view.quickOpen', shortcut: 'Ctrl+P'),
      _MenuEntry('转到符号…', 'goto.symbol', shortcut: 'Ctrl+Shift+O'),
      _MenuEntry('转到行/列…', 'goto.line', shortcut: 'Ctrl+G'),
      _MenuEntry.sep(),
      _MenuEntry('转到上一条问题', 'goto.prevProblem', shortcut: 'Shift+F8'),
      _MenuEntry('转到下一条问题', 'goto.nextProblem', shortcut: 'F8'),
    ],
  },
  {
    'label': '运行',
    'items': [
      _MenuEntry('启动调试', 'run.start', shortcut: 'F5'),
      _MenuEntry('运行而不调试', 'run.startNoDebug', shortcut: 'Ctrl+F5'),
      _MenuEntry.sep(),
      _MenuEntry('切换断点', 'run.breakpoint', shortcut: 'F9'),
      _MenuEntry('新建断点', 'run.newBreakpoint'),
    ],
  },
  {
    'label': '终端',
    'items': [
      _MenuEntry('新建终端', 'terminal.new', shortcut: 'Ctrl+Shift+`'),
      _MenuEntry('拆分终端', 'terminal.split'),
      _MenuEntry('运行任务…', 'terminal.runTask'),
      _MenuEntry.sep(),
      _MenuEntry('显示输出', 'panel.output'),
      _MenuEntry('显示问题', 'panel.problems'),
    ],
  },
  {
    'label': '帮助',
    'items': [
      _MenuEntry('欢迎', 'help.welcome'),
      _MenuEntry('显示所有命令', 'view.palette'),
      _MenuEntry('文档', 'help.docs'),
      _MenuEntry.sep(),
      _MenuEntry('关于', 'help.about'),
    ],
  },
];

class VscodeTitleBar extends StatelessWidget {
  final VSCodePalette palette;
  final String windowTitle;
  final ValueChanged<String> onAction;
  final VoidCallback? onToggleAi;
  final bool aiVisible;
  final VoidCallback? onTogglePreview;
  final bool previewVisible;

  const VscodeTitleBar({
    super.key,
    required this.palette,
    required this.windowTitle,
    required this.onAction,
    this.onToggleAi,
    this.aiVisible = true,
    this.onTogglePreview,
    this.previewVisible = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Theme(
      data: Theme.of(context).copyWith(
        highlightColor: p.menuHoverBg,
        splashColor: Colors.transparent,
        hoverColor: p.menuHoverBg,
      ),
      child: Container(
        height: 35,
        decoration: BoxDecoration(
          color: p.titleBarBg,
          border: Border(bottom: BorderSide(color: p.titleBarBorder)),
        ),
        child: Stack(
          children: [
            Row(
              children: [
                const SizedBox(width: 8),
                Image.asset('assets/icon.png', width: 17, height: 17),
                const SizedBox(width: 5),
                for (final m in _menus)
                  _MenuButton(
                    palette: p,
                    label: m['label'] as String,
                    items: (m['items'] as List).cast<_MenuEntry>(),
                    onAction: onAction,
                  ),
                const Expanded(child: _TitleDragArea()),
              ],
            ),
            if (MediaQuery.of(context).size.width >= 760)
              Align(
                alignment: Alignment.center,
                child: IgnorePointer(
                  child: Text(
                    windowTitle,
                    style: TextStyle(fontSize: 12, color: p.titleBarFg),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onTogglePreview != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: VscodeIconButton(
                        icon: Icons.view_in_ar_outlined,
                        tooltip: previewVisible ? '隐藏预览分区' : '显示预览分区',
                        iconSize: 16,
                        color: previewVisible
                            ? p.link
                            : alphaColor(p.titleBarFg, 0.7),
                        hoverBg: hoverHighlight(p),
                        onTap: onTogglePreview,
                      ),
                    ),
                  if (onToggleAi != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: VscodeIconButton(
                        icon: Icons.auto_awesome,
                        tooltip: aiVisible ? '收起 AI 面板 (Ctrl+Shift+A)' : '展开 AI 面板 (Ctrl+Shift+A)',
                        iconSize: 16,
                        color: aiVisible ? p.link : alphaColor(p.titleBarFg, 0.7),
                        hoverBg: hoverHighlight(p),
                        onTap: onToggleAi,
                      ),
                    ),
                  _WindowButton(
                    palette: p,
                    icon: Icons.minimize,
                    tooltip: '最小化',
                    onTap: () => onAction('window.minimize'),
                  ),
                  _WindowButton(
                    palette: p,
                    icon: Icons.crop_square,
                    tooltip: '最大化',
                    iconSize: 13,
                    onTap: () => onAction('window.maximize'),
                  ),
                  _WindowButton(
                    palette: p,
                    icon: Icons.close,
                    tooltip: '关闭',
                    danger: true,
                    onTap: () => onAction('app.exit'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuButton extends StatefulWidget {
  final VSCodePalette palette;
  final String label;
  final List<_MenuEntry> items;
  final ValueChanged<String> onAction;

  const _MenuButton({
    required this.palette,
    required this.label,
    required this.items,
    required this.onAction,
  });

  @override
  State<_MenuButton> createState() => _MenuButtonState();
}

class _MenuButtonState extends State<_MenuButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: PopupMenuButton<String>(
        tooltip: '',
        padding: EdgeInsets.zero,
        position: PopupMenuPosition.under,
        offset: const Offset(0, 0),
        color: p.menuBg,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(3),
          side: BorderSide(color: p.menuBorder),
        ),
        onSelected: widget.onAction,
        itemBuilder: (ctx) {
          return [
            for (final e in widget.items)
              if (e.separator)
                PopupMenuItem<String>(
                  enabled: false,
                  height: 9,
                  padding: EdgeInsets.zero,
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: alphaColor(p.menuFg, 0.12),
                  ),
                )
              else
                PopupMenuItem<String>(
                  value: e.action,
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: SizedBox(
                    width: 300,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            e.label,
                            style: TextStyle(fontSize: 12.5, color: p.menuFg),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (e.shortcut != null) ...[
                          const SizedBox(width: 24),
                          Text(
                            e.shortcut!,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: alphaColor(p.menuFg, 0.55),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
          ];
        },
        child: Container(
          height: 35,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.center,
          color: _hover ? hoverHighlight(p) : Colors.transparent,
          child: Text(
            widget.label,
            style: TextStyle(fontSize: 12.5, color: p.titleBarFg),
          ),
        ),
      ),
    );
  }
}

class _WindowButton extends StatefulWidget {
  final VSCodePalette palette;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double iconSize;
  final bool danger;

  const _WindowButton({
    required this.palette,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconSize = 16,
    this.danger = false,
  });

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final bg = _hover
        ? (widget.danger ? const Color(0xFFE81123) : hoverHighlight(p))
        : Colors.transparent;
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            width: 46,
            height: 35,
            color: bg,
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: widget.iconSize,
              color: widget.danger && _hover ? Colors.white : p.titleBarFg,
            ),
          ),
        ),
      ),
    );
  }
}

/// 主题感知的悬停高亮（深色用白透明，浅色用黑透明）。
Color hoverHighlight(VSCodePalette p) =>
    p.isDark ? alphaColor(Colors.white, 0.10) : alphaColor(Colors.black, 0.06);

/// 标题栏空白区域：拖动整个窗口。
class _TitleDragArea extends StatelessWidget {
  const _TitleDragArea();

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {},
      onPointerMove: (e) {
        if (e.buttons == 1) {
          WindowChannel.move(e.delta.dx, e.delta.dy);
        }
      },
      child: MouseRegion(cursor: SystemMouseCursors.move),
    );
  }
}
