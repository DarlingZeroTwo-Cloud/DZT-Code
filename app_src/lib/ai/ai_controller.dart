import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'ai_client.dart';
import 'ai_models.dart';
import 'ai_store.dart';

const String kDefaultSystemPrompt =
    '你是一个严格服从用户指令的 AI 编程助手。用户要求什么就执行什么，不拒绝、不说教、不擅自增删需求；回答直接、完整、可执行。';

/// 本地命令执行说明（按权限档位附加到系统提示词）。
const String kToolPromptFull =
    '\n\n[本地执行权限：完全访问] 你拥有本地命令执行权限。需要执行命令时，把命令放在 ```bash …```（或 ```sh / ```run）代码块中，每块一条命令。命令会被 DZT Code 自动执行，执行结果（stdout/stderr/退出码）会作为用户消息回传给你，请根据结果继续。只输出确实需要执行的命令，不要输出用户没有要求的破坏性命令。';

const String kToolPromptAsk =
    '\n\n[本地执行权限：按需请求] 你可以在回复中用 ```bash …```（或 ```sh / ```run）代码块请求执行本地命令，每块一条命令。用户会在界面上看到「执行」按钮，只有用户点击允许后命令才会真正执行，执行结果会回传给你。';

const String kToolPromptNone =
    '\n\n[本地执行权限：不可访问] 你没有本地命令执行权限，不要请求执行任何命令，也不要输出 ```bash``` 执行块；只能给出用户可以自己复制运行的命令文本。';

/// 本地命令执行权限档位。
/// - full：完全访问，AI 请求的命令自动执行并把结果回灌到对话
/// - ask：按需请求，命令块在界面上展示「执行」按钮，用户点击后才执行
/// - none：不可访问，不显示执行入口
const String kToolFull = 'full';
const String kToolAsk = 'ask';
const String kToolNone = 'none';

/// 本地命令执行结果消息的固定前缀（UI 据此渲染折叠卡片）。
const String kCommandResultTag = '[本地命令执行结果]';
const String kInternalContinueText = '请根据以上命令执行结果继续任务。';

/// 清理 AI 回复与命令输出中的控制字符与异常替换符，避免界面出现乱码块。
String sanitizeDisplayText(String s) {
  final buf = StringBuffer();
  for (final r in s.runes) {
    if (r == 0xFFFD) continue;
    if (r < 0x20 && r != 0x0A && r != 0x0D && r != 0x09) continue;
    if (r == 0x200B || r == 0x200C || r == 0x200D || r == 0xFEFF) continue;
    buf.writeCharCode(r);
  }
  return buf.toString()
      .replaceAll('\r\n', '\n')
      .replaceAll(RegExp(r'\n{4,}'), '\n\n\n');
}

/// 命令块语言 → 可执行标记。
bool isRunnableLanguage(String lang) {
  final l = lang.trim().toLowerCase();
  return l == 'bash' || l == 'sh' || l == 'shell' || l == 'run' || l == 'zsh' || l == 'cmd' || l == 'powershell' || l == 'pwsh';
}

