import 'dart:convert';
import 'dart:io';

import 'ai_models.dart';

/// 本地持久化：
/// - config.json：提供商、个性化、AI 行为、预览管线
/// - contexts/*.jsonl：对话上下文，按行追加、无压缩、无上限
/// - edits.json：编辑器里修改过的示例文件内容
class LocalStore {
  final Directory root;
  LocalStore(this.root);

  /// 测试专用：指向系统临时目录下的独立目录，避免污染用户数据。
  static LocalStore inMemory() {
    final dir = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}dzt_test_${DateTime.now().microsecondsSinceEpoch}');
    return LocalStore(dir);
  }

  static Future<LocalStore> open({String? homeOverride}) async {
    String home;
    final override = homeOverride ?? Platform.environment['DZT_CODE_HOME'];
    if (override != null && override.isNotEmpty) {
      home = override;
    } else {
      home = Platform.environment['HOME'] ??
          Platform.environment['USERPROFILE'] ??
          Directory.current.path;
    }
    final dir = Directory('$home${Platform.pathSeparator}.dzt_code');
    await dir.create(recursive: true);
    final store = LocalStore(dir);
    await store.contextDir.create(recursive: true);
    return store;
  }

  Directory get contextDir =>
      Directory('${root.path}${Platform.pathSeparator}contexts');
  File get configFile => File('${root.path}${Platform.pathSeparator}config.json');
  File get editsFile => File('${root.path}${Platform.pathSeparator}edits.json');

  File _contextFile(String id) =>
      File('${contextDir.path}${Platform.pathSeparator}$id.jsonl');

  // ---------------- 配置 ----------------
  Future<Map<String, dynamic>> loadConfig() async {
    try {
      if (!await configFile.exists()) return {};
      final text = await configFile.readAsString();
      if (text.trim().isEmpty) return {};
      final data = jsonDecode(text);
      if (data is Map<String, dynamic>) return data;
      return {};
    } catch (_) {
      return {};
    }
  }

  Future<void> saveConfig(Map<String, dynamic> config) async {
    try {
      await configFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(config),
        flush: true,
      );
    } catch (_) {}
  }

  // ---------------- 上下文（追加式 JSONL） ----------------
  Future<void> appendMessage(String conversationId, ChatMessage message) async {
    try {
      final f = _contextFile(conversationId);
      await f.parent.create(recursive: true);
      await f.writeAsString(
        '${jsonEncode(message.toJson())}\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {}
  }

  /// 读取全部上下文，按时间升序（更早的在前，更晚的在后），不做截断/压缩。
  Future<List<ChatMessage>> loadMessages(String conversationId) async {
    final f = _contextFile(conversationId);
    final result = <ChatMessage>[];
    try {
      if (!await f.exists()) return result;
      final lines = await f.readAsLines();
      var index = 0;
      for (final line in lines) {
        if (line.trim().isEmpty) continue;
        try {
          final decoded = jsonDecode(line);
          if (decoded is Map<String, dynamic>) {
            final m = ChatMessage.fromJson(decoded);
            m.ts; // 保持原时间戳
            result.add(_IndexedMessage(m, index++).message);
          }
        } catch (_) {}
      }
    } catch (_) {}
    // 稳定排序：按时间升序，同一时间保持写入顺序
    final indexed = <MapEntry<int, ChatMessage>>[];
    for (var i = 0; i < result.length; i++) {
      indexed.add(MapEntry(i, result[i]));
    }
    indexed.sort((a, b) {
      final c = a.value.ts.compareTo(b.value.ts);
      if (c != 0) return c;
      return a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList();
  }

  Future<List<ConversationInfo>> listConversations() async {
    final list = <ConversationInfo>[];
    try {
      if (!await contextDir.exists()) return list;
      await for (final entity in contextDir.list()) {
        if (entity is! File || !entity.path.endsWith('.jsonl')) continue;
        final id = entity.uri.pathSegments.last.replaceAll('.jsonl', '');
        final messages = await loadMessages(id);
        if (messages.isEmpty) continue;
        String title = '新对话';
        for (final m in messages) {
          if (m.role == 'user' && m.content.trim().isNotEmpty) {
            final t = m.content.trim().replaceAll(RegExp(r'\s+'), ' ');
            title = t.length > 26 ? '${t.substring(0, 26)}…' : t;
            break;
          }
        }
        DateTime updated;
        try {
          updated = (await entity.lastModified());
        } catch (_) {
          updated = DateTime.now();
        }
        list.add(ConversationInfo(
          id: id,
          title: title,
          messageCount: messages.length,
          updatedAt: updated,
        ));
      }
    } catch (_) {}
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<void> deleteConversation(String id) async {
    try {
      final f = _contextFile(id);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  Future<void> clearAllContexts() async {
    try {
      if (!await contextDir.exists()) return;
      await for (final entity in contextDir.list()) {
        if (entity is File && entity.path.endsWith('.jsonl')) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  Future<ContextStats> contextStats() async {
    var conversations = 0;
    var messages = 0;
    var bytes = 0;
    try {
      if (await contextDir.exists()) {
        await for (final entity in contextDir.list()) {
          if (entity is File && entity.path.endsWith('.jsonl')) {
            conversations++;
            try {
              bytes += await entity.length();
              final lines = await entity.readAsLines();
              messages += lines.where((l) => l.trim().isNotEmpty).length;
            } catch (_) {}
          }
        }
      }
    } catch (_) {}
    return ContextStats(
      directory: root.path,
      conversations: conversations,
      messages: messages,
      bytes: bytes,
    );
  }

  // ---------------- 编辑后的文件内容 ----------------
  Future<Map<String, String>> loadEdits() async {
    try {
      if (!await editsFile.exists()) return {};
      final text = await editsFile.readAsString();
      final data = jsonDecode(text);
      if (data is Map) {
        return data.map((k, v) => MapEntry(k.toString(), v.toString()));
      }
    } catch (_) {}
    return {};
  }

  Future<void> saveEdits(Map<String, String> edits) async {
    try {
      await editsFile.writeAsString(jsonEncode(edits), flush: true);
    } catch (_) {}
  }
}

class _IndexedMessage {
  final ChatMessage message;
  final int index;
  _IndexedMessage(this.message, this.index);
}
