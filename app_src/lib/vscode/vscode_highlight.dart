import 'package:flutter/painting.dart';

import 'vscode_theme.dart';

/// 逐行语法高亮（轻量实现，覆盖 Dart / JSON / YAML / Python / Markdown）。
List<TextSpan> highlightCodeLine(String line, String language, VSCodePalette p) {
  switch (language) {
    case 'dart':
      return _highlightCLike(
        line,
        p,
        keywords: _dartKeywords,
        lineComment: '//',
      );
    case 'python':
      return _highlightPython(line, p);
    case 'json':
      return _highlightJson(line, p);
    case 'yaml':
      return _highlightYaml(line, p);
    case 'markdown':
      return _highlightMarkdown(line, p);
    default:
      return [TextSpan(text: line, style: TextStyle(color: p.editorFg))];
  }
}

TextSpan _s(String text, VSCodePalette p, Color color, {bool bold = false}) {
  return TextSpan(
    text: text,
    style: TextStyle(
      color: color,
      fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
    ),
  );
}

const Set<String> _dartKeywords = {
  'abstract', 'as', 'assert', 'async', 'await', 'base', 'break', 'case',
  'catch', 'class', 'const', 'continue', 'covariant', 'default', 'deferred',
  'do', 'dynamic', 'else', 'enum', 'export', 'extends', 'extension', 'external',
  'factory', 'false', 'final', 'finally', 'for', 'get', 'hide', 'if',
  'implements', 'import', 'in', 'interface', 'is', 'late', 'library', 'mixin',
  'new', 'null', 'on', 'operator', 'part', 'required', 'rethrow', 'return',
  'sealed', 'set', 'show', 'static', 'super', 'switch', 'sync', 'this', 'throw',
  'true', 'try', 'typedef', 'var', 'void', 'when', 'where', 'while', 'with',
  'yield',
};

const Set<String> _dartBuiltinTypes = {
  'int', 'double', 'num', 'bool', 'String', 'List', 'Map', 'Set', 'Future',
  'Stream', 'Widget', 'State', 'BuildContext', 'Key', 'Color', 'VoidCallback',
  'IconData', 'TextStyle', 'EdgeInsets', 'Duration', 'DateTime', 'Object',
  'Iterable', 'Iterator', 'Function', 'Type', 'Symbol', 'Uri', 'RegExp',
};

final RegExp _dartToken = RegExp(
  r'''(//.*$)|('(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*")|(\b\d+(?:\.\d+)?\b)|([A-Za-z_$][A-Za-z0-9_$]*)|(\s+)|(.)''',
);

List<TextSpan> _highlightCLike(
  String line,
  VSCodePalette p, {
  required Set<String> keywords,
  required String lineComment,
}) {
  final spans = <TextSpan>[];
  for (final m in _dartToken.allMatches(line)) {
    final full = m.group(0)!;
    if (m.group(1) != null) {
      spans.add(_s(full, p, p.synComment));
    } else if (m.group(2) != null) {
      spans.add(_s(full, p, p.synString));
    } else if (m.group(3) != null) {
      spans.add(_s(full, p, p.synNumber));
    } else if (m.group(4) != null) {
      final charBefore = m.start > 0 ? line[m.start - 1] : '';
      var rest = line.substring(m.end);
      final nextNonSpace = rest.replaceFirst(RegExp(r'^\s+'), '');
      if (charBefore == '@') {
        spans.add(_s(full, p, p.synFunction));
      } else if (keywords.contains(full)) {
        spans.add(_s(full, p, p.synKeyword));
      } else if (_dartBuiltinTypes.contains(full)) {
        spans.add(_s(full, p, p.synType));
      } else if (RegExp(r'^[A-Z][A-Z0-9_]+$').hasMatch(full)) {
        spans.add(_s(full, p, p.synConstant));
      } else if (RegExp(r'^[A-Z]').hasMatch(full)) {
        spans.add(_s(full, p, p.synType));
      } else if (nextNonSpace.startsWith('(')) {
        spans.add(_s(full, p, p.synFunction));
      } else {
        spans.add(_s(full, p, p.synVariable));
      }
    } else if (m.group(5) != null) {
      spans.add(TextSpan(text: full));
    } else {
      spans.add(_s(full, p, p.synPunctuation));
    }
  }
  return spans;
}