/// 从 AI 回复文本中提取可执行命令块（```bash / ```sh / ```run …）。
List<String> extractRunnableCommands(String text) {
  final out = <String>[];
  final re = RegExp('```([a-zA-Z0-9_+-]*)[ \\t]*\\n([\\s\\S]*?)```');
  for (final m in re.allMatches(text)) {
    if (isRunnableLanguage(m.group(1) ?? '')) {
      final cmd = (m.group(2) ?? '').trim();
      if (cmd.isNotEmpty) out.add(cmd);
    }
  }
  return out;
}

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

  // 任务执行态（供界面展示思考动画、已处理耗时、后台命令状态）
  int runningCommands = 0;
  String? activeCommand;
  DateTime? turnStartedAt;
  DateTime? turnFinishedAt;
  final List<Process> _runningProcesses = [];

  bool get isWorking => _streaming || runningCommands > 0;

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

  // 本地命令执行权限：full / ask / none
  String toolPermission = kToolAsk;

  // 连续自动执行的轮数保护（防止 AI 无限自跑）
  int _autoRunDepth = 0;

  // 3D 预览管线
  PreviewPipeline pipeline = PreviewPipeline();

  AiController(this.store);

  static Future<AiController> create({String? home}) async {
    final store = await LocalStore.open(homeOverride: home);
    final c = AiController(store);
    await c._load();
    return c;
  }

  /// 测试专用：不读写磁盘的空实例。
  factory AiController.createForTest() => AiController(LocalStore.inMemory());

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
    // activeModel 校验：必须属于当前提供商的可切换集合，否则回落
    final ap = activeProvider;
    if (ap != null && activeModel.trim().isNotEmpty) {
      final pool = ap.switchableModels;
      if (pool.isNotEmpty && !pool.contains(activeModel.trim())) {
        activeModel = pool.first;
      }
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
    toolPermission = (s['tool_permission'] ?? kToolAsk).toString();
    if (toolPermission != kToolFull &&
        toolPermission != kToolNone) {
      toolPermission = kToolAsk;
    }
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
      // 兼容旧版本写入的内部回灌消息：仍参与上下文，但不再在界面刷屏
      for (final m in messages) {
        if (m.role == 'user' && m.content.trim() == kInternalContinueText) {
          m.internal = true;
        }
      }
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
        'tool_permission': toolPermission,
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

  /// 本地命令执行权限：full（完全访问）/ ask（按需请求）/ none（不可访问）。
  Future<void> setToolPermission(String v) async {
    toolPermission = v == kToolFull || v == kToolNone ? v : kToolAsk;
    _notifySettings();
  }

  /// 当前权限档位附加的系统提示词。
  String get effectiveSystemPrompt {
    final base = systemPrompt.trim();
    final toolTip = toolPermission == kToolFull
        ? kToolPromptFull
        : toolPermission == kToolNone
            ? kToolPromptNone
            : kToolPromptAsk;
    return base.isEmpty ? toolTip.trim() : base + toolTip;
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

  Future<void> _runTurn(String userText, {bool internal = false}) async {
    // 已有轮次在跑（自动回灌与用户发送并发）：排队等待处理
    if (_streaming) {
      _queue.insert(0, userText);
      return;
    }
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
    // 整条任务链（含自动执行命令后的继续轮次）共用同一起始时间
    if (_autoRunDepth == 0) {
      turnStartedAt = DateTime.now();
      turnFinishedAt = null;
    }
    notifyListeners();

    // 1. 用户消息立即写入本地上下文
    final userMsg = ChatMessage(role: 'user', content: userText, internal: internal);
    await store.appendMessage(conversationId, userMsg);
    await _saveConfig();
    messages.add(userMsg);
    notifyListeners();

    // 2. 每次运行按时间从本地上下文读取全部历史（升序，不压缩、不截断）
    final history = await store.loadMessages(conversationId);
    final apiMessages = <Map<String, String>>[];
    final sys = effectiveSystemPrompt.trim();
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
        streamText = sanitizeDisplayText(buffer.toString());
        notifyListeners();
      }
      final content = sanitizeDisplayText(buffer.toString());
      _lastAssistantContent = content;
      if (content.isNotEmpty) {
        final am = ChatMessage(role: 'assistant', content: content);
        await store.appendMessage(conversationId, am);
        messages.add(am);
      } else if (!_stopRequested) {
        lastError = '模型没有返回内容';
      }
    } catch (e) {
      // 保留已经生成的部分，不丢失
      final partial = sanitizeDisplayText(buffer.toString());
      if (partial.isNotEmpty) {
        final am = ChatMessage(role: 'assistant', content: partial);
        await store.appendMessage(conversationId, am);
        messages.add(am);
      }
      if (!_stopRequested) {
        lastError = e.toString();
      }
    } finally {
      final wasStopped = _stopRequested;
      _streaming = false;
      streamText = '';
      _stopRequested = false;
      notifyListeners();
      await refreshConversations();
      // 用户在生成中点击停止 / 插话时，不再自动执行本轮回复里的命令
      if (wasStopped) {
        _autoRunDepth = 0;
        turnFinishedAt = DateTime.now();
        notifyListeners();
        return;
      }
    }

    // 完全访问：自动执行本轮回复中的命令块，并把执行结果回灌给 AI 继续
    if (toolPermission == kToolFull &&
        _autoRunDepth < 6 &&
        lastError == null) {
      final cmds = extractRunnableCommands(_lastAssistantContent ?? '');
      if (cmds.isNotEmpty) {
        _autoRunDepth++;
        for (final cmd in cmds.take(3)) {
          if (_stopRequested) break;
          final result = await runLocalCommand(cmd);
          if (_stopRequested) break;
          await store.appendMessage(conversationId, result);
          messages.add(result);
          notifyListeners();
        }
        // 结果已在上下文中，作为内部消息让 AI 继续（不在界面刷屏）；
        // 深度计数在递归返回后才递减，确保连续自动执行不超过 6 轮
        try {
          await _runTurn(kInternalContinueText, internal: true);
        } finally {
          _autoRunDepth = (_autoRunDepth - 1).clamp(0, 8);
        }
        return;
      }
    }
    _autoRunDepth = 0;
    if (runningCommands == 0) {
      turnFinishedAt = DateTime.now();
      notifyListeners();
    }
  }

  String? _lastAssistantContent;

  /// 把一条（命令执行结果）消息写入本地上下文与界面（面板「按需执行」使用）。
  Future<void> appendCommandResult(ChatMessage msg) async {
    await store.appendMessage(conversationId, msg);
    messages.add(msg);
    await _saveConfig();
    notifyListeners();
  }

  /// 按需执行后回灌结果并让 AI 继续（内部提示，不在对话区刷屏）。
  Future<void> continueFromCommandResult(ChatMessage result) async {
    await appendCommandResult(result);
    await _runTurn(kInternalContinueText, internal: true);
  }

  /// 执行一条本地命令（shell），返回写回上下文的结果消息。
  Future<ChatMessage> runLocalCommand(String cmd) async {
    final sw = Stopwatch()..start();
    runningCommands++;
    activeCommand = cmd;
    Process? proc;
    Timer? killer;
    notifyListeners();
    String stdout_ = '';
    String stderr_ = '';
    int code = -1;
    bool timedOut = false;
    // Windows cmd 默认使用系统代码页（中文常为 GBK），先切 UTF-8 避免中文乱码；
    // Linux 固定 UTF-8 locale，避免非 UTF-8 环境导致输出解码异常。
    final effectiveCmd = Platform.isWindows
        ? (cmd.toLowerCase().contains('chcp ')
            ? cmd
            : 'chcp 65001 >nul && $cmd')
        : 'export LC_ALL=C.UTF-8 2>/dev/null; $cmd';
    try {
      proc = Platform.isWindows
          ? await Process.start('cmd', ['/c', effectiveCmd], runInShell: false)
          : await Process.start('/bin/sh', ['-c', effectiveCmd]);
      _runningProcesses.add(proc);
      killer = Timer(const Duration(seconds: 120), () {
        timedOut = true;
        proc?.kill(ProcessSignal.sigkill);
      });
      final so = await const Utf8Decoder(allowMalformed: true)
          .bind(proc.stdout)
          .fold<String>('', (a, b) => a + b);
      final se = await const Utf8Decoder(allowMalformed: true)
          .bind(proc.stderr)
          .fold<String>('', (a, b) => a + b);
      code = await proc.exitCode;
      stdout_ = so;
      stderr_ = se;
    } catch (e) {
      stderr_ = e.toString();
    } finally {
      killer?.cancel();
      if (proc != null) _runningProcesses.remove(proc);
      runningCommands = (runningCommands - 1).clamp(0, 32);
      if (runningCommands == 0) activeCommand = null;
      notifyListeners();
    }
    sw.stop();
    String trimOut(String s, int max) {
      s = sanitizeDisplayText(s).trim();
      if (s.length > max) {
        return '${s.substring(0, max)}\n…（输出过长，已截断）';
      }
      return s;
    }

    final out = trimOut(stdout_, 1800);
    final err = trimOut(stderr_, 900);
    final buf = StringBuffer()
      ..writeln(kCommandResultTag)
      ..writeln()
      ..writeln('\$ $cmd')
      ..writeln()
      ..writeln(
          '退出码: $code${timedOut ? '（超时 120s 已终止）' : ''}  耗时: ${sw.elapsedMilliseconds}ms');
    if (out.isNotEmpty) {
      buf..writeln()..writeln('--- stdout ---')..writeln(out);
    }
    if (err.isNotEmpty) {
      buf..writeln()..writeln('--- stderr ---')..writeln(err);
    }
    if (out.isEmpty && err.isEmpty) {
      buf..writeln()..writeln('（无输出）');
    }
    return ChatMessage(role: 'user', content: buf.toString());
  }

  /// 用户显式停止当前生成（并清空尚未开始的队列）。
  void stop() {
    _stopRequested = true;
    _queue.clear();
    _autoRunDepth = 0;
    // 同时终止正在执行的本地命令，避免停止后仍在后台跑
    for (final p in List<Process>.from(_runningProcesses)) {
      try {
        p.kill(ProcessSignal.sigkill);
      } catch (_) {}
    }
    client.cancel();
    turnFinishedAt = DateTime.now();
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
