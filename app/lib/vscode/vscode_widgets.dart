import 'package:flutter/material.dart';

import 'vscode_theme.dart';

/// DZT Code 小图标（圆角深蓝底 + 代码符号），用于标题栏、欢迎页等。
class DztMark extends StatelessWidget {
  final double size;
  const DztMark({super.key, this.size = 16});

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.26;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B1220), Color(0xFF1D4ED8)],
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        '<>',
        style: TextStyle(
          color: const Color(0xFF7DD3FC),
          fontSize: size * 0.44,
          height: 1.0,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}

/// 带 hover 背景的图标按钮（VS Code 工具栏 / 活动栏通用）。
class VscodeIconButton extends StatefulWidget {
  final IconData icon;
  final String? tooltip;
  final VoidCallback? onTap;
  final double iconSize;
  final Color? color;
  final Color? hoverBg;
  final EdgeInsets padding;
  final double radius;
  final bool selected;

  const VscodeIconButton({
    super.key,
    required this.icon,
    this.tooltip,
    this.onTap,
    this.iconSize = 16,
    this.color,
    this.hoverBg,
    this.padding = const EdgeInsets.all(5),
    this.radius = 4,
    this.selected = false,
  });

  @override
  State<VscodeIconButton> createState() => _VscodeIconButtonState();
}

class _VscodeIconButtonState extends State<VscodeIconButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    Widget child = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          padding: widget.padding,
          decoration: BoxDecoration(
            color: _hover
                ? (widget.hoverBg ?? alphaColor(Colors.white, 0.10))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
          child: Icon(
            widget.icon,
            size: widget.iconSize,
            color: widget.color ?? p.titleBarFg,
          ),
        ),
      ),
    );
    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      child = Tooltip(message: widget.tooltip!, waitDuration: const Duration(milliseconds: 500), child: child);
    }
    return child;
  }
}

/// 文件类型小图标。
class FileTypeIcon extends StatelessWidget {
  final String name;
  final String language;
  final double size;
  const FileTypeIcon({super.key, required this.name, required this.language, this.size = 16});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    IconData icon;
    Color color;
    switch (language) {
      case 'dart':
        icon = Icons.code_rounded;
        color = const Color(0xFF4FC1FF);
        break;
      case 'markdown':
        icon = Icons.article_outlined;
        color = const Color(0xFF519ABA);
        break;
      case 'yaml':
        icon = Icons.tune_rounded;
        color = const Color(0xFFCB8C37);
        break;
      case 'json':
        icon = Icons.data_object_rounded;
        color = const Color(0xFFCBCB41);
        break;
      case 'python':
        icon = Icons.terminal_rounded;
        color = const Color(0xFF4B8BBE);
        break;
      case 'image':
        icon = Icons.image_outlined;
        color = const Color(0xFFA074C4);
        break;
      default:
        icon = Icons.description_outlined;
        color = dark ? const Color(0xFFC5C5C5) : const Color(0xFF6F6F6F);
    }
    return SizedBox(
      width: size,
      height: size,
      child: Icon(icon, size: size * 0.92, color: color),
    );
  }
}

/// 欢迎页 / 命令面板中可复用的圆角小图标块。
class RoundedIconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const RoundedIconTile({super.key, required this.icon, required this.color, this.size = 30});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: alphaColor(color, 0.18),
        borderRadius: BorderRadius.circular(size * 0.22),
        border: Border.all(color: alphaColor(color, 0.35)),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.58, color: color),
    );
  }
}