const Set<String> _pythonKeywords = {
  'and', 'as', 'assert', 'async', 'await', 'break', 'class', 'continue', 'def',
  'del', 'elif', 'else', 'except', 'False', 'finally', 'for', 'from', 'global',
  'if', 'import', 'in', 'is', 'lambda', 'None', 'nonlocal', 'not', 'or',
  'pass', 'raise', 'return', 'True', 'try', 'while', 'with', 'yield', 'self',
};

final RegExp _pythonToken = RegExp(
  r'''(#.*$)|('(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*")|(\b\d+(?:\.\d+)?\b)|([A-Za-z_][A-Za-z0-9_]*)|(\s+)|(.)''',
);

List<TextSpan> _highlightPython(String line, VSCodePalette p) {
  final spans = <TextSpan>[];
  for (final m in _pythonToken.allMatches(line)) {
    final full = m.group(0)!;
    if (m.group(1) != null) {
      spans.add(_s(full, p, p.synComment));
    } else if (m.group(2) != null) {
      spans.add(_s(full, p, p.synString));
    } else if (m.group(3) != null) {
      spans.add(_s(full, p, p.synNumber));
    } else if (m.group(4) != null) {
      final next = line.substring(m.end).trimLeft();
      final prev = m.start > 0 ? line[m.start - 1] : '';
      if (prev == '@') {
        spans.add(_s(full, p, p.synFunction));
      } else if (_pythonKeywords.contains(full)) {
        spans.add(_s(full, p, p.synKeyword));
      } else if (next.startsWith('(')) {
        spans.add(_s(full, p, p.synFunction));
      } else if (RegExp(r'^[A-Z]').hasMatch(full)) {
        spans.add(_s(full, p, p.synType));
      } else {
        spans.add(_s(full, p, p.synVariable));
      }
    } else if (m.group(5) != null) {
      spans.add(TextSpan(text: full));
    } else {
      spans.add(_s(full, p, p.synPunctuation));
    }
  }
  return spans;
}

final RegExp _jsonToken = RegExp(
  r'''("(?:\\.|[^"\\])*")|(-?\b\d+(?:\.\d+)?\b)|(true|false|null)|(\s+)|(.)''',
);

List<TextSpan> _highlightJson(String line, VSCodePalette p) {
  final spans = <TextSpan>[];
  for (final m in _jsonToken.allMatches(line)) {
    final full = m.group(0)!;
    if (m.group(1) != null) {
      final rest = line.substring(m.end).trimLeft();
      spans.add(_s(full, p, rest.startsWith(':') ? p.synTag : p.synString));
    } else if (m.group(2) != null) {
      spans.add(_s(full, p, p.synNumber));
    } else if (m.group(3) != null) {
      spans.add(_s(full, p, p.synKeyword));
    } else if (m.group(4) != null) {
      spans.add(TextSpan(text: full));
    } else {
      spans.add(_s(full, p, p.synPunctuation));
    }
  }
  return spans;
}

