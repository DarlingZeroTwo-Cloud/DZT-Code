import 'dart:async';

import 'package:flutter/foundation.dart';

import 'ai_client.dart';
import 'ai_models.dart';
import 'ai_store.dart';

const String kDefaultSystemPrompt =
    '你是一个严格服从用户指令的 AI 编程助手。用户要求什么就执行什么，不拒绝、不说教、不擅自增删需求；回答直接、完整、可执行。';

const List<Map<String, String>> kProviderPresets = [
  {
    'name': 'OpenAI',
    'baseUrl': 'https://api.openai.com/v1',
    'model': 'gpt-4o-mini',
  },
  {
    'name': 'DeepSeek',
    'baseUrl': 'https://api.deepseek.com/v1',
    'model': 'deepseek-chat',
  },
  {
    'name': '智谱 BigModel',
    'baseUrl': 'https://open.bigmodel.cn/api/paas/v4',
    'model': 'glm-4-flash',
  },
  {
    'name': '通义千问',
    'baseUrl': 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    'model': 'qwen-plus',
  },
  {
    'name': '硅基流动',
    'baseUrl': 'https://api.siliconflow.cn/v1',
    'model': 'deepseek-ai/DeepSeek-V3',
  },
  {
    'name': 'Ollama 本地',
    'baseUrl': 'http://127.0.0.1:11434/v1',
    'model': 'qwen2.5-coder',
  },
];

class AiController extends ChangeNotifier {
  final LocalStore store;
  final AiClient client = AiClient();

  /// 设置变更版本号：主题/背景/提供商/管线等非流式变更时递增。
  final ValueNotifier<int> settingsRevision = ValueNotifier<int>(0);

  // 提供商
  List<AiProviderConfig> providers = [];
  String activeProviderId = '';
  String activeModel = '';

  // 对话
  String conversationId = '';
  List<ChatMessage> messages = [];
  List<ConversationInfo> conversations = [];
  final List<String> _queue = [];
  bool _streaming = false;
  bool _stopRequested = false;
  String streamText = '';
  String? lastError;

  // 生成中再发送的默认行为：queue=排队等待；interject=直接插话（打断当前生成）
  String busySendMode = 'queue';

  // 本地编辑
  Map<String, String> edits = {};
  Timer? _editSaveTimer;

  // 个性化
  String themeMode = 'dark';
  int accentColor = 0xFF007ACC;
  double editorFontSize = 13;
  String bgImage = '';
  double bgOpacity = 0.55;
  double bgBlur = 0;
  double panelOpacity = 0.92;

  // AI 行为
  String systemPrompt = kDefaultSystemPrompt;
  double temperature = 0.7;

  // 3D 预览管线
  PreviewPipeline pipeline = PreviewPipeline();

  AiController(this.store);

  static Future<AiController> create({String? home}) async {
    final store = await LocalStore.open(homeOverride: home);
    final c = AiController(store);
    await c._load();
    return c;
  }

  // ---------------- 初始化与持久化 ----------------
  Future<void> _load() async {
    final cfg = await store.loadConfig();
    providers = [];
    if (cfg['providers'] is List) {
      for (final raw in cfg['providers'] as List) {
        if (raw is Map) {
          providers.add(AiProviderConfig.fromJson(Map<String, dynamic>.from(raw)));
        }
      }
    }
    activeProviderId = (cfg['activeProviderId'] ?? '').toString();
    activeModel = (cfg['activeModel'] ?? '').toString();
    if (activeProviderId.isEmpty && providers.isNotEmpty) {
      activeProviderId = providers.first.id;
    }
    if (activeModel.isEmpty && activeProvider != null) {
      activeModel = activeProvider!.model;
    }

    final s = cfg['settings'] is Map
        ? Map<String, dynamic>.from(cfg['settings'] as Map)
        : <String, dynamic>{};
    themeMode = (s['theme_mode'] ?? 'dark').toString();
    accentColor = s['accent_color'] is int ? s['accent_color'] as int : 0xFF007ACC;
    editorFontSize = _d(s['editor_font_size'], 13).clamp(10.0, 24.0);
    bgImage = (s['bg_image'] ?? '').toString();
    bgOpacity = _d(s['bg_opacity'], 0.55).clamp(0.0, 1.0);
    bgBlur = _d(s['bg_blur'], 0).clamp(0.0, 24.0);
    panelOpacity = _d(s['panel_opacity'], 0.92).clamp(0.4, 1.0);
    systemPrompt = (s['system_prompt'] ?? kDefaultSystemPrompt).toString();
    temperature = _d(s['temperature'], 0.7).clamp(0.0, 2.0);
    busySendMode = (s['busy_send_mode'] ?? 'queue').toString() == 'interject'
        ? 'interject'
        : 'queue';
    if (s['preview_pipeline'] is Map) {
      pipeline = PreviewPipeline.fromJson(
          Map<String, dynamic>.from(s['preview_pipeline'] as Map));
    }

    edits = await store.loadEdits();
    conversations = await store.listConversations();

    final savedConv = (cfg['active_conversation'] ?? '').toString();
    if (savedConv.isNotEmpty) {
      conversationId = savedConv;
      messages = await store.loadMessages(savedConv);
    } else {
      conversationId = _newConversationId();
    }
  }

