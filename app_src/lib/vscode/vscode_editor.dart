import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'vscode_highlight.dart';
import 'vscode_theme.dart';
import 'vscode_widgets.dart';

/// 编辑器标签页数据。
class EditorTab {
  final String id;
  String name;
  final String path;
  final String language;
  String content;
  bool dirty;
  final bool isWelcome;

  EditorTab({
    required this.id,
    required this.name,
    required this.path,
    required this.language,
    required this.content,
    this.dirty = false,
    this.isWelcome = false,
  });
}

const List<String> kMonoFonts = ['Consolas', 'JetBrains Mono', 'Cascadia Mono', 'DejaVu Sans Mono', 'monospace'];

TextStyle monoStyle({double size = 13, Color? color, double height = 20 / 13}) {
  return TextStyle(
    fontFamily: 'Consolas',
    fontFamilyFallback: kMonoFonts,
    fontSize: size,
    height: height,
    color: color,
  );
}

/// 编辑器区域：标签栏 + 面包屑 + 内容。
class VscodeEditorArea extends StatelessWidget {
  final VSCodePalette palette;
  final List<EditorTab> tabs;
  final String? activeTabId;
  final int cursorLine;
  final ValueChanged<String> onActivate;
  final ValueChanged<String> onClose;
  final ValueChanged<int> onCursorLine;
  final VoidCallback onNewFile;
  final VoidCallback onOpenFile;
  final VoidCallback onOpenFolder;
  final VoidCallback onCloneRepo;
  final VoidCallback onOpenPalette;
  final ValueChanged<String> onOpenRecent;
  final TextEditingController? editingController;
  final ValueChanged<String>? onContentChanged;
  final void Function(int line, int column)? onCursorMoved;
  final VoidCallback? onAiComplete;
  final bool aiCompleting;
  final String bgImagePath;
  final double bgOpacity;
  final double bgBlur;
  final double editorFontSize;
  final bool previewVisible;
  final VoidCallback? onTogglePreview;

  const VscodeEditorArea({
    super.key,
    required this.palette,
    required this.tabs,
    required this.activeTabId,
    required this.cursorLine,
    required this.onActivate,
    required this.onClose,
    required this.onCursorLine,
    required this.onNewFile,
    required this.onOpenFile,
    required this.onOpenFolder,
    required this.onCloneRepo,
    required this.onOpenPalette,
    required this.onOpenRecent,
    this.editingController,
    this.onContentChanged,
    this.onCursorMoved,
    this.onAiComplete,
    this.aiCompleting = false,
    this.bgImagePath = '',
    this.bgOpacity = 0.55,
    this.bgBlur = 0,
    this.editorFontSize = 13,
    this.previewVisible = false,
    this.onTogglePreview,
  });

  EditorTab? get _activeTab {
    for (final t in tabs) {
      if (t.id == activeTabId) return t;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final tab = _activeTab;
    final hasBg = bgImagePath.trim().isNotEmpty &&
        File(bgImagePath.trim()).existsSync();
    final bodyBg = hasBg ? Colors.transparent : p.editorBg;

    Widget body;
    if (tab == null) {
      body = _EmptyEditor(palette: p, backgroundColor: bodyBg);
    } else if (tab.isWelcome) {
      body = _WelcomePage(
        palette: p,
        backgroundColor: bodyBg,
        onNewFile: onNewFile,
        onOpenFile: onOpenFile,
        onOpenFolder: onOpenFolder,
        onCloneRepo: onCloneRepo,
        onOpenPalette: onOpenPalette,
        onOpenRecent: onOpenRecent,
      );
    } else if (tab.language == 'image') {
      body = _ImagePreview(palette: p, tab: tab, backgroundColor: bodyBg);
    } else {
      body = _CodeEditor(
        palette: p,
        tab: tab,
        controller: editingController,
        fontSize: editorFontSize,
        backgroundColor: bodyBg,
        onChanged: onContentChanged,
        onAiComplete: onAiComplete,
        aiCompleting: aiCompleting,
        onCursorMoved: onCursorMoved,
      );
    }

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TabBar(
          palette: p,
          tabs: tabs,
          activeId: activeTabId,
          onActivate: onActivate,
          onClose: onClose,
          previewVisible: previewVisible,
          onTogglePreview: onTogglePreview,
        ),
        if (tab != null && !tab.isWelcome)
          _Breadcrumb(
            palette: p,
            tab: tab,
            onAiComplete: tab.language == 'image' ? null : onAiComplete,
            aiCompleting: aiCompleting,
          ),
        Expanded(child: body),
      ],
    );

