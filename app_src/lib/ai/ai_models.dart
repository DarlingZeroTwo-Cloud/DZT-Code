import 'dart:convert';

/// AI 提供商配置（OpenAI 兼容接口）。
class AiProviderConfig {
  String id;
  String name;
  String baseUrl;
  String apiKey;
  String model;
  List<String> models;
  /// 用户勾选的常用模型（可多选，AI 面板可随时切换）。
  List<String> selectedModels;

  AiProviderConfig({
    required this.id,
    required this.name,
    required this.baseUrl,
    this.apiKey = '',
    this.model = '',
    List<String>? models,
    List<String>? selectedModels,
  })  : models = models ?? [],
        selectedModels = selectedModels ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'model': model,
        'models': models,
        'selectedModels': selectedModels,
      };

  factory AiProviderConfig.fromJson(Map<String, dynamic> j) {
    List<String> strList(dynamic v) => (v is List) ? v.map((e) => e.toString()).toList() : <String>[];
    return AiProviderConfig(
      id: (j['id'] ?? '').toString(),
      name: (j['name'] ?? '自定义').toString(),
      baseUrl: (j['baseUrl'] ?? '').toString(),
      apiKey: (j['apiKey'] ?? '').toString(),
      model: (j['model'] ?? '').toString(),
      models: strList(j['models']),
      selectedModels: strList(j['selectedModels']),
    );
  }

  /// 可在面板中直接切换的模型集合（勾选的 + 默认模型），去重保序。
  List<String> get switchableModels {
    final out = <String>[];
    void add(String m) {
      final t = m.trim();
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }

    for (final m in selectedModels) {
      add(m);
    }
    add(model);
    return out;
  }

  AiProviderConfig copy() => AiProviderConfig.fromJson(toJson());

  /// 聊天补全地址。
  String get chatEndpoint {
    var b = baseUrl.trim();
    while (b.endsWith('/')) {
      b = b.substring(0, b.length - 1);
    }
    if (b.endsWith('/chat/completions')) return b;
    return '$b/chat/completions';
  }

  /// 模型列表地址。
  String get modelsEndpoint {
    var b = baseUrl.trim();
    while (b.endsWith('/')) {
      b = b.substring(0, b.length - 1);
    }
    if (b.endsWith('/chat/completions')) {
      b = b.substring(0, b.length - '/chat/completions'.length);
    }
    return '$b/models';
  }
}

/// 一条对话消息（同时用于本地上下文存储）。
class ChatMessage {
  final String role; // system / user / assistant
  String content;
  final double ts; // epoch milliseconds
  bool error;
  /// 内部回灌消息：参与 AI 上下文，但不在聊天列表中刷屏。
  bool internal;

  ChatMessage({
    required this.role,
    required this.content,
    double? ts,
    this.error = false,
    this.internal = false,
  }) : ts = ts ?? DateTime.now().millisecondsSinceEpoch.toDouble();

  Map<String, dynamic> toJson() => {
        'role': role,
        'content': content,
        'ts': ts,
        if (error) 'error': true,
        if (internal) 'internal': true,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        role: (j['role'] ?? 'assistant').toString(),
        content: (j['content'] ?? '').toString(),
        ts: (j['ts'] is num)
            ? (j['ts'] as num).toDouble()
            : DateTime.now().millisecondsSinceEpoch.toDouble(),
        error: j['error'] == true,
        internal: j['internal'] == true,
      );
}

/// 3D 预览管线（AI 可读写）。model 为空表示空白视口。
class PreviewPipeline {
  String model; // ''（空白）/ builtin:robot / builtin:cube / builtin:sphere / 文件路径
  bool autoRotate;
  double speed; // 度/秒
  double yaw;
  double pitch;
  double zoom;
  double scale;
  String color; // 颜色叠加，空为原色
  String background; // 背景色，空为跟随主题
  bool wireframe;

  PreviewPipeline({
    this.model = '',
    this.autoRotate = true,
    this.speed = 24,
    this.yaw = -24,
    this.pitch = -8,
    this.zoom = 1,
    this.scale = 1,
    this.color = '',
    this.background = '',
    this.wireframe = false,
  });

  Map<String, dynamic> toJson() => {
        'model': model,
        'autoRotate': autoRotate,
        'speed': speed,
        'yaw': yaw,
        'pitch': pitch,
        'zoom': zoom,
        'scale': scale,
        'color': color,
        'background': background,
        'wireframe': wireframe,
      };

  static double _d(dynamic v, double def) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? def;
    return def;
  }

  factory PreviewPipeline.fromJson(Map<String, dynamic> j) {
    final def = PreviewPipeline();
    return PreviewPipeline(
      model: (j['model'] ?? def.model).toString(),
      autoRotate: j['autoRotate'] is bool ? j['autoRotate'] as bool : def.autoRotate,
      speed: _d(j['speed'], def.speed),
      yaw: _d(j['yaw'], def.yaw),
      pitch: _d(j['pitch'], def.pitch),
      zoom: _d(j['zoom'], def.zoom),
      scale: _d(j['scale'], def.scale),
      color: (j['color'] ?? def.color).toString(),
      background: (j['background'] ?? def.background).toString(),
      wireframe: j['wireframe'] is bool ? j['wireframe'] as bool : def.wireframe,
    );
  }

  PreviewPipeline copy() => PreviewPipeline.fromJson(toJson());

  /// 从 AI 输出的文本中提取管线 JSON。
  static PreviewPipeline? tryParse(String raw) {
    var s = raw.trim();
    // 去除 markdown 代码围栏
    final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(s);
    if (fence != null) {
      s = fence.group(1)!.trim();
    }
    try {
      final decoded = jsonDecode(s);
      if (decoded is Map<String, dynamic>) {
        final rawMap = decoded['pipeline'] is Map
            ? Map<String, dynamic>.from(decoded['pipeline'] as Map)
            : decoded;
        if (rawMap.containsKey('model') ||
            rawMap.containsKey('autoRotate') ||
            rawMap.containsKey('speed') ||
            rawMap.containsKey('yaw')) {
          return PreviewPipeline.fromJson(rawMap);
        }
      }
    } catch (_) {}
    // 尝试截取第一个 { 到最后一个 }
    final a = s.indexOf('{');
    final b = s.lastIndexOf('}');
    if (a >= 0 && b > a) {
      try {
        final decoded = jsonDecode(s.substring(a, b + 1));
        if (decoded is Map<String, dynamic>) {
          final rawMap = decoded['pipeline'] is Map
              ? Map<String, dynamic>.from(decoded['pipeline'] as Map)
              : decoded;
          return PreviewPipeline.fromJson(rawMap);
        }
      } catch (_) {}
    }
    return null;
  }
}

class ConversationInfo {
  final String id;
  final String title;
  final int messageCount;
  final DateTime updatedAt;

  const ConversationInfo({
    required this.id,
    required this.title,
    required this.messageCount,
    required this.updatedAt,
  });
}

class ContextStats {
  final String directory;
  final int conversations;
  final int messages;
  final int bytes;

  const ContextStats({
    required this.directory,
    required this.conversations,
    required this.messages,
    required this.bytes,
  });
}
