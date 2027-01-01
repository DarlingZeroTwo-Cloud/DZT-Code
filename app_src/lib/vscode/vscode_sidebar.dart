import 'package:flutter/material.dart';

import 'vscode_data.dart';
import 'vscode_editor.dart';
import 'vscode_theme.dart';
import 'vscode_widgets.dart';

class VscodeActivityBar extends StatelessWidget {
  final VSCodePalette palette;
  final int active;
  final bool sidebarVisible;
  final ValueChanged<int> onSelect;
  final VoidCallback onAccount;
  final VoidCallback onSettings;

  const VscodeActivityBar({
    super.key,
    required this.palette,
    required this.active,
    required this.sidebarVisible,
    required this.onSelect,
    required this.onAccount,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      width: 48,
      color: p.activityBarBg,
      child: Column(
        children: [
          const SizedBox(height: 4),
          _ActivityItem(
            icon: Icons.file_copy_outlined,
            tooltip: '资源管理器 (Ctrl+Shift+E)',
            active: active == 0 && sidebarVisible,
            palette: p,
            onTap: () => onSelect(0),
          ),
          _ActivityItem(
            icon: Icons.search,
            tooltip: '搜索 (Ctrl+Shift+F)',
            active: active == 1 && sidebarVisible,
            palette: p,
            onTap: () => onSelect(1),
          ),
          _ActivityItem(
            icon: Icons.call_split,
            tooltip: '源代码管理 (Ctrl+Shift+G)',
            active: active == 2 && sidebarVisible,
            palette: p,
            badge: '1',
            onTap: () => onSelect(2),
          ),
          _ActivityItem(
            icon: Icons.bug_report_outlined,
            tooltip: '运行和调试 (Ctrl+Shift+D)',
            active: active == 3 && sidebarVisible,
            palette: p,
            onTap: () => onSelect(3),
          ),
          _ActivityItem(
            icon: Icons.extension_outlined,
            tooltip: '扩展 (Ctrl+Shift+X)',
            active: active == 4 && sidebarVisible,
            palette: p,
            onTap: () => onSelect(4),
          ),
          const Spacer(),
          _ActivityItem(
            icon: Icons.account_circle_outlined,
            tooltip: '账户',
            active: false,
            palette: p,
            onTap: onAccount,
          ),
          _ActivityItem(
            icon: Icons.settings_outlined,
            tooltip: '管理 (设置)',
            active: false,
            palette: p,
            onTap: onSettings,
          ),
          const SizedBox(height: 2),
        ],
      ),
    );
  }
}

class _ActivityItem extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final VSCodePalette palette;
  final VoidCallback onTap;
  final String? badge;

  const _ActivityItem({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.palette,
    required this.onTap,
    this.badge,
  });

  @override
  State<_ActivityItem> createState() => _ActivityItemState();
}