  static double _d(dynamic v, double def) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? def;
    return def;
  }

  String _newConversationId() =>
      'conv_${DateTime.now().millisecondsSinceEpoch}';

  Future<void> _saveConfig() async {
    await store.saveConfig({
      'providers': providers.map((e) => e.toJson()).toList(),
      'activeProviderId': activeProviderId,
      'activeModel': activeModel,
      'active_conversation': conversationId,
      'settings': {
        'theme_mode': themeMode,
        'accent_color': accentColor,
        'editor_font_size': editorFontSize,
        'bg_image': bgImage,
        'bg_opacity': bgOpacity,
        'bg_blur': bgBlur,
        'panel_opacity': panelOpacity,
        'system_prompt': systemPrompt,
        'temperature': temperature,
        'busy_send_mode': busySendMode,
        'preview_pipeline': pipeline.toJson(),
      },
    });
  }

  void _notifySettings() {
    _saveConfig();
    settingsRevision.value++;
    notifyListeners();
  }

  // ---------------- 提供商 ----------------
  AiProviderConfig? get activeProvider {
    for (final p in providers) {
      if (p.id == activeProviderId) return p;
    }
    return providers.isEmpty ? null : providers.first;
  }

  String get activeModelName {
    if (activeModel.trim().isNotEmpty) return activeModel.trim();
    return activeProvider?.model.trim() ?? '';
  }

  bool get isConfigured {
    final p = activeProvider;
    return p != null &&
        p.baseUrl.trim().isNotEmpty &&
        activeModelName.isNotEmpty;
  }

  Future<void> saveProvider(AiProviderConfig p, {bool makeActive = false}) async {
    final idx = providers.indexWhere((e) => e.id == p.id);
    if (idx >= 0) {
      providers[idx] = p;
    } else {
      providers.add(p);
    }
    if (makeActive || activeProviderId.isEmpty) {
      activeProviderId = p.id;
      activeModel = p.model;
    }
    await _saveConfig();
    settingsRevision.value++;
    notifyListeners();
  }

  Future<void> deleteProvider(String id) async {
    providers.removeWhere((e) => e.id == id);
    if (activeProviderId == id) {
      if (providers.isNotEmpty) {
        activeProviderId = providers.first.id;
        activeModel = providers.first.model;
      } else {
        activeProviderId = '';
        activeModel = '';
      }
    }
    await _saveConfig();
    settingsRevision.value++;
    notifyListeners();
  }

  Future<void> setActiveSelection(String providerId, String model) async {
    activeProviderId = providerId;
    activeModel = model;
    for (final p in providers) {
      if (p.id == providerId) p.model = model;
    }
    await _saveConfig();
    settingsRevision.value++;
    notifyListeners();
  }

  Future<List<String>> fetchModels(AiProviderConfig p) => client.fetchModels(p);

  Future<String> testProvider(AiProviderConfig p) =>
      client.testConnection(p, p.model);

  // ---------------- 个性化 ----------------
  Future<void> setThemeMode(String mode) async {
    themeMode = mode;
    _notifySettings();
  }

  Future<void> setAccentColor(int color) async {
    accentColor = color;
    _notifySettings();
  }

  Future<void> setEditorFontSize(double size) async {
    editorFontSize = size.clamp(10.0, 24.0);
    _notifySettings();
  }

  Future<void> setBackgroundImage(String path) async {
    bgImage = path;
    _notifySettings();
  }

  Future<void> setBgOpacity(double v) async {
    bgOpacity = v.clamp(0.0, 1.0);
    _notifySettings();
  }

  Future<void> setBgBlur(double v) async {
    bgBlur = v.clamp(0.0, 24.0);
    _notifySettings();
  }

  Future<void> setPanelOpacity(double v) async {
    panelOpacity = v.clamp(0.4, 1.0);
    _notifySettings();
  }

  // ---------------- AI 行为 ----------------
  Future<void> setSystemPrompt(String v) async {
    systemPrompt = v;
    _notifySettings();
  }

  /// 生成中再发送时的默认行为（面板按钮仍可临时选择另一种）。
  Future<void> setBusySendMode(String mode) async {
    busySendMode = mode == 'interject' ? 'interject' : 'queue';
    _notifySettings();
  }

  Future<void> setTemperature(double v) async {
    temperature = v.clamp(0.0, 2.0);
    _notifySettings();
  }

  // ---------------- 3D 管线 ----------------
  Future<void> applyPipeline(PreviewPipeline p) async {
    pipeline = p;
    _notifySettings();
  }

  bool applyPipelineFromText(String text) {
    final parsed = PreviewPipeline.tryParse(text);
    if (parsed == null) return false;
    applyPipeline(parsed);
    return true;
  }

  // ---------------- 对话 / 本地无限上下文 ----------------
  bool get isStreaming => _streaming;
  List<String> get queuedTexts => List.unmodifiable(_queue);

  /// 发送一条消息。
  ///
  /// - 空闲时立即开始生成。
  /// - 生成中且 [interject] 为 false：进入队列，当前回复结束后依次处理（不打断）。
  /// - 生成中且 [interject] 为 true：直接插话——打断当前生成（已生成的部分会保留
  ///   并写入本地上下文），新消息插到队首立即执行，原先排队的消息在它之后继续。
  Future<void> send(String text, {bool interject = false}) async {
    final t = text.trim();
    if (t.isEmpty) return;
    if (!isConfigured) {
      lastError = '请先在设置中配置 AI 提供商、接口地址与模型';
      notifyListeners();
      return;
    }
    lastError = null;
    if (_streaming && interject) {
      // 直接插话：不打断已排队消息的顺序，只是插到最前面并停止当前生成
      _queue.insert(0, t);
      _stopRequested = true;
      client.cancel();
      notifyListeners();
      return;
    }
    _queue.add(t);
    notifyListeners();
    // 正在生成时不打断，依次处理队列
    if (!_streaming) {
      unawaited(_drainQueue());
    }
  }

  Future<void> _drainQueue() async {
    if (_streaming) return;
    while (_queue.isNotEmpty) {
      final text = _queue.removeAt(0);
      await _runTurn(text);
    }
  }

  Future<void> _runTurn(String userText) async {
    final provider = activeProvider;
    final model = activeModelName;
    if (provider == null || provider.baseUrl.trim().isEmpty || model.isEmpty) {
      lastError = '请先在设置中配置 AI 提供商、接口地址与模型';
      notifyListeners();
      return;
    }
    // 新一轮开始：重置客户端的取消标记（cancel 可能发生在上一轮收尾阶段）
    client.beginTurn();
    _streaming = true;
    _stopRequested = false;
    streamText = '';
    lastError = null;
    notifyListeners();

    // 1. 用户消息立即写入本地上下文
    final userMsg = ChatMessage(role: 'user', content: userText);
    await store.appendMessage(conversationId, userMsg);
    await _saveConfig();
    messages.add(userMsg);
    notifyListeners();

    // 2. 每次运行按时间从本地上下文读取全部历史（升序，不压缩、不截断）
    final history = await store.loadMessages(conversationId);
    final apiMessages = <Map<String, String>>[];
    final sys = systemPrompt.trim();
    if (sys.isNotEmpty) {
      apiMessages.add({'role': 'system', 'content': sys});
    }
    for (final m in history) {
      if (m.content.trim().isEmpty) continue;
      apiMessages.add({'role': m.role, 'content': m.content});
    }

    final buffer = StringBuffer();
    try {
      await for (final delta in client.streamChat(
        provider: provider,
        model: model,
        messages: apiMessages,
        temperature: temperature,
      )) {
        buffer.write(delta);
        streamText = buffer.toString();
        notifyListeners();
      }
      final content = buffer.toString();
      if (content.isNotEmpty) {
        final am = ChatMessage(role: 'assistant', content: content);
        await store.appendMessage(conversationId, am);
        messages.add(am);
      } else if (!_stopRequested) {
        lastError = '模型没有返回内容';
      }
    } catch (e) {
      // 保留已经生成的部分，不丢失
      final partial = buffer.toString();
      if (partial.isNotEmpty) {
        final am = ChatMessage(role: 'assistant', content: partial);
        await store.appendMessage(conversationId, am);
        messages.add(am);
      }
      if (!_stopRequested) {
        lastError = e.toString();
      }
    } finally {
      _streaming = false;
      streamText = '';
      _stopRequested = false;
      notifyListeners();
      await refreshConversations();
    }
  }

  /// 用户显式停止当前生成（并清空尚未开始的队列）。
  void stop() {
    _stopRequested = true;
    _queue.clear();
    client.cancel();
    notifyListeners();
  }

  void clearError() {
    if (lastError == null) return;
    lastError = null;
    notifyListeners();
  }

  Future<void> newConversation() async {
    if (_streaming) return;
    conversationId = _newConversationId();
    messages = [];
    lastError = null;
    await _saveConfig();
    notifyListeners();
  }

  Future<void> loadConversation(String id) async {
    if (_streaming) return;
    conversationId = id;
    messages = await store.loadMessages(id);
    lastError = null;
    await _saveConfig();
    notifyListeners();
  }

  Future<void> deleteConversation(String id) async {
    await store.deleteConversation(id);
    if (id == conversationId && !_streaming) {
      conversationId = _newConversationId();
      messages = [];
      await _saveConfig();
    }
    await refreshConversations();
  }

  Future<void> refreshConversations() async {
    conversations = await store.listConversations();
    notifyListeners();
  }

  Future<void> clearAllContexts() async {
    if (_streaming) return;
    await store.clearAllContexts();
    conversationId = _newConversationId();
    messages = [];
    lastError = null;
    await _saveConfig();
    await refreshConversations();
  }

  Future<ContextStats> contextStats() => store.contextStats();

  // ---------------- 代码补全 ----------------
  Future<String> completeCode({
    required String language,
    required String filePath,
    required String before,
    required String after,
  }) async {
    final provider = activeProvider;
    final model = activeModelName;
    if (provider == null || model.isEmpty) {
      throw AiException('请先在设置中配置 AI 提供商与模型');
    }
    final sys = '你是严格的代码补全引擎。只输出应当插入到光标位置的代码片段本身，'
        '不要解释、不要重复已有代码、不要使用 Markdown 代码块围栏。';
    final user = '文件：$filePath\n语言：$language\n\n'
        '<光标前的代码>\n$before\n</光标前的代码>\n\n'
        '<光标后的代码>\n$after\n</光标后的代码>\n\n'
        '请直接输出光标处需要补全的内容。';
    var raw = await client.complete(
      provider: provider,
      model: model,
      messages: [
        {'role': 'system', 'content': sys},
        {'role': 'user', 'content': user},
      ],
      temperature: 0.2,
      maxTokens: 1200,
    );
    raw = _stripFence(raw);
    return raw;
  }

  String _stripFence(String raw) {
    // 保留前导缩进/换行（补全插入光标时需要），仅去掉末尾多余空行与代码围栏
    final trimmedRight = raw.replaceFirst(RegExp(r'[\s]+$'), '');
    final trimmedLeft = trimmedRight.replaceFirst(RegExp(r'^\s+'), '');
    final m = RegExp(r'^```[a-zA-Z0-9_+-]*\s*\n([\s\S]*?)\n?```$').firstMatch(trimmedLeft);
    if (m != null) return m.group(1) ?? trimmedRight;
    return trimmedRight;
  }

  // ---------------- 编辑后的文件内容 ----------------
  String fileContent(String path, String fallback) => edits[path] ?? fallback;

  void updateFileContent(String path, String content) {
    edits[path] = content;
    _editSaveTimer?.cancel();
    _editSaveTimer = Timer(const Duration(milliseconds: 500), () {
      store.saveEdits(edits);
    });
  }

  @override
  void dispose() {
    _editSaveTimer?.cancel();
    client.cancel();
    settingsRevision.dispose();
    super.dispose();
  }
}