List<TextSpan> _highlightYaml(String line, VSCodePalette p) {
  final spans = <TextSpan>[];
  // 整行注释
  final trimmed = line.trimLeft();
  if (trimmed.startsWith('#')) {
    return [_s(line, p, p.synComment)];
  }
  // 去掉行尾注释（简单处理不在引号内的情况）
  var code = line;
  var comment = '';
  final hash = line.indexOf(' #');
  if (hash >= 0 && !line.substring(0, hash).contains('"') &&
      !line.substring(0, hash).contains("'")) {
    code = line.substring(0, hash);
    comment = line.substring(hash);
  }
  final m = RegExp(r'^(\s*)(-\s+)?([A-Za-z0-9_.\-/@]+)(:)(\s*)(.*)$')
      .firstMatch(code);
  if (m != null) {
    spans.add(TextSpan(text: m.group(1)));
    if (m.group(2) != null) {
      spans.add(_s(m.group(2)!, p, p.synPunctuation));
    }
    spans.add(_s(m.group(3)!, p, p.synVariable));
    spans.add(_s(m.group(4)!, p, p.synPunctuation));
    spans.add(TextSpan(text: m.group(5)));
    final value = m.group(6) ?? '';
    spans.add(_s(value, p, _yamlValueColor(value, p)));
  } else {
    final listMatch = RegExp(r'^(\s*)(-\s+)(.*)$').firstMatch(code);
    if (listMatch != null) {
      spans.add(TextSpan(text: listMatch.group(1)));
      spans.add(_s(listMatch.group(2)!, p, p.synPunctuation));
      final value = listMatch.group(3) ?? '';
      spans.add(_s(value, p, _yamlValueColor(value, p)));
    } else {
      spans.add(_s(code, p, _yamlValueColor(code.trim(), p)));
    }
  }
  if (comment.isNotEmpty) {
    spans.add(_s(comment, p, p.synComment));
  }
  return spans;
}

Color _yamlValueColor(String value, VSCodePalette p) {
  final v = value.trim();
  if (v.isEmpty) return p.editorFg;
  if (v.startsWith('#')) return p.synComment;
  if (v.startsWith('"') || v.startsWith("'")) return p.synString;
  if (RegExp(r'^-?\d+(\.\d+)?$').hasMatch(v)) return p.synNumber;
  if (v == 'true' || v == 'false' || v == 'null' || v == '~') {
    return p.synKeyword;
  }
  return p.synString;
}

List<TextSpan> _highlightMarkdown(String line, VSCodePalette p) {
  final spans = <TextSpan>[];
  // 标题
  final heading = RegExp(r'^(#{1,6}\s+)(.*)$').firstMatch(line);
  if (heading != null) {
    spans.add(_s(heading.group(1)!, p, p.synKeyword, bold: true));
    spans.add(_s(heading.group(2)!, p, p.synKeyword, bold: true));
    return spans;
  }
  // 引用
  if (line.trimLeft().startsWith('>')) {
    return [_s(line, p, p.synComment)];
  }
  // 列表项前缀
  final list = RegExp(r'^(\s*)([-*+]|\d+\.)(\s+)(.*)$').firstMatch(line);
  if (list != null) {
    spans.add(TextSpan(text: list.group(1)));
    spans.add(_s(list.group(2)!, p, p.synKeyword));
    spans.add(TextSpan(text: list.group(3)));
    spans.addAll(_markdownInline(list.group(4)!, p));
    return spans;
  }
  spans.addAll(_markdownInline(line, p));
  return spans;
}

List<TextSpan> _markdownInline(String text, VSCodePalette p) {
  final spans = <TextSpan>[];
  final pattern = RegExp(
    r'(`[^`]+`)|(\*\*[^*]+\*\*)|(\[[^\]]+\]\([^)]+\))|(~~[^~]+~~)',
  );
  var index = 0;
  for (final m in pattern.allMatches(text)) {
    if (m.start > index) {
      spans.add(_s(text.substring(index, m.start), p, p.editorFg));
    }
    final full = m.group(0)!;
    if (m.group(1) != null) {
      spans.add(_s(full, p, p.synString));
    } else if (m.group(2) != null) {
      spans.add(_s(full, p, p.editorFg, bold: true));
    } else if (m.group(3) != null) {
      spans.add(_s(full, p, p.link));
    } else {
      spans.add(_s(full, p, p.synComment));
    }
    index = m.end;
  }
  if (index < text.length) {
    spans.add(_s(text.substring(index), p, p.editorFg));
  }
  return spans;
}