class _ActivityItemState extends State<_ActivityItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final color = widget.active
        ? p.activityBarFg
        : (_hover ? p.activityBarFg : p.activityBarInactiveFg);
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _hover ? alphaColor(Colors.white, 0.04) : Colors.transparent,
              border: Border(
                left: BorderSide(
                  color: widget.active ? p.activityBarActiveBorder : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            alignment: Alignment.center,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(widget.icon, size: 24, color: color),
                if (widget.badge != null)
                  Positioned(
                    right: -5,
                    bottom: -4,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: p.badgeBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        widget.badge!,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: p.badgeFg,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================ 侧边栏 ============================
class VscodeSidebar extends StatelessWidget {
  final VSCodePalette palette;
  final int activity;
  final List<EditorTab> tabs;
  final String? activeTabId;
  final ValueChanged<String> onActivateTab;
  final ValueChanged<String> onCloseTab;
  final ValueChanged<String> onOpenPath;
  final VoidCallback onNewFile;
  final ValueChanged<String> onToast;

  const VscodeSidebar({
    super.key,
    required this.palette,
    required this.activity,
    required this.tabs,
    required this.activeTabId,
    required this.onActivateTab,
    required this.onCloseTab,
    required this.onOpenPath,
    required this.onNewFile,
    required this.onToast,
  });

  @override
  Widget build(BuildContext context) {
    switch (activity) {
      case 1:
        return _SearchView(palette: palette, onOpenPath: onOpenPath);
      case 2:
        return _ScmView(palette: palette, onOpenPath: onOpenPath, onToast: onToast);
      case 3:
        return _RunView(palette: palette);
      case 4:
        return _ExtensionsView(palette: palette, onToast: onToast);
      default:
        return _ExplorerView(
          palette: palette,
          tabs: tabs,
          activeTabId: activeTabId,
          onActivateTab: onActivateTab,
          onCloseTab: onCloseTab,
          onOpenPath: onOpenPath,
          onNewFile: onNewFile,
          onToast: onToast,
        );
    }
  }
}

class _SidebarHeader extends StatelessWidget {
  final String title;
  final VSCodePalette palette;
  final List<_HeaderAction> actions;
  const _SidebarHeader({
    required this.title,
    required this.palette,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return SizedBox(
      height: 35,
      child: Padding(
        padding: const EdgeInsets.only(left: 20, right: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: p.sideBarTitleFg,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            for (final a in actions)
              VscodeIconButton(
                icon: a.icon,
                tooltip: a.tooltip,
                iconSize: 15,
                color: p.sideBarTitleFg,
                hoverBg: alphaColor(Colors.white, 0.08),
                onTap: a.onTap,
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderAction {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  const _HeaderAction(this.icon, this.tooltip, [this.onTap]);
}

class _CollapsibleSection extends StatefulWidget {
  final String title;
  final VSCodePalette palette;
  final Widget child;
  final bool initiallyExpanded;
  final Widget? trailing;
  final EdgeInsets padding;

  const _CollapsibleSection({
    required this.title,
    required this.palette,
    required this.child,
    this.initiallyExpanded = true,
    this.trailing,
    this.padding = const EdgeInsets.only(left: 12, right: 10),
  });

  @override
  State<_CollapsibleSection> createState() => _CollapsibleSectionState();
}

class _CollapsibleSectionState extends State<_CollapsibleSection> {
  late bool _expanded;
  bool _hover = false;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _expanded = !_expanded),
            child: Container(
              height: 22,
              color: _hover ? p.listHoverBg : Colors.transparent,
              padding: EdgeInsets.only(left: _expanded ? 0 : 2, right: 8),
              child: Row(
                children: [
                  Icon(
                    _expanded ? Icons.expand_more : Icons.chevron_right,
                    size: 16,
                    color: p.sideBarFg,
                  ),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: p.sectionHeaderFg,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  if (widget.trailing != null) widget.trailing!,
                ],
              ),
            ),
          ),
        ),
        if (_expanded) widget.child,
      ],
    );
  }
}

// ============================ 资源管理器 ============================
class _ExplorerView extends StatefulWidget {
  final VSCodePalette palette;
  final List<EditorTab> tabs;
  final String? activeTabId;
  final ValueChanged<String> onActivateTab;
  final ValueChanged<String> onCloseTab;
  final ValueChanged<String> onOpenPath;
  final VoidCallback onNewFile;
  final ValueChanged<String> onToast;

  const _ExplorerView({
    required this.palette,
    required this.tabs,
    required this.activeTabId,
    required this.onActivateTab,
    required this.onCloseTab,
    required this.onOpenPath,
    required this.onNewFile,
    required this.onToast,
  });

  @override
  State<_ExplorerView> createState() => _ExplorerViewState();
}

class _ExplorerViewState extends State<_ExplorerView> {
  final Set<String> _expanded = {
    'app',
    'app/lib',
    'app/lib/vscode',
    'assets',
    'assets/icon',
    'backend',
  };

  EditorTab? get _activeTab {
    for (final t in widget.tabs) {
      if (t.id == widget.activeTabId) return t;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final active = _activeTab;
    final openTabs = widget.tabs;
    final explorerHeader = _SidebarHeader(
      title: '资源管理器',
      palette: p,
      actions: [
        _HeaderAction(Icons.note_add_outlined, '新建文件', widget.onNewFile),
        _HeaderAction(Icons.create_new_folder_outlined, '新建文件夹',
            () => widget.onToast('新建文件夹：后续版本接入工作区文件系统')),
        _HeaderAction(Icons.refresh, '刷新资源管理器',
            () => widget.onToast('已刷新资源管理器')),
        const _HeaderAction(Icons.more_horiz, '视图和更多操作'),
      ],
    );

    return Container(
      color: p.sideBarBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          explorerHeader,
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _CollapsibleSection(
                  title: '打开的编辑器',
                  palette: p,
                  trailing: _CountBadge(count: openTabs.length, palette: p),
                  child: Column(
                    children: [
                      for (final t in openTabs)
                        _OpenEditorRow(
                          palette: p,
                          tab: t,
                          active: t.id == widget.activeTabId,
                          onTap: () => widget.onActivateTab(t.id),
                          onClose: () => widget.onCloseTab(t.id),
                        ),
                      if (openTabs.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(22, 2, 12, 6),
                          child: Text(
                            '没有打开的编辑器',
                            style: TextStyle(
                              fontSize: 12,
                              color: alphaColor(p.sideBarFg, 0.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                // 工作区根目录
                Container(
                  height: 24,
                  padding: const EdgeInsets.only(left: 8, right: 8),
                  child: Row(
                    children: [
                      Icon(Icons.expand_more, size: 16, color: p.sideBarFg),
                      const SizedBox(width: 2),
                      Text(
                        'DZT-CODE',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: p.sideBarFg,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                for (final node in kWorkspaceTree)
                  _TreeNodeView(
                    node: node,
                    depth: 0,
                    palette: p,
                    expanded: _expanded,
                    activePath: active?.path,
                    onToggleFolder: (path) {
                      setState(() {
                        if (_expanded.contains(path)) {
                          _expanded.remove(path);
                        } else {
                          _expanded.add(path);
                        }
                      });
                    },
                    onOpenFile: (path) => widget.onOpenPath(path),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;
  final VSCodePalette palette;
  const _CountBadge({required this.count, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: alphaColor(palette.sideBarFg, 0.18),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 10,
          height: 1.1,
          fontWeight: FontWeight.w600,
          color: palette.sideBarFg,
        ),
      ),
    );
  }
}

class _OpenEditorRow extends StatefulWidget {
  final VSCodePalette palette;
  final EditorTab tab;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _OpenEditorRow({
    required this.palette,
    required this.tab,
    required this.active,
    required this.onTap,
    required this.onClose,
  });

  @override
  State<_OpenEditorRow> createState() => _OpenEditorRowState();
}

class _OpenEditorRowState extends State<_OpenEditorRow> {
  bool _hover = false;
  bool _closeHover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final t = widget.tab;
    final bg = widget.active
        ? p.listActiveBg
        : (_hover ? p.listHoverBg : Colors.transparent);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 22,
          color: bg,
          padding: const EdgeInsets.only(left: 22, right: 6),
          child: Row(
            children: [
              if (t.isWelcome)
                const DztMark(size: 13)
              else
                FileTypeIcon(name: t.name, language: t.language, size: 14),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  t.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: widget.active ? p.listActiveFg : p.listInactiveFg,
                    fontWeight: widget.active ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
              if (t.dirty)
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    color: alphaColor(p.sideBarFg, 0.75),
                    shape: BoxShape.circle,
                  ),
                ),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _closeHover = true),
                onExit: (_) => setState(() => _closeHover = false),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onClose,
                  child: Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _closeHover
                          ? alphaColor(Colors.white, 0.12)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Icon(
                      Icons.close,
                      size: 13,
                      color: _hover
                          ? p.listActiveFg
                          : alphaColor(p.listInactiveFg, 0.75),
                    ),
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

class _TreeNodeView extends StatelessWidget {
  final WorkspaceNode node;
  final int depth;
  final VSCodePalette palette;
  final Set<String> expanded;
  final String? activePath;
  final ValueChanged<String> onToggleFolder;
  final ValueChanged<String> onOpenFile;

  const _TreeNodeView({
    required this.node,
    required this.depth,
    required this.palette,
    required this.expanded,
    required this.activePath,
    required this.onToggleFolder,
    required this.onOpenFile,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    if (node.isFolder) {
      final isOpen = expanded.contains(node.path);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TreeRow(
            depth: depth,
            palette: p,
            active: false,
            icon: isOpen ? Icons.folder_open : Icons.folder_outlined,
            iconColor: const Color(0xFFDCB67A),
            label: node.name,
            highlightChevron: true,
            expanded: isOpen,
            onTap: () => onToggleFolder(node.path),
          ),
          if (isOpen)
            for (final child in node.children)
              _TreeNodeView(
                node: child,
                depth: depth + 1,
                palette: p,
                expanded: expanded,
                activePath: activePath,
                onToggleFolder: onToggleFolder,
                onOpenFile: onOpenFile,
              ),
        ],
      );
    }
    return _TreeRow(
      depth: depth,
      palette: p,
      active: activePath == node.path,
      iconWidget: FileTypeIcon(name: node.name, language: node.language, size: 15),
      label: node.name,
      onTap: () => onOpenFile(node.path),
    );
  }
}

class _TreeRow extends StatefulWidget {
  final int depth;
  final VSCodePalette palette;
  final bool active;
  final IconData? icon;
  final Color? iconColor;
  final Widget? iconWidget;
  final String label;
  final VoidCallback onTap;
  final bool highlightChevron;
  final bool expanded;

  const _TreeRow({
    required this.depth,
    required this.palette,
    required this.active,
    required this.label,
    required this.onTap,
    this.icon,
    this.iconColor,
    this.iconWidget,
    this.highlightChevron = false,
    this.expanded = false,
  });

  @override
  State<_TreeRow> createState() => _TreeRowState();
}

class _TreeRowState extends State<_TreeRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final bg = widget.active
        ? p.listActiveBg
        : (_hover ? p.listHoverBg : Colors.transparent);
    final indent = 6.0 + widget.depth * 12.0;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 22,
          color: bg,
          padding: EdgeInsets.only(left: indent, right: 6),
          child: Row(
            children: [
              SizedBox(
                width: 16,
                child: widget.highlightChevron
                    ? Icon(
                        widget.expanded ? Icons.expand_more : Icons.chevron_right,
                        size: 16,
                        color: p.sideBarFg,
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(width: 3),
              if (widget.iconWidget != null)
                widget.iconWidget!
              else if (widget.icon != null)
                Icon(widget.icon, size: 15, color: widget.iconColor ?? p.sideBarFg),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: widget.active ? p.listActiveFg : p.listInactiveFg,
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

// ============================ 搜索 ============================
class _SearchView extends StatefulWidget {
  final VSCodePalette palette;
  final ValueChanged<String> onOpenPath;
  const _SearchView({required this.palette, required this.onOpenPath});

  @override
  State<_SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<_SearchView> {
  final TextEditingController _queryCtrl = TextEditingController();
  final TextEditingController _replaceCtrl = TextEditingController();
  bool _matchCase = false;
  bool _wholeWord = false;
  bool _regex = false;
  String _query = '';

  @override
  void dispose() {
    _queryCtrl.dispose();
    _replaceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final results = <Map<String, dynamic>>[];
    var totalMatches = 0;
    if (_query.isNotEmpty) {
      final q = _matchCase ? _query : _query.toLowerCase();
      for (final f in flattenWorkspace()) {
        if (f.language == 'image' || f.content.isEmpty) continue;
        final lines = f.content.split('\n');
        final fileMatches = <Map<String, dynamic>>[];
        for (var i = 0; i < lines.length; i++) {
          final src = _matchCase ? lines[i] : lines[i].toLowerCase();
          var found = src.contains(q);
          if (found && _wholeWord) {
            final escaped = RegExp.escape(q);
            found = RegExp('(^|\\W)$escaped(\\W|\$)').hasMatch(src);
          }
          if (found) {
            fileMatches.add({'line': i + 1, 'text': lines[i]});
          }
        }
        if (fileMatches.isNotEmpty) {
          totalMatches += fileMatches.length;
          results.add({
            'file': f,
            'matches': fileMatches,
          });
        }
      }
    }

    return Container(
      color: p.sideBarBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SidebarHeader(
            title: '搜索',
            palette: p,
            actions: [
              _HeaderAction(Icons.refresh, '刷新', () {
                setState(() {});
              }),
              const _HeaderAction(Icons.more_horiz, '视图和更多操作'),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 4),
            child: Column(
              children: [
                _SearchBox(
                  palette: p,
                  controller: _queryCtrl,
                  hint: '搜索',
                  prefixIcon: Icons.search,
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 6),
                _SearchBox(
                  palette: p,
                  controller: _replaceCtrl,
                  hint: '替换',
                  prefixIcon: Icons.find_replace,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ToggleChip(
                        palette: p,
                        label: 'Aa',
                        active: _matchCase,
                        tooltip: '区分大小写',
                        onTap: () => setState(() => _matchCase = !_matchCase),
                      ),
                      _ToggleChip(
                        palette: p,
                        label: 'ab',
                        active: _wholeWord,
                        tooltip: '全字匹配',
                        onTap: () => setState(() => _wholeWord = !_wholeWord),
                      ),
                      _ToggleChip(
                        palette: p,
                        label: '.*',
                        active: _regex,
                        tooltip: '使用正则表达式',
                        onTap: () => setState(() => _regex = !_regex),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // "包含/排除" 折叠行，模仿 VS Code 的输入辅助
                Row(
                  children: [
                    Icon(Icons.chevron_right, size: 16, color: p.sideBarTitleFg),
                    const SizedBox(width: 4),
                    Text(
                      '输入附加搜索选项',
                      style: TextStyle(fontSize: 11.5, color: p.sideBarTitleFg),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: alphaColor(p.sideBarFg, 0.08)),
          Expanded(
            child: _query.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        '键入搜索内容，结果将显示在这里',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: alphaColor(p.sideBarFg, 0.45),
                        ),
                      ),
                    ),
                  )
                : results.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          '未找到结果。请查看你的搜索模式，或确保输入正确。',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: alphaColor(p.sideBarFg, 0.68),
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 8, 10, 6),
                            child: Text(
                              '在 ${results.length} 个文件中找到 $totalMatches 个结果',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: alphaColor(p.sideBarFg, 0.65),
                              ),
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              padding: EdgeInsets.zero,
                              children: [
                                for (final r in results)
                                  _SearchFileResult(
                                    palette: p,
                                    file: r['file'] as WorkspaceFileRef,
                                    matches: (r['matches'] as List)
                                        .cast<Map<String, dynamic>>(),
                                    query: _query,
                                    onOpenPath: widget.onOpenPath,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  final VSCodePalette palette;
  final TextEditingController controller;
  final String hint;
  final IconData prefixIcon;
  final Widget? trailing;
  final ValueChanged<String>? onChanged;

  const _SearchBox({
    required this.palette,
    required this.controller,
    required this.hint,
    required this.prefixIcon,
    this.trailing,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      height: 28,
      decoration: BoxDecoration(
        color: p.inputBg,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: p.inputBorder),
      ),
      child: Row(
        children: [
          const SizedBox(width: 7),
          Icon(prefixIcon, size: 14, color: p.inputPlaceholder),
          const SizedBox(width: 5),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: TextStyle(fontSize: 12.5, color: p.inputFg),
              cursorColor: p.inputFg,
              cursorWidth: 1,
              decoration: InputDecoration(
                isDense: true,
                hintText: hint,
                hintStyle: TextStyle(fontSize: 12.5, color: p.inputPlaceholder),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
              ),
            ),
          ),
          if (trailing != null) trailing!,
          const SizedBox(width: 5),
        ],
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  final VSCodePalette palette;
  final String label;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;

  const _ToggleChip({
    required this.palette,
    required this.label,
    required this.active,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(2),
        child: Container(
          width: 22,
          height: 20,
          margin: const EdgeInsets.only(left: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? alphaColor(p.focusBorder, 0.55) : Colors.transparent,
            border: Border.all(
              color: active ? p.focusBorder : alphaColor(p.inputPlaceholder, 0.55),
            ),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: active ? Colors.white : p.inputPlaceholder,
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchFileResult extends StatelessWidget {
  final VSCodePalette palette;
  final WorkspaceFileRef file;
  final List<Map<String, dynamic>> matches;
  final String query;
  final ValueChanged<String> onOpenPath;

  const _SearchFileResult({
    required this.palette,
    required this.file,
    required this.matches,
    required this.query,
    required this.onOpenPath,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 24,
          padding: const EdgeInsets.only(left: 10, right: 8),
          color: alphaColor(p.sideBarFg, 0.04),
          child: Row(
            children: [
              Icon(Icons.expand_more, size: 15, color: p.sideBarFg),
              const SizedBox(width: 2),
              FileTypeIcon(name: file.name, language: file.language, size: 14),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  file.name,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: p.sideBarFg,
                  ),
                ),
              ),
              _CountBadge(count: matches.length, palette: p),
            ],
          ),
        ),
        for (final m in matches)
          _SearchLineRow(
            palette: p,
            file: file,
            lineNumber: m['line'] as int,
            text: (m['text'] as String).trim(),
            query: query,
            onTap: () => onOpenPath(file.path),
          ),
      ],
    );
  }
}

class _SearchLineRow extends StatefulWidget {
  final VSCodePalette palette;
  final WorkspaceFileRef file;
  final int lineNumber;
  final String text;
  final String query;
  final VoidCallback onTap;

  const _SearchLineRow({
    required this.palette,
    required this.file,
    required this.lineNumber,
    required this.text,
    required this.query,
    required this.onTap,
  });

  @override
  State<_SearchLineRow> createState() => _SearchLineRowState();
}

class _SearchLineRowState extends State<_SearchLineRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final q = widget.query;
    final lowerText = widget.text.toLowerCase();
    final lowerQuery = q.toLowerCase();
    final spans = <TextSpan>[];
    if (q.isEmpty) {
      spans.add(TextSpan(text: widget.text));
    } else {
      var start = 0;
      while (true) {
        final idx = lowerText.indexOf(lowerQuery, start);
        if (idx < 0) {
          spans.add(TextSpan(text: widget.text.substring(start)));
          break;
        }
        if (idx > start) {
          spans.add(TextSpan(text: widget.text.substring(start, idx)));
        }
        spans.add(TextSpan(
          text: widget.text.substring(idx, idx + q.length),
          style: const TextStyle(
            backgroundColor: Color(0xFF515C6A),
            color: Colors.white,
          ),
        ));
        start = idx + q.length;
        if (start >= widget.text.length) break;
      }
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          color: _hover ? p.listHoverBg : Colors.transparent,
          padding: const EdgeInsets.only(left: 32, right: 8, top: 2, bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 26,
                child: Text(
                  '${widget.lineNumber}',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: p.lineNumberFg,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RichText(
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: alphaColor(p.sideBarFg, 0.85),
                    ),
                    children: spans,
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

// ============================ 源代码管理 ============================
class _ScmView extends StatefulWidget {
  final VSCodePalette palette;
  final ValueChanged<String> onOpenPath;
  final ValueChanged<String> onToast;
  const _ScmView({required this.palette, required this.onOpenPath, required this.onToast});

  @override
  State<_ScmView> createState() => _ScmViewState();
}

class _ScmViewState extends State<_ScmView> {
  final TextEditingController _messageCtrl = TextEditingController();
  final List<Map<String, String>> _changes = [
    {'path': 'app/lib/main.dart', 'status': 'M'},
    {'path': 'app/lib/vscode/vscode_shell.dart', 'status': 'A'},
    {'path': 'assets/icon/icon.png', 'status': 'M'},
    {'path': 'README.md', 'status': 'M'},
  ];

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  void _commit() {
    final msg = _messageCtrl.text.trim();
    if (msg.isEmpty || _changes.isEmpty) return;
    final count = _changes.length;
    setState(() {
      _changes.clear();
      _messageCtrl.clear();
    });
    widget.onToast('已提交 $count 个文件到 main：$msg');
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final canCommit = _messageCtrl.text.trim().isNotEmpty && _changes.isNotEmpty;
    return Container(
      color: p.sideBarBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SidebarHeader(
            title: '源代码管理',
            palette: p,
            actions: [
              _HeaderAction(Icons.refresh, '刷新', () {}),
              const _HeaderAction(Icons.more_horiz, '视图和更多操作'),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
            child: Container(
              decoration: BoxDecoration(
                color: p.inputBg,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: p.inputBorder),
              ),
              child: TextField(
                controller: _messageCtrl,
                maxLines: 2,
                minLines: 2,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontSize: 12.5, color: p.inputFg),
                cursorColor: p.inputFg,
                cursorWidth: 1,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: '消息 (按 Ctrl+Enter 提交)',
                  hintStyle: TextStyle(fontSize: 12, color: p.inputPlaceholder),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(7),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: SizedBox(
              height: 28,
              child: MouseRegion(
                cursor: canCommit ? SystemMouseCursors.click : SystemMouseCursors.basic,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: canCommit ? _commit : null,
                  child: Container(
                    decoration: BoxDecoration(
                      color: canCommit
                          ? p.buttonBg
                          : alphaColor(p.buttonBg, 0.38),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '提交',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: canCommit
                            ? p.buttonFg
                            : alphaColor(p.buttonFg, 0.65),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Divider(height: 1, color: alphaColor(p.sideBarFg, 0.08)),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _CollapsibleSection(
                  title: '更改',
                  palette: p,
                  trailing: _CountBadge(count: _changes.length, palette: p),
                  child: Column(
                    children: [
                      for (final c in _changes)
                        _ScmChangeRow(
                          palette: p,
                          path: c['path']!,
                          status: c['status']!,
                          onTap: () => widget.onOpenPath(c['path']!),
                        ),
                      if (_changes.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(22, 6, 12, 8),
                          child: Text(
                            '没有更改。工作树是干净的。',
                            style: TextStyle(
                              fontSize: 12,
                              color: alphaColor(p.sideBarFg, 0.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                _CollapsibleSection(
                  title: '图',
                  palette: p,
                  initiallyExpanded: false,
                  child: const SizedBox(height: 4),
                ),
                _CollapsibleSection(
                  title: '远程',
                  palette: p,
                  initiallyExpanded: false,
                  child: const SizedBox(height: 4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScmChangeRow extends StatefulWidget {
  final VSCodePalette palette;
  final String path;
  final String status;
  final VoidCallback onTap;

  const _ScmChangeRow({
    required this.palette,
    required this.path,
    required this.status,
    required this.onTap,
  });

  @override
  State<_ScmChangeRow> createState() => _ScmChangeRowState();
}

class _ScmChangeRowState extends State<_ScmChangeRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final name = widget.path.split('/').last;
    final dir = widget.path.contains('/')
        ? widget.path.substring(0, widget.path.lastIndexOf('/'))
        : '';
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 22,
          color: _hover ? p.listHoverBg : Colors.transparent,
          padding: const EdgeInsets.only(left: 20, right: 8),
          child: Row(
            children: [
              FileTypeIcon(
                name: name,
                language: languageForPath(name),
                size: 14,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: name,
                        style: TextStyle(fontSize: 12.5, color: p.sideBarFg),
                      ),
                      if (dir.isNotEmpty)
                        TextSpan(
                          text: '  $dir',
                          style: TextStyle(
                            fontSize: 11,
                            color: alphaColor(p.sideBarFg, 0.42),
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                widget.status,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: widget.status == 'M'
                      ? const Color(0xFFE2C08D)
                      : const Color(0xFF73C991),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================ 运行和调试 ============================
class _RunView extends StatelessWidget {
  final VSCodePalette palette;
  const _RunView({required this.palette});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      color: p.sideBarBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SidebarHeader(
            title: '运行和调试',
            palette: p,
            actions: [
              const _HeaderAction(Icons.more_horiz, '视图和更多操作'),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Container(
                    width: double.infinity,
                    height: 32,
                    decoration: BoxDecoration(
                      color: p.buttonBg,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.play_arrow, size: 18, color: p.buttonFg),
                        const SizedBox(width: 4),
                        Text(
                          '运行和调试',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: p.buttonFg,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.55,
                      color: alphaColor(p.sideBarFg, 0.65),
                    ),
                    children: [
                      const TextSpan(text: '若要自定义运行和调试，请创建 '),
                      TextSpan(
                        text: 'launch.json',
                        style: TextStyle(color: p.link),
                      ),
                      const TextSpan(text: ' 文件。'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: alphaColor(p.sideBarFg, 0.08)),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _CollapsibleSection(
                  title: '变量',
                  palette: p,
                  initiallyExpanded: false,
                  child: const SizedBox(height: 4),
                ),
                _CollapsibleSection(
                  title: '监视',
                  palette: p,
                  initiallyExpanded: false,
                  child: const SizedBox(height: 4),
                ),
                _CollapsibleSection(
                  title: '调用堆栈',
                  palette: p,
                  initiallyExpanded: false,
                  child: const SizedBox(height: 4),
                ),
                _CollapsibleSection(
                  title: '断点',
                  palette: p,
                  initiallyExpanded: false,
                  child: const SizedBox(height: 4),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 14, 8),
                  child: Text(
                    '未加载调试配置。按 F5 开始调试或选择“运行和调试”以生成配置。',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: alphaColor(p.sideBarFg, 0.45),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================ 扩展 ============================
class _ExtensionsView extends StatefulWidget {
  final VSCodePalette palette;
  final ValueChanged<String> onToast;
  const _ExtensionsView({required this.palette, required this.onToast});

  @override
  State<_ExtensionsView> createState() => _ExtensionsViewState();
}

class _ExtensionsViewState extends State<_ExtensionsView> {
  final TextEditingController _searchCtrl = TextEditingController();
  late final Set<String> _installed = {
    for (final e in kExtensions)
      if (e.installed) e.name,
  };
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatDownloads(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(0)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final items = kExtensions.where((e) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return e.name.toLowerCase().contains(q) ||
          e.publisher.toLowerCase().contains(q) ||
          e.description.toLowerCase().contains(q);
    }).toList();

    return Container(
      color: p.sideBarBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SidebarHeader(
            title: '扩展',
            palette: p,
            actions: [
              _HeaderAction(Icons.refresh, '刷新', () => setState(() {})),
              const _HeaderAction(Icons.more_horiz, '视图和更多操作'),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
            child: _SearchBox(
              palette: p,
              controller: _searchCtrl,
              hint: '在扩展市场中搜索',
              prefixIcon: Icons.search,
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 10, 4),
            child: Row(
              children: [
                Text(
                  '已安装',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.sectionHeaderFg,
                  ),
                ),
                const SizedBox(width: 6),
                _CountBadge(count: _installed.length, palette: p),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: items.length,
              itemBuilder: (context, index) {
                final e = items[index];
                return _ExtensionCard(
                  palette: p,
                  item: e,
                  installed: _installed.contains(e.name),
                  downloadsText: _formatDownloads(e.downloads),
                  onInstall: () {
                    setState(() => _installed.add(e.name));
                    widget.onToast('已安装扩展：${e.name}');
                  },
                  onUninstall: () {
                    setState(() => _installed.remove(e.name));
                    widget.onToast('已卸载扩展：${e.name}');
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ExtensionCard extends StatefulWidget {
  final VSCodePalette palette;
  final ExtensionItem item;
  final bool installed;
  final String downloadsText;
  final VoidCallback onInstall;
  final VoidCallback onUninstall;

  const _ExtensionCard({
    required this.palette,
    required this.item,
    required this.installed,
    required this.downloadsText,
    required this.onInstall,
    required this.onUninstall,
  });

  @override
  State<_ExtensionCard> createState() => _ExtensionCardState();
}

class _ExtensionCardState extends State<_ExtensionCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final e = widget.item;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: _hover ? p.listHoverBg : Colors.transparent,
          border: Border(
            bottom: BorderSide(color: alphaColor(p.sideBarFg, 0.06)),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Color(e.colorValue),
                borderRadius: BorderRadius.circular(5),
              ),
              alignment: Alignment.center,
              child: Text(
                e.initials,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.sideBarFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    e.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: alphaColor(p.sideBarFg, 0.62),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${e.publisher}  •  ${widget.downloadsText} 次下载',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: alphaColor(p.sideBarFg, 0.45),
                          ),
                        ),
                      ),
                      if (widget.installed)
                        Row(
                          children: [
                            Icon(Icons.settings, size: 14, color: alphaColor(p.sideBarFg, 0.7)),
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: widget.onUninstall,
                              child: Text(
                                '卸载',
                                style: TextStyle(fontSize: 11, color: p.link),
                              ),
                            ),
                          ],
                        )
                      else
                        GestureDetector(
                          onTap: widget.onInstall,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: p.buttonBg,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Text(
                              '安装',
                              style: TextStyle(
                                fontSize: 11,
                                color: p.buttonFg,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                    ],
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