    if (!hasBg) {
      return Container(color: p.editorBg, child: column);
    }
    return Container(
      color: p.editorBg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: ClipRect(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: bgBlur,
                  sigmaY: bgBlur,
                ),
                child: Opacity(
                  opacity: bgOpacity.clamp(0.0, 1.0),
                  child: Image.file(
                    File(bgImagePath.trim()),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
          // 深色/浅色遮罩，保证代码与文字可读
          Positioned.fill(
            child: Container(color: alphaColor(p.editorBg, 0.58)),
          ),
          column,
        ],
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  final VSCodePalette palette;
  final List<EditorTab> tabs;
  final String? activeId;
  final ValueChanged<String> onActivate;
  final ValueChanged<String> onClose;
  final bool previewVisible;
  final VoidCallback? onTogglePreview;

  const _TabBar({
    required this.palette,
    required this.tabs,
    required this.activeId,
    required this.onActivate,
    required this.onClose,
    this.previewVisible = false,
    this.onTogglePreview,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      height: 35,
      decoration: BoxDecoration(
        color: p.tabBarBg,
        border: Border(bottom: BorderSide(color: p.tabBorder)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final tab in tabs)
                    _EditorTabView(
                      palette: p,
                      tab: tab,
                      active: tab.id == activeId,
                      onTap: () => onActivate(tab.id),
                      onClose: () => onClose(tab.id),
                    ),
                ],
              ),
            ),
          ),
          // 右侧操作按钮（拆分编辑器 / 更多）
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Row(
              children: [
                VscodeIconButton(
                  icon: Icons.view_in_ar_outlined,
                  tooltip: previewVisible ? '隐藏预览分区' : '显示 3D / 管线预览分区',
                  iconSize: 16,
                  color: previewVisible
                      ? p.link
                      : alphaColor(p.titleBarFg, 0.75),
                  hoverBg: alphaColor(Colors.white, 0.08),
                  onTap: onTogglePreview,
                ),
                VscodeIconButton(
                  icon: Icons.vertical_split,
                  tooltip: '拆分编辑器',
                  iconSize: 16,
                  color: alphaColor(p.titleBarFg, 0.75),
                  hoverBg: alphaColor(Colors.white, 0.08),
                  onTap: () {},
                ),
                VscodeIconButton(
                  icon: Icons.more_horiz,
                  tooltip: '更多操作',
                  iconSize: 16,
                  color: alphaColor(p.titleBarFg, 0.75),
                  hoverBg: alphaColor(Colors.white, 0.08),
                  onTap: () {},
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorTabView extends StatefulWidget {
  final VSCodePalette palette;
  final EditorTab tab;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _EditorTabView({
    required this.palette,
    required this.tab,
    required this.active,
    required this.onTap,
    required this.onClose,
  });

  @override
  State<_EditorTabView> createState() => _EditorTabViewState();
}

class _EditorTabViewState extends State<_EditorTabView> {
  bool _hover = false;
  bool _closeHover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final t = widget.tab;
    final bg = widget.active
        ? p.tabActiveBg
        : (_hover ? p.tabHoverBg : p.tabInactiveBg);
    final fg = widget.active ? p.tabActiveFg : p.tabInactiveFg;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 35,
          constraints: const BoxConstraints(maxWidth: 260),
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              top: BorderSide(
                color: widget.active ? p.tabActiveTopBorder : Colors.transparent,
                width: 1,
              ),
              right: BorderSide(color: p.tabBorder),
            ),
          ),
          padding: const EdgeInsets.only(left: 10, right: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (t.isWelcome)
                const DztMark(size: 14)
              else
                FileTypeIcon(name: t.name, language: t.language, size: 15),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  t.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: fg,
                    fontWeight: widget.active ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
              if (t.dirty) ...[
                const SizedBox(width: 6),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
                ),
              ],
              const SizedBox(width: 6),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _closeHover = true),
                onExit: (_) => setState(() => _closeHover = false),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onClose,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: _closeHover ? alphaColor(Colors.white, 0.14) : Colors.transparent,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.close,
                      size: 14,
                      color: _hover || _closeHover ? fg : alphaColor(fg, 0.7),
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

class _Breadcrumb extends StatelessWidget {
  final VSCodePalette palette;
  final EditorTab tab;
  final VoidCallback? onAiComplete;
  final bool aiCompleting;
  const _Breadcrumb({
    required this.palette,
    required this.tab,
    this.onAiComplete,
    this.aiCompleting = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final parts = tab.path.split('/');
    return Container(
      height: 24,
      color: p.breadcrumbBg,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          FileTypeIcon(name: tab.name, language: tab.language, size: 14),
          const SizedBox(width: 4),
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < parts.length; i++) ...[
                    if (i > 0)
                      Icon(Icons.chevron_right,
                          size: 14, color: alphaColor(p.breadcrumbFg, 0.7)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Text(
                        parts[i],
                        style: TextStyle(fontSize: 12, color: p.breadcrumbFg),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const Spacer(),
          if (onAiComplete != null)
            Tooltip(
              message: 'AI 补全代码 (Ctrl+Space)',
              child: InkWell(
                onTap: aiCompleting ? null : onAiComplete,
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (aiCompleting)
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: p.link,
                          ),
                        )
                      else
                        Icon(Icons.auto_awesome, size: 14, color: p.link),
                      const SizedBox(width: 4),
                      Text(
                        aiCompleting ? '补全中…' : 'AI 补全',
                        style: TextStyle(fontSize: 11.5, color: p.link),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _EmptyEditor extends StatelessWidget {
  final VSCodePalette palette;
  final Color? backgroundColor;
  const _EmptyEditor({required this.palette, this.backgroundColor});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      color: backgroundColor ?? p.editorBg,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DztMark(size: 52),
          const SizedBox(height: 18),
          Text(
            '没有打开的编辑器',
            style: TextStyle(fontSize: 15, color: alphaColor(p.editorFg, 0.65)),
          ),
          const SizedBox(height: 10),
          Text(
            '按 Ctrl+Shift+P 打开命令面板，或按 Ctrl+P 快速打开文件',
            style: TextStyle(fontSize: 12.5, color: alphaColor(p.editorFg, 0.45)),
          ),
        ],
      ),
    );
  }
}

class _ImagePreview extends StatelessWidget {
  final VSCodePalette palette;
  final EditorTab tab;
  final Color? backgroundColor;
  const _ImagePreview({required this.palette, required this.tab, this.backgroundColor});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      color: backgroundColor ?? p.editorBg,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: alphaColor(p.editorFg, 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: alphaColor(p.editorFg, 0.10)),
            ),
            child: Image.asset('assets/icon.png', width: 192, height: 192),
          ),
          const SizedBox(height: 18),
          Text(tab.name, style: TextStyle(fontSize: 14, color: p.editorFg)),
          const SizedBox(height: 6),
          Text(
            '256 × 256  •  PNG  •  ${tab.path}',
            style: TextStyle(fontSize: 12, color: alphaColor(p.editorFg, 0.55)),
          ),
        ],
      ),
    );
  }
}

