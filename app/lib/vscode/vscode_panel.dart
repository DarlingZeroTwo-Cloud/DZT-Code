import 'package:flutter/material.dart';

import 'vscode_data.dart';
import 'vscode_theme.dart';

/// 底部面板：问题 / 输出 / 调试控制台 / 终端。
class VscodePanel extends StatelessWidget {
  final VSCodePalette palette;
  final String active;
  final ValueChanged<String> onSelect;
  final VoidCallback onClose;
  final VoidCallback? onToggleMaximize;

  const VscodePanel({
    super.key,
    required this.palette,
    required this.active,
    required this.onSelect,
    required this.onClose,
    this.onToggleMaximize,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      decoration: BoxDecoration(
        color: p.panelBg,
        border: Border(top: BorderSide(color: p.panelBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 面板标题栏
          Container(
            height: 35,
            padding: const EdgeInsets.only(left: 8, right: 6),
            child: Row(
              children: [
                _PanelTab(
                  palette: p,
                  label: '问题',
                  active: active == 'problems',
                  onTap: () => onSelect('problems'),
                ),
                _PanelTab(
                  palette: p,
                  label: '输出',
                  active: active == 'output',
                  onTap: () => onSelect('output'),
                ),
                _PanelTab(
                  palette: p,
                  label: '调试控制台',
                  active: active == 'debug',
                  onTap: () => onSelect('debug'),
                ),
                _PanelTab(
                  palette: p,
                  label: '终端',
                  active: active == 'terminal',
                  onTap: () => onSelect('terminal'),
                ),
                const Spacer(),
                _PanelIconButton(
                  icon: Icons.add,
                  tooltip: '新建终端',
                  palette: p,
                  onTap: () => onSelect('terminal'),
                ),
                _PanelIconButton(
                  icon: Icons.keyboard_arrow_up,
                  tooltip: '最大化面板大小',
                  palette: p,
                  onTap: onToggleMaximize,
                ),
                _PanelIconButton(
                  icon: Icons.close,
                  tooltip: '关闭面板',
                  palette: p,
                  onTap: onClose,
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (active) {
              'output' => _OutputView(palette: p),
              'debug' => _DebugConsoleView(palette: p),
              'terminal' => _TerminalView(palette: p),
              _ => _ProblemsView(palette: p),
            },
          ),
        ],
      ),
    );
  }
}

class _PanelTab extends StatefulWidget {
  final VSCodePalette palette;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _PanelTab({
    required this.palette,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  State<_PanelTab> createState() => _PanelTabState();
}

class _PanelTabState extends State<_PanelTab> {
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
          height: 35,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _hover && !widget.active ? p.panelTabHoverBg : Colors.transparent,
            border: Border(
              bottom: BorderSide(
                color: widget.active ? p.panelTabActiveBorder : Colors.transparent,
                width: 1,
              ),
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 12,
              color: widget.active ? p.panelTabActiveFg : p.panelTabInactiveFg,
              fontWeight: widget.active ? FontWeight.w500 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelIconButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VSCodePalette palette;
  final VoidCallback? onTap;

  const _PanelIconButton({
    required this.icon,
    required this.tooltip,
    required this.palette,
    this.onTap,
  });

  @override
  State<_PanelIconButton> createState() => _PanelIconButtonState();
}

class _PanelIconButtonState extends State<_PanelIconButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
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
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(left: 2),
            decoration: BoxDecoration(
              color: _hover ? alphaColor(Colors.white, 0.08) : Colors.transparent,
              borderRadius: BorderRadius.circular(3),
            ),
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: 16,
              color: alphaColor(p.panelTabActiveFg, 0.8),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProblemsView extends StatelessWidget {
  final VSCodePalette palette;
  const _ProblemsView({required this.palette});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Container(
            height: 24,
            decoration: BoxDecoration(
              color: p.inputBg,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: alphaColor(p.panelBorder, 0.9)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 7),
            child: Row(
              children: [
                Icon(Icons.filter_list, size: 14, color: p.inputPlaceholder),
                const SizedBox(width: 5),
                Text(
                  '筛选器（例如 text、**/*.dart）',
                  style: TextStyle(fontSize: 11.5, color: p.inputPlaceholder),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_outline,
                    size: 16, color: alphaColor(p.panelTabInactiveFg, 0.7)),
                const SizedBox(width: 8),
                Text(
                  '未在工作区中检测到问题。',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: alphaColor(p.panelTabInactiveFg, 0.85),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OutputView extends StatelessWidget {
  final VSCodePalette palette;
  const _OutputView({required this.palette});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final lines = [
      '[info] DZT Code 工作台已就绪',
      '[info] 已加载工作区 DZT-CODE（7 个文件）',
      '[info] 扩展宿主已启动（6 个扩展）',
      '[info] Markdown 预览已启用',
      '[info] 后台桥接服务：127.0.0.1:19730（未连接，AI 功能待接入）',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
          child: Row(
            children: [
              Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: p.inputBg,
                  border: Border.all(color: p.inputBorder),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Row(
                  children: [
                    Text(
                      'DZT Code',
                      style: TextStyle(fontSize: 11.5, color: p.inputFg),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.expand_more, size: 14, color: p.inputPlaceholder),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 0, 12, 8),
            itemCount: lines.length,
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: SelectableText(
                lines[i],
                style: TextStyle(
                  fontFamily: 'Consolas',
                  fontFamilyFallback: const ['DejaVu Sans Mono', 'monospace'],
                  fontSize: 12,
                  height: 1.4,
                  color: alphaColor(p.panelTabActiveFg, 0.82),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DebugConsoleView extends StatelessWidget {
  final VSCodePalette palette;
  const _DebugConsoleView({required this.palette});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.chevron_right, size: 14, color: p.panelTabInactiveFg),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '此处将显示调试输出。启动调试会话后，可在调试控制台中求值表达式。',
                  style: TextStyle(
                    fontSize: 12,
                    color: alphaColor(p.panelTabInactiveFg, 0.65),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TerminalView extends StatefulWidget {
  final VSCodePalette palette;
  const _TerminalView({required this.palette});

  @override
  State<_TerminalView> createState() => _TerminalViewState();
}

class _TerminalViewState extends State<_TerminalView> {
  int _terminalIndex = 0;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final mono = TextStyle(
      fontFamily: 'Consolas',
      fontFamilyFallback: const ['DejaVu Sans Mono', 'monospace'],
      fontSize: 12.5,
      height: 1.42,
      color: p.terminalFg,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 终端实例标签行
        Container(
          height: 24,
          padding: const EdgeInsets.only(left: 12, right: 8),
          child: Row(
            children: [
              _TerminalTab(
                palette: p,
                label: 'powershell',
                active: _terminalIndex == 0,
                onTap: () => setState(() => _terminalIndex = 0),
                onClose: () {},
              ),
              _TerminalTab(
                palette: p,
                label: 'bash',
                active: _terminalIndex == 1,
                onTap: () => setState(() => _terminalIndex = 1),
                onClose: () {},
              ),
              const Spacer(),
              _PanelIconButton(
                icon: Icons.add,
                tooltip: '新建终端',
                palette: p,
                onTap: () {},
              ),
              _PanelIconButton(
                icon: Icons.delete_outline,
                tooltip: '终止终端',
                palette: p,
                onTap: () {},
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 2, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_terminalIndex == 0) ...[
                  Text('Windows PowerShell', style: mono),
                  Text('版权所有 (C) Microsoft Corporation。保留所有权利。', style: mono),
                  const SizedBox(height: 6),
                ],
                _TerminalLine(
                  palette: p,
                  mono: mono,
                  prompt: _terminalIndex == 0
                      ? r'PS D:\Projects\DZT-Code> '
                      : 'dzt@dev:~/DZT-Code\$ ',
                  command: 'flutter run -d windows',
                  dimOutput: const [
                    'Building Windows application...',
                    r'Compiling lib\main.dart for the Web...',
                    r'√ Built build\windows\x64\runner\Release\dzt_code.exe',
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      _terminalIndex == 0
                          ? r'PS D:\Projects\DZT-Code> '
                          : 'dzt@dev:~/DZT-Code\$ ',
                      style: mono.copyWith(color: p.terminalPrompt),
                    ),
                    Container(
                      width: 7,
                      height: 15,
                      color: p.terminalCursor,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '（界面演示：真实终端将在后续版本接入）',
                  style: mono.copyWith(
                    color: alphaColor(p.terminalFg, 0.4),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TerminalTab extends StatefulWidget {
  final VSCodePalette palette;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _TerminalTab({
    required this.palette,
    required this.label,
    required this.active,
    required this.onTap,
    required this.onClose,
  });

  @override
  State<_TerminalTab> createState() => _TerminalTabState();
}

class _TerminalTabState extends State<_TerminalTab> {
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
          height: 24,
          padding: const EdgeInsets.only(left: 8, right: 4),
          margin: const EdgeInsets.only(right: 2),
          decoration: BoxDecoration(
            color: _hover ? alphaColor(Colors.white, 0.06) : Colors.transparent,
            borderRadius: BorderRadius.circular(3),
          ),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.active ? p.buttonBg : p.panelTabInactiveFg,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: widget.active ? p.panelTabActiveFg : p.panelTabInactiveFg,
                ),
              ),
              const SizedBox(width: 5),
              Icon(Icons.close, size: 12, color: alphaColor(p.panelTabInactiveFg, 0.8)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TerminalLine extends StatelessWidget {
  final VSCodePalette palette;
  final TextStyle mono;
  final String prompt;
  final String command;
  final List<String> dimOutput;

  const _TerminalLine({
    required this.palette,
    required this.mono,
    required this.prompt,
    required this.command,
    required this.dimOutput,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            style: mono,
            children: [
              TextSpan(
                text: prompt,
                style: mono.copyWith(color: p.terminalPrompt),
              ),
              TextSpan(text: command, style: mono.copyWith(color: p.terminalFg)),
            ],
          ),
        ),
        for (final line in dimOutput)
          Text(
            line,
            style: mono.copyWith(
              color: alphaColor(p.terminalFg, 0.78),
            ),
          ),
      ],
    );
  }
}

// ============================ 状态栏 ============================
class VscodeStatusBar extends StatelessWidget {
  final VSCodePalette palette;
  final bool panelVisible;
  final String language;
  final int line;
  final int column;
  final VoidCallback onTogglePanel;
  final VoidCallback onShowProblems;
  final VoidCallback onLanguageTap;
  final ValueChanged<String> onToast;

  const VscodeStatusBar({
    super.key,
    required this.palette,
    required this.panelVisible,
    required this.language,
    required this.line,
    required this.column,
    required this.onTogglePanel,
    required this.onShowProblems,
    required this.onLanguageTap,
    required this.onToast,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      height: 22,
      color: p.statusBarBg,
      child: Row(
        children: [
          _StatusItem(
            palette: p,
            tooltip: '打开远程窗口',
            onTap: () => onToast('远程开发：后续版本接入'),
            child: Icon(Icons.swap_horiz, size: 14, color: p.statusBarFg),
          ),
          _StatusItem(
            palette: p,
            tooltip: '签出分支',
            onTap: () => onToast('当前分支：main'),
            child: Row(
              children: [
                Icon(Icons.call_split, size: 13, color: p.statusBarFg),
                const SizedBox(width: 4),
                Text('main', style: TextStyle(fontSize: 12, color: p.statusBarFg)),
              ],
            ),
          ),
          _StatusItem(
            palette: p,
            tooltip: '同步更改',
            onTap: () => onToast('已与远程仓库同步'),
            child: Icon(Icons.sync, size: 13, color: p.statusBarFg),
          ),
          _StatusItem(
            palette: p,
            tooltip: '没有错误',
            onTap: onShowProblems,
            child: Row(
              children: [
                Icon(Icons.error_outline, size: 13, color: p.statusBarFg),
                const SizedBox(width: 3),
                Text('0', style: TextStyle(fontSize: 12, color: p.statusBarFg)),
                const SizedBox(width: 7),
                Icon(Icons.warning_amber, size: 13, color: p.statusBarFg),
                const SizedBox(width: 3),
                Text('0', style: TextStyle(fontSize: 12, color: p.statusBarFg)),
              ],
            ),
          ),
          const Spacer(),
          _StatusItem(
            palette: p,
            tooltip: '切换面板',
            onTap: onTogglePanel,
            child: Row(
              children: [
                Icon(Icons.terminal, size: 13, color: p.statusBarFg),
                const SizedBox(width: 4),
                Text(
                  panelVisible ? '终端' : '面板',
                  style: TextStyle(fontSize: 12, color: p.statusBarFg),
                ),
              ],
            ),
          ),
          _StatusItem(
            palette: p,
            tooltip: '转到行/列',
            onTap: () {},
            child: Text('行 $line, 列 $column',
                style: TextStyle(fontSize: 12, color: p.statusBarFg)),
          ),
          _StatusItem(
            palette: p,
            tooltip: '选择缩进',
            onTap: () => onToast('缩进：空格: 2'),
            child: Text('空格: 2',
                style: TextStyle(fontSize: 12, color: p.statusBarFg)),
          ),
          _StatusItem(
            palette: p,
            tooltip: '选择编码',
            onTap: () => onToast('文件编码：UTF-8'),
            child: Text('UTF-8',
                style: TextStyle(fontSize: 12, color: p.statusBarFg)),
          ),
          _StatusItem(
            palette: p,
            tooltip: '选择行尾序列',
            onTap: () => onToast('行尾序列：LF'),
            child: Text('LF',
                style: TextStyle(fontSize: 12, color: p.statusBarFg)),
          ),
          _StatusItem(
            palette: p,
            tooltip: '选择语言模式',
            onTap: onLanguageTap,
            child: Row(
              children: [
                Icon(Icons.code, size: 13, color: p.statusBarFg),
                const SizedBox(width: 4),
                Text(languageLabel(language),
                    style: TextStyle(fontSize: 12, color: p.statusBarFg)),
              ],
            ),
          ),
          _StatusItem(
            palette: p,
            tooltip: '通知',
            onTap: () => onToast('没有新通知'),
            child: Icon(Icons.notifications_none, size: 14, color: p.statusBarFg),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _StatusItem extends StatefulWidget {
  final VSCodePalette palette;
  final Widget child;
  final String tooltip;
  final VoidCallback? onTap;

  const _StatusItem({
    required this.palette,
    required this.child,
    required this.tooltip,
    this.onTap,
  });

  @override
  State<_StatusItem> createState() => _StatusItemState();
}

class _StatusItemState extends State<_StatusItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final item = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          alignment: Alignment.center,
          color: _hover ? p.statusBarHoverBg : Colors.transparent,
          child: widget.child,
        ),
      ),
    );
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: item,
    );
  }
}
