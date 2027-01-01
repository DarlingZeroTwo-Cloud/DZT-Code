import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../vscode/vscode_theme.dart';

/// 轻量 Markdown 渲染器（标题 / 粗体 / 斜体 / 行内代码 / 链接 /
/// 有序与无序列表 / 引用 / 分割线 / 表格），保持文本可选中复制。
///
/// 代码块由调用方（_AssistantContent）拆分后单独渲染，这里只处理文本段。
class MarkdownView extends StatelessWidget {
  final String text;
  final VSCodePalette palette;
  final double fontSize;

  const MarkdownView({
    super.key,
    required this.text,
    required this.palette,
    this.fontSize = 13,
  });

  @override
  Widget build(BuildContext context) {
    final lines = text.replaceAll('\r\n', '\n').split('\n');
    final children = <Widget>[];
    var i = 0;

    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      // 水平分割线
      if (RegExp(r'^([-*_])\1{2,}\s*$').hasMatch(trimmed)) {
        children.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Divider(height: 1, color: alphaColor(palette.editorFg, 0.18)),
        ));
        i++;
        continue;
      }

      // 标题 # ~ ######
      final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
      if (heading != null) {
        final level = heading.group(1)!.length;
        final scale = level == 1 ? 1.38 : level == 2 ? 1.24 : level == 3 ? 1.12 : 1.04;
        children.add(Padding(
          padding: EdgeInsets.only(
            top: level <= 2 ? 8 : 5,
            bottom: 3,
          ),
          child: SelectableText.rich(
            _inline(heading.group(2) ?? '', bold: true),
            style: TextStyle(
              fontSize: fontSize * scale,
              height: 1.35,
              fontWeight: FontWeight.w700,
              color: palette.editorFg,
            ),
          ),
        ));
        i++;
        continue;
      }

      // 表格：当前行含 | 且下一行是分隔行
      if (trimmed.contains('|') &&
          i + 1 < lines.length &&
          _isTableSeparator(lines[i + 1].trim())) {
        final headers = _splitRow(trimmed);
        final aligns = _parseAligns(lines[i + 1].trim(), headers.length);
        i += 2;
        final rows = <List<String>>[];
        while (i < lines.length &&
            lines[i].trim().isNotEmpty &&
            lines[i].trim().contains('|')) {
          rows.add(_splitRow(lines[i].trim()));
          i++;
        }
        children.add(_buildTable(palette, headers, aligns, rows));
        continue;
      }

      // 引用块（连续 > 行）
      if (trimmed.startsWith('>')) {
        final quote = <String>[];
        while (i < lines.length && lines[i].trim().startsWith('>')) {
          final q = lines[i].trim();
          quote.add(q.startsWith('> ') ? q.substring(2) : q.substring(1));
          i++;
        }
        children.add(_buildQuote(palette, quote.join('\n')));
        continue;
      }

      // 无序列表
      if (RegExp(r'^\s*[-*+]\s+').hasMatch(line)) {
        final items = <String>[];
        while (i < lines.length &&
            RegExp(r'^\s*[-*+]\s+').hasMatch(lines[i])) {
          items.add(lines[i].replaceFirst(RegExp(r'^\s*[-*+]\s+'), ''));
          i++;
        }
        children.add(_buildList(palette, items, ordered: false));
        continue;
      }

      // 有序列表
      if (RegExp(r'^\s*\d+[.)]\s+').hasMatch(line)) {
        final items = <String>[];
        while (i < lines.length &&
            RegExp(r'^\s*\d+[.)]\s+').hasMatch(lines[i])) {
          items.add(lines[i].replaceFirst(RegExp(r'^\s*\d+[.)]\s+'), ''));
          i++;
        }
        children.add(_buildList(palette, items, ordered: true));
        continue;
      }

      // 普通段落：合并连续非特殊行
      final para = <String>[trimmed];
      i++;
      while (i < lines.length) {
        final next = lines[i].trim();
        if (next.isEmpty ||
            RegExp(r'^(#{1,6})\s+').hasMatch(next) ||
            RegExp(r'^\s*[-*+]\s+').hasMatch(next) ||
            RegExp(r'^\s*\d+[.)]\s+').hasMatch(next) ||
            next.startsWith('>') ||
            RegExp(r'^([-*_])\1{2,}\s*$').hasMatch(next) ||
            (next.contains('|') &&
                i + 1 < lines.length &&
                _isTableSeparator(lines[i + 1].trim()))) {
          break;
        }
        para.add(next);
        i++;
      }
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: SelectableText.rich(
          _inline(para.join('\n')),
          style: TextStyle(
            fontSize: fontSize,
            height: 1.55,
            color: palette.editorFg,
          ),
        ),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  TextSpan _inline(String raw, {bool bold = false}) {
    final p = palette;
    final spans = <InlineSpan>[];
    // 匹配 **粗体** / __粗体__ / *斜体* / _斜体_ / `代码` / [文本](链接)
    final re = RegExp(
      r'(\*\*[^*]+\*\*|__[^_]+__|\*[^*\n]+\*|_[^_\n]+_|`[^`\n]+`|\[[^\]]+\]\([^)]+\))',
    );
    var last = 0;
    for (final m in re.allMatches(raw)) {
      if (m.start > last) {
        spans.add(TextSpan(text: raw.substring(last, m.start)));
      }
      final token = m.group(0)!;
      if (token.startsWith('**') || token.startsWith('__')) {
        spans.add(TextSpan(
          text: token.substring(2, token.length - 2),
          style: TextStyle(fontWeight: FontWeight.w700, color: p.editorFg),
        ));
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: TextStyle(
            fontFamily: 'Consolas',
            fontFamilyFallback: const ['JetBrains Mono', 'DejaVu Sans Mono', 'monospace'],
            fontSize: fontSize - 1,
            color: p.isDark ? const Color(0xFFCE9178) : const Color(0xFFA31515),
            backgroundColor: alphaColor(p.editorFg, p.isDark ? 0.10 : 0.06),
          ),
        ));
      } else if (token.startsWith('[')) {
        final linkRe = RegExp(r'^\[([^\]]+)\]\(([^)]+)\)$').firstMatch(token);
        if (linkRe != null) {
          final label = linkRe.group(1)!;
          final url = linkRe.group(2)!;
          spans.add(TextSpan(
            text: label,
            style: TextStyle(
              color: p.link,
              decoration: TextDecoration.underline,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () => Clipboard.setData(ClipboardData(text: url)),
          ));
        } else {
          spans.add(TextSpan(text: token));
        }
      } else {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: const TextStyle(fontStyle: FontStyle.italic),
        ));
      }
      last = m.end;
    }
    if (last < raw.length) {
      spans.add(TextSpan(text: raw.substring(last)));
    }
    if (spans.isEmpty) spans.add(const TextSpan(text: ''));
    return TextSpan(style: TextStyle(fontWeight: bold ? FontWeight.w700 : null), children: spans);
  }

  Widget _buildQuote(VSCodePalette p, String content) {
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.fromLTRB(9, 4, 6, 4),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: p.link, width: 2.5)),
        color: alphaColor(p.editorFg, 0.05),
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(3),
          bottomRight: Radius.circular(3),
        ),
      ),
      child: SelectableText.rich(
        _inline(content),
        style: TextStyle(fontSize: fontSize, height: 1.5, color: alphaColor(p.editorFg, 0.85)),
      ),
    );
  }

  Widget _buildList(VSCodePalette p, List<String> items, {required bool ordered}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var idx = 0; idx < items.length; idx++)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 26,
                    child: Text(
                      ordered ? '${idx + 1}.' : '•',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: fontSize,
                        height: 1.55,
                        color: p.link,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SelectableText.rich(
                      _inline(items[idx]),
                      style: TextStyle(fontSize: fontSize, height: 1.55, color: p.editorFg),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTable(
    VSCodePalette p,
    List<String> headers,
    List<TextAlign> aligns,
    List<List<String>> rows,
  ) {
    final borderColor = alphaColor(p.editorFg, 0.18);
    Widget cell(String content, {bool header = false, TextAlign align = TextAlign.left}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: header ? alphaColor(p.editorFg, 0.06) : Colors.transparent,
        ),
        child: SelectableText.rich(
          _inline(content, bold: header),
          textAlign: align,
          style: TextStyle(fontSize: fontSize - 1, height: 1.4, color: p.editorFg),
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 240),
          child: Table(
            columnWidths: {
              for (var c = 0; c < headers.length; c++)
                c: const FlexColumnWidth(),
            },
            border: TableBorder.all(color: borderColor, width: 1),
            children: [
              TableRow(
                children: [
                  for (var c = 0; c < headers.length; c++)
                    cell(c < headers.length ? headers[c] : '',
                        header: true, align: c < aligns.length ? aligns[c] : TextAlign.left),
                ],
              ),
              for (final row in rows)
                TableRow(
                  children: [
                    for (var c = 0; c < headers.length; c++)
                      cell(c < row.length ? row[c] : '',
                          align: c < aligns.length ? aligns[c] : TextAlign.left),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isTableSeparator(String s) =>
      s.contains('|') && RegExp(r'^[\s|:-]+$').hasMatch(s) && s.contains('-');

  static List<String> _splitRow(String s) {
    var t = s.trim();
    if (t.startsWith('|')) t = t.substring(1);
    if (t.endsWith('|')) t = t.substring(0, t.length - 1);
    return t.split('|').map((e) => e.trim()).toList();
  }

  static List<TextAlign> _parseAligns(String sep, int count) {
    final cells = _splitRow(sep);
    return [
      for (var i = 0; i < count; i++)
        i < cells.length && cells[i].endsWith(':')
            ? (cells[i].startsWith(':') ? TextAlign.center : TextAlign.right)
            : TextAlign.left,
    ];
  }
}