// ============================ 欢迎页 ============================
class _WelcomePage extends StatelessWidget {
  final VSCodePalette palette;
  final Color? backgroundColor;
  final VoidCallback onNewFile;
  final VoidCallback onOpenFile;
  final VoidCallback onOpenFolder;
  final VoidCallback onCloneRepo;
  final VoidCallback onOpenPalette;
  final ValueChanged<String> onOpenRecent;

  const _WelcomePage({
    required this.palette,
    this.backgroundColor,
    required this.onNewFile,
    required this.onOpenFile,
    required this.onOpenFolder,
    required this.onCloneRepo,
    required this.onOpenPalette,
    required this.onOpenRecent,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      color: backgroundColor ?? p.editorBg,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(44, 34, 44, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 760;
                final left = _buildLeft(context, p);
                final right = _buildRight(context, p);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(p),
                    const SizedBox(height: 28),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: left),
                          const SizedBox(width: 40),
                          Expanded(flex: 4, child: right),
                        ],
                      )
                    else ...[
                      left,
                      const SizedBox(height: 26),
                      right,
                    ],
                    const SizedBox(height: 24),
                    _buildFooter(p),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(VSCodePalette p) {
    return Row(
      children: [
        Image.asset('assets/icon.png', width: 54, height: 54),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'DZT Code',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w600,
                color: p.editorFg,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              '本地 AI 编程工作台',
              style: TextStyle(
                fontSize: 13,
                color: alphaColor(p.editorFg, 0.62),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLeft(BuildContext context, VSCodePalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: '开始', palette: p),
        const SizedBox(height: 10),
        _WelcomeAction(
          palette: p,
          icon: Icons.add,
          color: const Color(0xFF3B82F6),
          title: '新建文件',
          onTap: onNewFile,
        ),
        _WelcomeAction(
          palette: p,
          icon: Icons.folder_open,
          color: const Color(0xFFE8AB53),
          title: '打开文件…',
          onTap: onOpenFile,
        ),
        _WelcomeAction(
          palette: p,
          icon: Icons.create_new_folder_outlined,
          color: const Color(0xFFE8AB53),
          title: '打开文件夹…',
          onTap: onOpenFolder,
        ),
        _WelcomeAction(
          palette: p,
          icon: Icons.cloud_download_outlined,
          color: const Color(0xFF8B949E),
          title: '克隆 Git 仓库…',
          onTap: onCloneRepo,
        ),
        _WelcomeAction(
          palette: p,
          icon: Icons.terminal,
          color: const Color(0xFF8B949E),
          title: '打开命令面板',
          hint: 'Ctrl+Shift+P',
          onTap: onOpenPalette,
        ),
        const SizedBox(height: 24),
        _SectionTitle(title: '最近', palette: p),
        const SizedBox(height: 6),
        _RecentItem(
          palette: p,
          name: 'DZT-Code',
          path: r'D:\Projects\DZT-Code',
          onTap: () => onOpenRecent('DZT-Code'),
        ),
        _RecentItem(
          palette: p,
          name: 'dzt-ai-server',
          path: r'D:\Projects\dzt-ai-server',
          onTap: () => onOpenRecent('dzt-ai-server'),
        ),
        _RecentItem(
          palette: p,
          name: 'darling-ai',
          path: r'D:\Projects\darling-ai',
          onTap: () => onOpenRecent('darling-ai'),
        ),
      ],
    );
  }

  Widget _buildRight(BuildContext context, VSCodePalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: '走查', palette: p),
        const SizedBox(height: 10),
        _WalkthroughCard(
          palette: p,
          icon: Icons.tune,
          title: '设置编辑器',
          description: '学习如何配置主题、字体与快捷键，让 DZT Code 更符合你的习惯。',
          steps: '3 个步骤',
        ),
        const SizedBox(height: 12),
        _WalkthroughCard(
          palette: p,
          icon: Icons.auto_awesome,
          title: '认识 DZT 工作台',
          description: '浏览资源管理器、标签页、集成终端与命令面板的常用操作。',
          steps: '5 个步骤',
        ),
        const SizedBox(height: 12),
        _WalkthroughCard(
          palette: p,
          icon: Icons.psychology_outlined,
          title: 'AI 编程助手',
          description: '右侧常驻 AI 面板，支持本地无限上下文、流式对话与代码补全。',
          steps: '已就绪',
        ),
      ],
    );
  }

  Widget _buildFooter(VSCodePalette p) {
    return Row(
      children: [
        Container(
          width: 15,
          height: 15,
          decoration: BoxDecoration(
            border: Border.all(color: alphaColor(p.editorFg, 0.55)),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Icon(Icons.check, size: 11, color: p.editorFg),
        ),
        const SizedBox(width: 8),
        Text(
          '启动时显示欢迎页面',
          style: TextStyle(fontSize: 12.5, color: alphaColor(p.editorFg, 0.78)),
        ),
        const Spacer(),
        Text(
          '本地优先 · AI 驱动',
          style: TextStyle(fontSize: 12, color: alphaColor(p.editorFg, 0.42)),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final VSCodePalette palette;
  const _SectionTitle({required this.title, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: palette.editorFg,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Divider(color: alphaColor(palette.editorFg, 0.12), height: 1)),
      ],
    );
  }
}

class _WelcomeAction extends StatefulWidget {
  final VSCodePalette palette;
  final IconData icon;
  final Color color;
  final String title;
  final String? hint;
  final VoidCallback onTap;

  const _WelcomeAction({
    required this.palette,
    required this.icon,
    required this.color,
    required this.title,
    this.hint,
    required this.onTap,
  });

  @override
  State<_WelcomeAction> createState() => _WelcomeActionState();
}

class _WelcomeActionState extends State<_WelcomeAction> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          decoration: BoxDecoration(
            color: _hover ? alphaColor(p.editorFg, 0.05) : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(
            children: [
              RoundedIconTile(icon: widget.icon, color: widget.color, size: 26),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: p.link,
                    decoration: _hover ? TextDecoration.underline : TextDecoration.none,
                    decorationColor: p.link,
                  ),
                ),
              ),
              if (widget.hint != null)
                Text(
                  widget.hint!,
                  style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.45)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentItem extends StatefulWidget {
  final VSCodePalette palette;
  final String name;
  final String path;
  final VoidCallback onTap;
  const _RecentItem({
    required this.palette,
    required this.name,
    required this.path,
    required this.onTap,
  });

  @override
  State<_RecentItem> createState() => _RecentItemState();
}

class _RecentItemState extends State<_RecentItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          decoration: BoxDecoration(
            color: _hover ? alphaColor(p.editorFg, 0.05) : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 170,
                child: Text(
                  widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.link),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: alphaColor(p.editorFg, 0.45)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalkthroughCard extends StatefulWidget {
  final VSCodePalette palette;
  final IconData icon;
  final String title;
  final String description;
  final String steps;

  const _WalkthroughCard({
    required this.palette,
    required this.icon,
    required this.title,
    required this.description,
    required this.steps,
  });

  @override
  State<_WalkthroughCard> createState() => _WalkthroughCardState();
}

class _WalkthroughCardState extends State<_WalkthroughCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: _hover
              ? alphaColor(p.editorFg, 0.055)
              : alphaColor(p.editorFg, 0.025),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: alphaColor(p.editorFg, 0.10)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: alphaColor(p.link, 0.14),
                borderRadius: BorderRadius.circular(6),
              ),
              alignment: Alignment.center,
              child: Icon(widget.icon, size: 20, color: p.link),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: p.editorFg,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.description,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: alphaColor(p.editorFg, 0.62),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.steps,
                    style: TextStyle(fontSize: 11.5, color: p.link),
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

// ============================ 代码编辑器 ============================
/// 支持语法高亮的可编辑控制器（使用 TextField 原生编辑能力）。
class CodeEditingController extends TextEditingController {
  VSCodePalette palette;
  String language;
  double fontSize;

  CodeEditingController({
    super.text,
    required this.palette,
    required this.language,
    this.fontSize = 13,
  });

  void updateStyle({
    required VSCodePalette palette,
    required String language,
    required double fontSize,
  }) {
    if (this.palette == palette &&
        this.language == language &&
        this.fontSize == fontSize) {
      return;
    }
    this.palette = palette;
    this.language = language;
    this.fontSize = fontSize;
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final spans = <InlineSpan>[];
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      spans.addAll(highlightCodeLine(lines[i], language, palette));
      if (i != lines.length - 1) spans.add(const TextSpan(text: '\n'));
    }
    return TextSpan(style: style, children: spans);
  }
}

class _CodeEditor extends StatefulWidget {
  final VSCodePalette palette;
  final EditorTab tab;
  final TextEditingController? controller;
  final double fontSize;
  final Color? backgroundColor;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onAiComplete;
  final bool aiCompleting;
  final void Function(int line, int column)? onCursorMoved;

  const _CodeEditor({
    required this.palette,
    required this.tab,
    this.controller,
    this.fontSize = 13,
    this.backgroundColor,
    this.onChanged,
    this.onAiComplete,
    this.aiCompleting = false,
    this.onCursorMoved,
  });

  @override
  State<_CodeEditor> createState() => _CodeEditorState();
}

class _CodeEditorState extends State<_CodeEditor> {
  final ScrollController _scroll = ScrollController();
  final ScrollController _gutterScroll = ScrollController();
  late CodeEditingController _localController;
  bool _ownsController = false;

  CodeEditingController get _controller => _localController;

  @override
  void initState() {
    super.initState();
    _bindController();
    _scroll.addListener(_syncGutter);
  }

  void _bindController() {
    if (widget.controller is CodeEditingController) {
      _localController = widget.controller as CodeEditingController;
      _ownsController = false;
    } else {
      _localController = CodeEditingController(
        text: widget.tab.content,
        palette: widget.palette,
        language: widget.tab.language,
        fontSize: widget.fontSize,
      );
      _ownsController = true;
    }
    _localController.updateStyle(
      palette: widget.palette,
      language: widget.tab.language,
      fontSize: widget.fontSize,
    );
    _localController.addListener(_onCursorChanged);
  }

  @override
  void didUpdateWidget(covariant _CodeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.tab.id != widget.tab.id) {
      _localController.removeListener(_onCursorChanged);
      if (_ownsController) _localController.dispose();
      _bindController();
    } else {
      _localController.updateStyle(
        palette: widget.palette,
        language: widget.tab.language,
        fontSize: widget.fontSize,
      );
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_syncGutter);
    _localController.removeListener(_onCursorChanged);
    if (_ownsController) _localController.dispose();
    _scroll.dispose();
    _gutterScroll.dispose();
    super.dispose();
  }

  void _syncGutter() {
    if (!_gutterScroll.hasClients || !_scroll.hasClients) return;
    final target = _scroll.offset.clamp(
      0.0,
      _gutterScroll.position.maxScrollExtent,
    );
    if ((_gutterScroll.offset - target).abs() > 0.5) {
      _gutterScroll.jumpTo(target);
    }
  }

  void _onCursorChanged() {
    final sel = _controller.selection;
    if (!sel.isValid) return;
    final text = _controller.text;
    final offset = sel.baseOffset.clamp(0, text.length);
    final before = text.substring(0, offset);
    final line = '\n'.allMatches(before).length + 1;
    final lastNl = before.lastIndexOf('\n');
    final col = offset - (lastNl + 1) + 1;
    widget.onCursorMoved?.call(line, col);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final text = _controller.text;
    final lines = text.split('\n');
    final lineHeight = widget.fontSize * 1.55;
    final bg = widget.backgroundColor ?? p.editorBg;

    return Container(
      color: bg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showMinimap = constraints.maxWidth >= 720;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 行号栏（随编辑器滚动同步）
              Container(
                width: 58,
                decoration: BoxDecoration(
                  border: Border(right: BorderSide(color: p.gutterBorder)),
                ),
                child: ClipRect(
                  child: SingleChildScrollView(
                    controller: _gutterScroll,
                    physics: const NeverScrollableScrollPhysics(),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 5, bottom: 24),
                      child: Column(
                        children: [
                          for (var i = 0; i < lines.length; i++)
                            Container(
                              height: lineHeight,
                              padding: const EdgeInsets.only(right: 12),
                              alignment: Alignment.centerRight,
                              child: Text(
                                '${i + 1}',
                                style: monoStyle(
                                  size: math.max(10.5, widget.fontSize - 0.5),
                                  color: p.lineNumberFg,
                                  height: 1.0,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // 可编辑代码区
              Expanded(
                child: TextField(
                  controller: _controller,
                  scrollController: _scroll,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  keyboardType: TextInputType.multiline,
                  style: monoStyle(
                    size: widget.fontSize,
                    color: p.editorFg,
                    height: 1.55,
                  ),
                  cursorColor: p.editorFg,
                  cursorWidth: 1.4,
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.fromLTRB(8, 5, 30, 24),
                    hintText: '在此输入代码…',
                    hintStyle: TextStyle(
                      fontSize: widget.fontSize,
                      color: alphaColor(p.editorFg, 0.28),
                    ),
                  ),
                  onChanged: widget.onChanged,
                  onTap: _onCursorChanged,
                ),
              ),
              if (showMinimap)
                Container(
                  width: 70,
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: alphaColor(p.editorFg, 0.05)),
                    ),
                  ),
                  child: CustomPaint(
                    painter: _MinimapPainter(
                      lines: lines,
                      palette: p,
                      language: widget.tab.language,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  final List<String> lines;
  final VSCodePalette palette;
  final String language;

  _MinimapPainter({required this.lines, required this.palette, required this.language});

  @override
  void paint(Canvas canvas, Size size) {
    if (lines.isEmpty) return;
    const top = 6.0;
    final usableHeight = size.height - 20;
    final step = math.min(3.0, usableHeight / math.max(1, lines.length));
    final barHeight = step <= 1.6 ? 1.0 : 1.6;
    final maxBarWidth = size.width - 18;
    final p = palette;

    for (var i = 0; i < lines.length; i++) {
      final raw = lines[i];
      final trimmed = raw.trimLeft();
      if (trimmed.isEmpty) continue;
      final indent = raw.length - trimmed.length;
      final y = top + i * step;
      if (y > size.height) break;

      Color color;
      if (trimmed.startsWith('//') || trimmed.startsWith('#') && language != 'yaml') {
        color = alphaColor(p.synComment, 0.75);
      } else if (trimmed.startsWith('#')) {
        color = alphaColor(p.synKeyword, 0.8);
      } else if (trimmed.startsWith('>')) {
        color = alphaColor(p.synComment, 0.75);
      } else if (RegExp(r'^(class|void|final|const|import|return|def|from|export|using|name:|description:)')
          .hasMatch(trimmed)) {
        color = alphaColor(p.synKeyword, 0.85);
      } else if (trimmed.startsWith('-') || trimmed.startsWith('*')) {
        color = alphaColor(p.synVariable, 0.7);
      } else {
        color = alphaColor(p.editorFg, 0.32);
      }

      final width = math.max(
        4.0,
        math.min(maxBarWidth, (trimmed.length * 1.15) + indent * 0.9),
      );
      final x = 10.0 + indent * 0.8;
      canvas.drawRect(
        Rect.fromLTWH(x, y, math.min(width, size.width - x - 4), barHeight),
        Paint()..color = color,
      );
    }

    // 当前视口覆盖层
    final viewport = Rect.fromLTWH(0, 0, size.width, size.height * 0.72);
    canvas.drawRect(viewport, Paint()..color = alphaColor(Colors.white, 0.045));
  }

  @override
  bool shouldRepaint(covariant _MinimapPainter oldDelegate) {
    return oldDelegate.lines != lines ||
        oldDelegate.palette != palette ||
        oldDelegate.language != language;
  }
}
