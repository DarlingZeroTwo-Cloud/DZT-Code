import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../vscode/vscode_theme.dart';
import '../vscode/vscode_widgets.dart';
import 'ai_controller.dart';
import 'ai_models.dart';

const List<int> kAccentColors = [
  0xFF007ACC,
  0xFF8B5CF6,
  0xFF10B981,
  0xFFF59E0B,
  0xFFEC4899,
  0xFFEF4444,
  0xFF06B6D4,
];

class SettingsDialog extends StatefulWidget {
  final AiController ai;
  final int initialCategory;
  const SettingsDialog({super.key, required this.ai, this.initialCategory = 0});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late int _category;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
  }

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    const cats = [
      (Icons.cloud_outlined, '模型服务'),
      (Icons.palette_outlined, '个性化'),
      (Icons.psychology_outlined, 'AI 行为'),
      (Icons.storage_outlined, '本地上下文'),
      (Icons.view_in_ar_outlined, '预览与管线'),
      (Icons.info_outline, '关于'),
    ];
    return Dialog(
      backgroundColor: p.menuBg,
      insetPadding: const EdgeInsets.all(40),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: p.widgetBorder),
      ),
      child: Container(
        width: 980,
        height: 660,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: p.menuBg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Container(
              height: 46,
              padding: const EdgeInsets.only(left: 16, right: 8),
              decoration: BoxDecoration(
                color: p.titleBarBg,
                border: Border(bottom: BorderSide(color: p.titleBarBorder)),
              ),
              child: Row(
                children: [
                  const DztMark(size: 18),
                  const SizedBox(width: 8),
                  Text(
                    '设置',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: p.titleBarFg,
                    ),
                  ),
                  const Spacer(),
                  VscodeIconButton(
                    icon: Icons.close,
                    tooltip: '关闭',
                    iconSize: 18,
                    color: p.titleBarFg,
                    hoverBg: p.isDark ? alphaColor(Colors.white, 0.1) : alphaColor(Colors.black, 0.06),
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 168,
                    color: p.sideBarBg,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        for (var i = 0; i < cats.length; i++)
                          _NavItem(
                            palette: p,
                            icon: cats[i].$1,
                            label: cats[i].$2,
                            selected: _category == i,
                            accent: const Color(0xFF007ACC),
                            onTap: () => setState(() => _category = i),
                          ),
                      ],
                    ),
                  ),
                  VerticalDivider(width: 1, color: p.sideBarBorder),
                  Expanded(
                    child: Container(
                      color: p.editorBg,
                      child: switch (_category) {
                        0 => _ProvidersPage(ai: widget.ai),
                        1 => _PersonalizePage(ai: widget.ai),
                        2 => _BehaviorPage(ai: widget.ai),
                        3 => _ContextPage(ai: widget.ai),
                        4 => _PipelinePage(ai: widget.ai),
                        _ => _AboutPage(ai: widget.ai),
                      },
                    ),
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

class _NavItem extends StatefulWidget {
  final VSCodePalette palette;
  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _NavItem({
    required this.palette,
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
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
          height: 36,
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: widget.selected
                ? alphaColor(p.accentOr(widget.accent), 0.22)
                : (_hover ? alphaColor(p.sideBarFg, 0.07) : Colors.transparent),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 16,
                color: widget.selected ? p.accentOr(widget.accent) : alphaColor(p.sideBarFg, 0.7),
              ),
              const SizedBox(width: 9),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12.5,
                  color: widget.selected ? p.sideBarFg : alphaColor(p.sideBarFg, 0.8),
                  fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on VSCodePalette {
  Color accentOr(Color fallback) => this == VSCodePalette.dark ? const Color(0xFF3794FF) : const Color(0xFF005FB8);
}

// ============================ 模型服务 ============================
class _ProvidersPage extends StatefulWidget {
  final AiController ai;
  const _ProvidersPage({required this.ai});

  @override
  State<_ProvidersPage> createState() => _ProvidersPageState();
}

class _ProvidersPageState extends State<_ProvidersPage> {
  final _nameCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _keyCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  String? _selectedId;
  bool _isNew = false;
  bool _showKey = false;
  bool _busy = false;
  String _status = '';
  bool _statusError = false;
  List<String> _fetched = [];
  List<String> _selectedModels = [];

  AiController get ai => widget.ai;

  @override
  void initState() {
    super.initState();
    if (ai.providers.isNotEmpty) {
      final p = ai.activeProvider ?? ai.providers.first;
      _loadProvider(p);
    } else {
      _isNew = true;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  void _loadProvider(AiProviderConfig p) {
    setState(() {
      _selectedId = p.id;
      _isNew = false;
      _nameCtrl.text = p.name;
      _urlCtrl.text = p.baseUrl;
      _keyCtrl.text = p.apiKey;
      _modelCtrl.text = p.model;
      _fetched = List.of(p.models);
      _selectedModels = List.of(p.selectedModels);
      _status = '';
      _statusError = false;
    });
  }

  void _startNew([Map<String, String>? preset]) {
    setState(() {
      _selectedId = null;
      _isNew = true;
      _nameCtrl.text = preset?['name'] ?? '';
      _urlCtrl.text = preset?['baseUrl'] ?? '';
      _keyCtrl.text = '';
      _modelCtrl.text = preset?['model'] ?? '';
      _fetched = [];
      _selectedModels = [];
      _status = preset == null ? '填写配置后点击“保存配置”' : '已载入模板，请填写 API Key 后保存';
      _statusError = false;
    });
  }

  AiProviderConfig _collect() {
    final existingId = _selectedId;
    // 默认模型始终保留在勾选列表里（面板可切换）
    final sel = List.of(_selectedModels);
    final m = _modelCtrl.text.trim();
    if (m.isNotEmpty && !sel.contains(m)) sel.add(m);
    return AiProviderConfig(
      id: existingId ??
          'p_${DateTime.now().millisecondsSinceEpoch}',
      name: _nameCtrl.text.trim().isEmpty ? '自定义提供商' : _nameCtrl.text.trim(),
      baseUrl: _urlCtrl.text.trim(),
      apiKey: _keyCtrl.text.trim(),
      model: m,
      models: _fetched,
      selectedModels: sel,
    );
  }

  /// 点击模型 chip：未勾选 → 勾选并设为当前使用；已勾选 → 取消勾选。
  void _toggleModel(String m) {
    setState(() {
      if (_selectedModels.contains(m)) {
        _selectedModels.remove(m);
      } else {
        _selectedModels.add(m);
        _modelCtrl.text = m;
      }
    });
  }

  Future<void> _save({bool activate = false}) async {
    final p = _collect();
    if (p.baseUrl.isEmpty) {
      setState(() {
        _status = '请填写 API 地址（例如 https://api.openai.com/v1）';
        _statusError = true;
      });
      return;
    }
    setState(() => _busy = true);
    try {
      await ai.saveProvider(p, makeActive: activate);
      if (activate) {
        await ai.setActiveSelection(p.id, p.model);
      }
      if (!mounted) return;
      setState(() {
        _selectedId = p.id;
        _isNew = false;
        _status = activate ? '已保存并设为当前使用' : '配置已保存';
        _statusError = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = '保存失败：$e';
          _statusError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _fetchModels() async {
    final p = _collect();
    if (p.baseUrl.isEmpty) {
      setState(() {
        _status = '请先填写 API 地址';
        _statusError = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _status = '正在拉取模型列表…';
      _statusError = false;
    });
    try {
      final list = await ai.fetchModels(p);
      if (!mounted) return;
      setState(() {
        _fetched = list;
        if (list.isNotEmpty && _modelCtrl.text.trim().isEmpty) {
          _modelCtrl.text = list.first;
        }
        _status = list.isEmpty ? '接口未返回模型，可手动填写模型名称' : '已获取 ${list.length} 个模型';
        _statusError = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = '$e';
          _statusError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _test() async {
    final p = _collect();
    if (p.model.isEmpty) {
      setState(() {
        _status = '请先选择或填写模型名称';
        _statusError = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _status = '正在测试连接…';
      _statusError = false;
    });
    try {
      final reply = await ai.testProvider(p);
      if (!mounted) return;
      setState(() {
        _status = '连接成功：$reply';
        _statusError = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = '连接失败：$e';
          _statusError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final id = _selectedId;
    if (id == null) return;
    await ai.deleteProvider(id);
    if (!mounted) return;
    if (ai.providers.isEmpty) {
      _startNew();
    } else {
      _loadProvider(ai.activeProvider ?? ai.providers.first);
    }
    setState(() {
      _status = '已删除提供商';
      _statusError = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    return AnimatedBuilder(
      animation: ai,
      builder: (context, _) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 提供商列表
            Container(
              width: 200,
              decoration: BoxDecoration(
                color: alphaColor(p.editorFg, 0.02),
                border: Border(right: BorderSide(color: alphaColor(p.editorFg, 0.08))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 8, 6),
                    child: Row(
                      children: [
                        Text(
                          '提供商',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: alphaColor(p.editorFg, 0.55),
                          ),
                        ),
                        const Spacer(),
                        VscodeIconButton(
                          icon: Icons.add,
                          tooltip: '新建提供商',
                          iconSize: 17,
                          color: p.editorFg,
                          hoverBg: alphaColor(p.editorFg, 0.1),
                          onTap: () => _startNew(),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      children: [
                        for (final pr in ai.providers)
                          _ProviderTile(
                            palette: p,
                            provider: pr,
                            selected: pr.id == _selectedId && !_isNew,
                            active: pr.id == ai.activeProviderId,
                            onTap: () => _loadProvider(pr),
                          ),
                        if (ai.providers.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              '还没有提供商\n点击右上角 + 新建，或使用右侧模板',
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.6,
                                color: alphaColor(p.editorFg, 0.45),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // 配置表单
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isNew ? '新建提供商' : '编辑提供商',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: p.editorFg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '支持所有 OpenAI 兼容接口（/chat/completions 与 /models）。',
                      style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.5)),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final preset in kProviderPresets)
                          _PresetChip(
                            palette: p,
                            label: preset['name']!,
                            onTap: () => _startNew(preset),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _FieldRow(
                      palette: p,
                      label: '名称',
                      child: _InputBox(
                        palette: p,
                        controller: _nameCtrl,
                        hint: '例如 DeepSeek / 我的中转站',
                      ),
                    ),
                    _FieldRow(
                      palette: p,
                      label: 'API 地址',
                      child: _InputBox(
                        palette: p,
                        controller: _urlCtrl,
                        hint: 'https://api.openai.com/v1',
                      ),
                    ),
                    _FieldRow(
                      palette: p,
                      label: 'API Key',
                      child: Row(
                        children: [
                          Expanded(
                            child: _InputBox(
                              palette: p,
                              controller: _keyCtrl,
                              hint: 'sk-…（本地 Ollama 可留空）',
                              obscure: !_showKey,
                            ),
                          ),
                          const SizedBox(width: 8),
                          VscodeIconButton(
                            icon: _showKey ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            tooltip: _showKey ? '隐藏密钥' : '显示密钥',
                            iconSize: 16,
                            color: alphaColor(p.editorFg, 0.6),
                            onTap: () => setState(() => _showKey = !_showKey),
                          ),
                        ],
                      ),
                    ),
                    _FieldRow(
                      palette: p,
                      label: '模型',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _InputBox(
                                  palette: p,
                                  controller: _modelCtrl,
                                  hint: '例如 gpt-4o-mini / deepseek-chat',
                                ),
                              ),
                              const SizedBox(width: 8),
                              _SmallButton(
                                palette: p,
                                label: _busy ? '处理中…' : '拉取模型',
                                onTap: _busy ? null : _fetchModels,
                              ),
                            ],
                          ),
                          if (_fetched.isNotEmpty) ...[
                            const SizedBox(height: 7),
                            Wrap(
                              spacing: 5,
                              runSpacing: 5,
                              children: [
                                for (final m in _fetched.take(32))
                                  _ModelChip(
                                    palette: p,
                                    label: m,
                                    selected: _modelCtrl.text.trim() == m,
                                    checked: _selectedModels.contains(m),
                                    onTap: () => _toggleModel(m),
                                  ),
                                if (_fetched.length > 32)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      '等 ${_fetched.length} 个模型（可手动输入）',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: alphaColor(p.editorFg, 0.4),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '点击勾选多个模型（蓝色 ✓），保存后在 AI 面板下拉里随时切换；实心为当前使用。',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: alphaColor(p.editorFg, 0.42),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _PrimaryButton(
                          label: '保存配置',
                          onTap: _busy ? null : () => _save(),
                        ),
                        _SmallButton(
                          palette: p,
                          label: '保存并设为当前',
                          onTap: _busy ? null : () => _save(activate: true),
                        ),
                        _SmallButton(
                          palette: p,
                          label: '测试连接',
                          onTap: _busy ? null : _test,
                        ),
                        if (!_isNew)
                          _SmallButton(
                            palette: p,
                            label: '删除',
                            danger: true,
                            onTap: _busy ? null : _delete,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_busy)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(strokeWidth: 1.6),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _status,
                              style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.65)),
                            ),
                          ],
                        ),
                      )
                    else if (_status.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: _statusError
                              ? (p.isDark ? const Color(0xFF3A1D1D) : const Color(0xFFFFF0EF))
                              : alphaColor(
                                  p.isDark ? const Color(0xFF10B981) : const Color(0xFF16825D),
                                  0.12,
                                ),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: _statusError
                                ? (p.isDark ? const Color(0xFF7A2E2E) : const Color(0xFFF0B7B0))
                                : alphaColor(
                                    p.isDark ? const Color(0xFF10B981) : const Color(0xFF16825D),
                                    0.4,
                                  ),
                          ),
                        ),
                        child: SelectableText(
                          _status,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.4,
                            color: _statusError
                                ? (p.isDark ? const Color(0xFFF2B8B5) : const Color(0xFF8E1F1A))
                                : alphaColor(p.editorFg, 0.85),
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: alphaColor(p.editorFg, 0.035),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: alphaColor(p.editorFg, 0.08)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline, size: 14, color: alphaColor(p.editorFg, 0.5)),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              '当前使用：${ai.activeProvider?.name ?? '未选择'} · ${ai.activeModelName.isEmpty ? '未设置模型' : ai.activeModelName}\n'
                              '对话上下文保存在本地，不随提供商切换而丢失。',
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.55,
                                color: alphaColor(p.editorFg, 0.6),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProviderTile extends StatefulWidget {
  final VSCodePalette palette;
  final AiProviderConfig provider;
  final bool selected;
  final bool active;
  final VoidCallback onTap;

  const _ProviderTile({
    required this.palette,
    required this.provider,
    required this.selected,
    required this.active,
    required this.onTap,
  });

  @override
  State<_ProviderTile> createState() => _ProviderTileState();
}

class _ProviderTileState extends State<_ProviderTile> {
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
          margin: const EdgeInsets.only(bottom: 3),
          padding: const EdgeInsets.fromLTRB(9, 7, 8, 7),
          decoration: BoxDecoration(
            color: widget.selected
                ? p.listActiveBg
                : (_hover ? alphaColor(p.editorFg, 0.06) : Colors.transparent),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.provider.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w400,
                        color: p.editorFg,
                      ),
                    ),
                  ),
                  if (widget.active)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: p.buttonBg,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        '当前',
                        style: TextStyle(fontSize: 9.5, color: p.buttonFg),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                widget.provider.model.isEmpty ? '未设置模型' : widget.provider.model,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: alphaColor(p.editorFg, 0.45)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================ 个性化 ============================
class _PersonalizePage extends StatefulWidget {
  final AiController ai;
  const _PersonalizePage({required this.ai});

  @override
  State<_PersonalizePage> createState() => _PersonalizePageState();
}

class _PersonalizePageState extends State<_PersonalizePage> {
  late final TextEditingController _bgCtrl;

  AiController get ai => widget.ai;

  @override
  void initState() {
    super.initState();
    _bgCtrl = TextEditingController(text: ai.bgImage);
  }

  @override
  void dispose() {
    _bgCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      const typeGroup = XTypeGroup(
        label: '图片',
        extensions: ['png', 'jpg', 'jpeg', 'webp', 'bmp', 'gif'],
      );
      final XFile? file = await openFile(acceptedTypeGroups: const [typeGroup]);
      if (file == null) return;
      _bgCtrl.text = file.path;
      await ai.setBackgroundImage(file.path);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('选择图片失败：$e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    return AnimatedBuilder(
      animation: ai,
      builder: (context, _) {
        final accent = Color(ai.accentColor);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('个性化',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.editorFg)),
              const SizedBox(height: 4),
              Text('主题、强调色、字体与背景图片（修改即时生效）',
                  style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.5))),
              const SizedBox(height: 18),
              _SettingRow(
                palette: p,
                title: '颜色主题',
                subtitle: 'Dark+ 深色 IDE 或 Light+ 浅色 IDE',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SegmentButton(
                      palette: p,
                      label: '深色 Dark+',
                      icon: Icons.dark_mode_outlined,
                      selected: ai.themeMode != 'light',
                      onTap: () => ai.setThemeMode('dark'),
                    ),
                    const SizedBox(width: 6),
                    _SegmentButton(
                      palette: p,
                      label: '浅色 Light+',
                      icon: Icons.light_mode_outlined,
                      selected: ai.themeMode == 'light',
                      onTap: () => ai.setThemeMode('light'),
                    ),
                  ],
                ),
              ),
              _SettingRow(
                palette: p,
                title: '强调色',
                subtitle: '用于 AI 面板、按钮与选中态',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final c in kAccentColors)
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => ai.setAccentColor(c),
                          child: Container(
                            width: 24,
                            height: 24,
                            margin: const EdgeInsets.only(right: 7),
                            decoration: BoxDecoration(
                              color: Color(c),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: ai.accentColor == c ? Colors.white : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: ai.accentColor == c
                                ? const Icon(Icons.check, size: 14, color: Colors.white)
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              _SettingRow(
                palette: p,
                title: '编辑器字体大小',
                subtitle: '${ai.editorFontSize.toStringAsFixed(0)} px',
                child: SizedBox(
                  width: 260,
                  child: Slider(
                    value: ai.editorFontSize,
                    min: 10,
                    max: 22,
                    divisions: 12,
                    activeColor: accent,
                    onChanged: (v) => ai.setEditorFontSize(v),
                  ),
                ),
              ),
              const Divider(height: 24),
              Row(
                children: [
                  Text('背景图片',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.editorFg)),
                  const SizedBox(width: 8),
                  Text('支持 PNG / JPG / WebP',
                      style: TextStyle(fontSize: 11, color: alphaColor(p.editorFg, 0.45))),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _InputBox(
                      palette: p,
                      controller: _bgCtrl,
                      hint: '图片路径，例如 C:\\Users\\me\\Pictures\\bg.png',
                      onChanged: (v) => ai.setBackgroundImage(v.trim()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SmallButton(palette: p, label: '选择图片…', onTap: _pickImage),
                  const SizedBox(width: 6),
                  _SmallButton(
                    palette: p,
                    label: '清除',
                    onTap: () {
                      _bgCtrl.clear();
                      ai.setBackgroundImage('');
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _SettingRow(
                palette: p,
                title: '背景不透明度',
                subtitle: '${(ai.bgOpacity * 100).round()}%',
                child: SizedBox(
                  width: 260,
                  child: Slider(
                    value: ai.bgOpacity,
                    min: 0,
                    max: 1,
                    activeColor: accent,
                    onChanged: (v) => ai.setBgOpacity(v),
                  ),
                ),
              ),
              _SettingRow(
                palette: p,
                title: '背景模糊',
                subtitle: '${ai.bgBlur.toStringAsFixed(0)} px',
                child: SizedBox(
                  width: 260,
                  child: Slider(
                    value: ai.bgBlur,
                    min: 0,
                    max: 20,
                    divisions: 20,
                    activeColor: accent,
                    onChanged: (v) => ai.setBgBlur(v),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: alphaColor(p.editorFg, 0.035),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: alphaColor(p.editorFg, 0.08)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.image_outlined, size: 15, color: alphaColor(p.editorFg, 0.5)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '背景图显示在编辑器区域，不透明度与模糊值实时生效；无图片时使用纯色主题背景。',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          color: alphaColor(p.editorFg, 0.6),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================ AI 行为 ============================
class _BehaviorPage extends StatefulWidget {
  final AiController ai;
  const _BehaviorPage({required this.ai});

  @override
  State<_BehaviorPage> createState() => _BehaviorPageState();
}

class _BehaviorPageState extends State<_BehaviorPage> {
  late final TextEditingController _promptCtrl;

  AiController get ai => widget.ai;

  @override
  void initState() {
    super.initState();
    _promptCtrl = TextEditingController(text: ai.systemPrompt);
  }

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    return AnimatedBuilder(
      animation: ai,
      builder: (context, _) {
        final accent = Color(ai.accentColor);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('AI 行为',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.editorFg)),
              const SizedBox(height: 4),
              Text('控制系统提示词、回答随机度，以及不中断的对话方式',
                  style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.5))),
              const SizedBox(height: 18),
              Text('系统提示词（完全服从用户指令）',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.editorFg)),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  color: p.inputBg,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: p.inputBorder),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: TextField(
                  controller: _promptCtrl,
                  minLines: 4,
                  maxLines: 8,
                  style: TextStyle(fontSize: 13, height: 1.5, color: p.inputFg),
                  cursorColor: accent,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _PrimaryButton(
                    label: '保存提示词',
                    onTap: () async {
                      await ai.setSystemPrompt(_promptCtrl.text);
                      if (context.mounted) {
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          const SnackBar(content: Text('系统提示词已保存')),
                        );
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  _SmallButton(
                    palette: p,
                    label: '恢复默认',
                    onTap: () {
                      _promptCtrl.text = kDefaultSystemPrompt;
                      ai.setSystemPrompt(kDefaultSystemPrompt);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _SettingRow(
                palette: p,
                title: '温度（temperature）',
                subtitle: ai.temperature.toStringAsFixed(2),
                child: SizedBox(
                  width: 260,
                  child: Slider(
                    value: ai.temperature,
                    min: 0,
                    max: 2,
                    divisions: 20,
                    activeColor: accent,
                    onChanged: (v) => ai.setTemperature(v),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _SettingRow(
                palette: p,
                title: '生成中发送的默认行为',
                subtitle: ai.busySendMode == 'interject' ? '直接插话' : '排队等待',
                child: _BusyModeSwitch(palette: p, ai: ai, accent: accent),
              ),
              const SizedBox(height: 8),
              _SettingRow(
                palette: p,
                title: '本地执行权限',
                subtitle: ai.toolPermission == kToolFull
                    ? '完全访问：AI 请求的命令自动执行，结果自动回传给 AI 继续'
                    : ai.toolPermission == kToolNone
                        ? '不可访问：AI 无法请求执行本地命令'
                        : '按需请求：每个命令都需要你在面板中点击「执行」',
                child: Row(
                  children: [
                    _SegmentButton(
                      palette: p,
                      label: '完全访问',
                      icon: Icons.verified_user_outlined,
                      selected: ai.toolPermission == kToolFull,
                      onTap: () => ai.setToolPermission(kToolFull),
                    ),
                    const SizedBox(width: 6),
                    _SegmentButton(
                      palette: p,
                      label: '按需请求',
                      icon: Icons.touch_app_outlined,
                      selected: ai.toolPermission == kToolAsk,
                      onTap: () => ai.setToolPermission(kToolAsk),
                    ),
                    const SizedBox(width: 6),
                    _SegmentButton(
                      palette: p,
                      label: '不可访问',
                      icon: Icons.block_outlined,
                      selected: ai.toolPermission == kToolNone,
                      onTap: () => ai.setToolPermission(kToolNone),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _InfoCard(
                palette: p,
                icon: Icons.terminal_outlined,
                title: '本地命令执行',
                body: 'AI 需要执行命令时会在回复中输出 ```bash …``` 代码块。「完全访问」下命令自动执行并把 stdout/stderr/退出码回传给 AI 继续；「按需请求」下代码块旁出现「执行」按钮，由你逐条放行；「不可访问」时 AI 只能给你可复制的命令文本。命令在本地 shell 中执行，超时 120 秒自动终止。',
              ),
              const SizedBox(height: 8),
              _InfoCard(
                palette: p,
                icon: Icons.check_circle_outline,
                title: '排队与插话',
                body: '生成过程中继续发送消息时可以自由选择：排队——当前回复结束后自动依次处理，绝不打断；插话——立刻打断当前生成（已生成的部分保留并写入本地上下文），新消息立即执行。输入框旁的按钮每次发送时都可以临时切换，此处只是 Enter 键的默认行为。',
              ),
              const SizedBox(height: 10),
              _InfoCard(
                palette: p,
                icon: Icons.storage_outlined,
                title: '本地无限上下文',
                body: '每一轮用户消息与 AI 回复都会实时追加写入本地 JSONL 文件，不压缩、不截断、不设置上限。每次运行 AI 时按时间升序读取全部上下文（更早的在前，更晚的在后）并完整发送，不依赖提供商原本的上下文窗口设置。',
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================ 本地上下文 ============================
class _ContextPage extends StatefulWidget {
  final AiController ai;
  const _ContextPage({required this.ai});

  @override
  State<_ContextPage> createState() => _ContextPageState();
}

class _ContextPageState extends State<_ContextPage> {
  Future<ContextStats>? _future;

  AiController get ai => widget.ai;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    setState(() {
      _future = ai.contextStats();
    });
  }

  String _fmtBytes(int b) {
    if (b >= 1024 * 1024) return '${(b / 1024 / 1024).toStringAsFixed(2)} MB';
    if (b >= 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '$b B';
  }

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    return FutureBuilder<ContextStats>(
      future: _future,
      builder: (context, snap) {
        final stats = snap.data;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('本地上下文',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.editorFg)),
                  const Spacer(),
                  _SmallButton(palette: p, label: '刷新', onTap: _refresh),
                ],
              ),
              const SizedBox(height: 4),
              Text('我们自己的上下文：本地保存、无压缩、无限长度、按时间读取',
                  style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.5))),
              const SizedBox(height: 16),
              if (stats != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        palette: p,
                        label: '对话数',
                        value: '${stats.conversations}',
                        icon: Icons.forum_outlined,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        palette: p,
                        label: '上下文消息',
                        value: '${stats.messages}',
                        icon: Icons.notes,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        palette: p,
                        label: '占用空间',
                        value: _fmtBytes(stats.bytes),
                        icon: Icons.sd_storage_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.inputBg,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: p.inputBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.folder_outlined, size: 15, color: alphaColor(p.editorFg, 0.55)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectableText(
                          stats.directory,
                          style: TextStyle(
                            fontFamily: 'Consolas',
                            fontFamilyFallback: const ['DejaVu Sans Mono', 'monospace'],
                            fontSize: 12,
                            color: alphaColor(p.editorFg, 0.8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              const SizedBox(height: 18),
              _ContextRule(
                palette: p,
                index: '1',
                title: '追加式存储，不压缩',
                body: '每条消息以一行 JSON 追加写入 contexts/<会话ID>.jsonl，从不改写旧内容、不做摘要压缩。',
              ),
              _ContextRule(
                palette: p,
                index: '2',
                title: '无限长度',
                body: '不设置消息条数、字符数或文件大小上限，也不使用提供商默认的 256K / 1M 上下文窗口做截断。',
              ),
              _ContextRule(
                palette: p,
                index: '3',
                title: '实时写入',
                body: '用户消息发送时立即落盘；AI 回复生成完成后立即追加（即使中途停止也会保存已生成的部分）。',
              ),
              _ContextRule(
                palette: p,
                index: '4',
                title: '按时间读取',
                body: '每次 AI 运行前读取该会话的全部本地上下文，按时间戳升序排列：更早的在前，更晚的在后，完整作为请求上下文。',
              ),
              const SizedBox(height: 18),
              Text('当前会话：${ai.messages.length} 条消息（${ai.conversationId}）',
                  style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.5))),
              const SizedBox(height: 12),
              _SmallButton(
                palette: p,
                label: '清空全部本地上下文',
                danger: true,
                onTap: ai.isStreaming
                    ? null
                    : () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: p.menuBg,
                            title: Text('清空全部本地上下文？', style: TextStyle(fontSize: 15, color: p.editorFg)),
                            content: Text(
                              '将删除 contexts 目录下的全部 JSONL 文件，此操作不可恢复。',
                              style: TextStyle(fontSize: 12.5, color: alphaColor(p.editorFg, 0.7)),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('取消'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                style: TextButton.styleFrom(
                                  foregroundColor: p.isDark
                                      ? const Color(0xFFF48771)
                                      : const Color(0xFFC72E29),
                                ),
                                child: const Text('清空'),
                              ),
                            ],
                          ),
                        );
                        if (ok == true) {
                          await ai.clearAllContexts();
                          _refresh();
                        }
                      },
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================ 预览与管线 ============================
class _PipelinePage extends StatefulWidget {
  final AiController ai;
  const _PipelinePage({required this.ai});

  @override
  State<_PipelinePage> createState() => _PipelinePageState();
}

class _PipelinePageState extends State<_PipelinePage> {
  late final TextEditingController _ctrl;
  String _status = '';

  AiController get ai => widget.ai;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(ai.pipeline.toJson()),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('预览与 3D 管线',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.editorFg)),
          const SizedBox(height: 4),
          Text('AI 可编写 / 修改这份管线并在旁侧预览中直接运行；也可以手动编辑后应用。',
              style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.5))),
          const SizedBox(height: 14),
          Container(
            height: 330,
            decoration: BoxDecoration(
              color: p.isDark ? const Color(0xFF12161C) : p.inputBg,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: p.inputBorder),
            ),
            padding: const EdgeInsets.all(10),
            child: TextField(
              controller: _ctrl,
              maxLines: null,
              expands: true,
              style: TextStyle(
                fontFamily: 'Consolas',
                fontFamilyFallback: const ['JetBrains Mono', 'DejaVu Sans Mono', 'monospace'],
                fontSize: 12.5,
                height: 1.5,
                color: p.isDark ? const Color(0xFFD4D4D4) : const Color(0xFF1F2328),
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _PrimaryButton(
                label: '应用管线',
                onTap: () async {
                  final parsed = PreviewPipeline.tryParse(_ctrl.text);
                  if (parsed == null) {
                    setState(() => _status = 'JSON 无效：至少包含 model 等字段');
                    return;
                  }
                  await ai.applyPipeline(parsed);
                  setState(() => _status = '管线已应用，左侧预览会立即更新');
                },
              ),
              const SizedBox(width: 8),
              _SmallButton(
                palette: p,
                label: '恢复默认',
                onTap: () {
                  final def = PreviewPipeline();
                  _ctrl.text = const JsonEncoder.withIndent('  ').convert(def.toJson());
                  ai.applyPipeline(def);
                  setState(() => _status = '已恢复默认管线');
                },
              ),
              const SizedBox(width: 12),
              if (_status.isNotEmpty)
                Expanded(
                  child: Text(
                    _status,
                    style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.65)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _InfoCard(
            palette: p,
            icon: Icons.view_in_ar_outlined,
            title: '可用字段',
            body: 'model：builtin:robot / builtin:cube / builtin:sphere 或本地 .vrm/.glb/.gltf 文件路径\n'
                'autoRotate：true / false；speed：自动旋转速度（度/秒）\n'
                'yaw / pitch：初始朝向角；zoom / scale：缩放\n'
                'color：模型叠色（#RRGGBB，留空保持原色）；background：预览背景色\n'
                'wireframe：true 时以线框显示',
          ),
        ],
      ),
    );
  }
}

// ============================ 关于 ============================
class _AboutPage extends StatelessWidget {
  final AiController ai;
  const _AboutPage({required this.ai});

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/icon.png', width: 72, height: 72),
          const SizedBox(height: 12),
          Text('DZT Code',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: p.editorFg)),
          const SizedBox(height: 6),
          Text('版本 1.1.0 · AI 驱动的工作台',
              style: TextStyle(fontSize: 12.5, color: alphaColor(p.editorFg, 0.6))),
          const SizedBox(height: 14),
          Text(
            '以 AI 为核心的本地编程工作台：右侧常驻 AI 面板、\n'
            '本地无限上下文、AI 代码补全、3D / VRM 预览与管线编辑。',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, height: 1.6, color: alphaColor(p.editorFg, 0.7)),
          ),
          const SizedBox(height: 18),
          Text(
            '数据目录：${ai.store.root.path}',
            style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.45)),
          ),
        ],
      ),
    );
  }
}

// ============================ 通用小组件 ============================
// ============================ 生成中发送行为切换 ============================
class _BusyModeSwitch extends StatelessWidget {
  final VSCodePalette palette;
  final AiController ai;
  final Color accent;

  const _BusyModeSwitch({
    required this.palette,
    required this.ai,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    Widget item(String mode, IconData icon, String label) {
      final selected = ai.busySendMode == mode;
      return Tooltip(
        message: mode == 'queue'
            ? 'Enter 发送时排队等待，不打断当前生成'
            : 'Enter 发送时直接插话，打断当前生成并立即执行',
        child: GestureDetector(
          onTap: () => ai.setBusySendMode(mode),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? alphaColor(accent, 0.18)
                  : alphaColor(p.editorFg, 0.05),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: selected
                    ? alphaColor(accent, 0.8)
                    : alphaColor(p.editorFg, 0.18),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: selected ? accent : alphaColor(p.editorFg, 0.55)),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? accent : alphaColor(p.editorFg, 0.75),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        item('queue', Icons.queue, '排队等待'),
        const SizedBox(width: 6),
        item('interject', Icons.bolt, '直接插话'),
      ],
    );
  }
}

class _SettingRow extends StatelessWidget {
  final VSCodePalette palette;
  final String title;
  final String subtitle;
  final Widget child;

  const _SettingRow({
    required this.palette,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 230,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 13, color: p.editorFg)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 11, color: alphaColor(p.editorFg, 0.48))),
              ],
            ),
          ),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: child)),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final VSCodePalette palette;
  final IconData icon;
  final String title;
  final String body;

  const _InfoCard({
    required this.palette,
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: alphaColor(p.editorFg, 0.035),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: alphaColor(p.editorFg, 0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 15, color: p.link),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.editorFg)),
                const SizedBox(height: 3),
                Text(body,
                    style: TextStyle(fontSize: 11.5, height: 1.55, color: alphaColor(p.editorFg, 0.62))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContextRule extends StatelessWidget {
  final VSCodePalette palette;
  final String index;
  final String title;
  final String body;

  const _ContextRule({
    required this.palette,
    required this.index,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: alphaColor(p.link, 0.18),
              shape: BoxShape.circle,
            ),
            child: Text(index,
                style: TextStyle(fontSize: 11, color: p.link, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.editorFg)),
                const SizedBox(height: 2),
                Text(body,
                    style: TextStyle(fontSize: 11.5, height: 1.5, color: alphaColor(p.editorFg, 0.62))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final VSCodePalette palette;
  final String label;
  final String value;
  final IconData icon;
  const _StatCard({
    required this.palette,
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: alphaColor(p.editorFg, 0.035),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: alphaColor(p.editorFg, 0.09)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: p.link),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.editorFg)),
              Text(label, style: TextStyle(fontSize: 11, color: alphaColor(p.editorFg, 0.5))),
            ],
          ),
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  final VSCodePalette palette;
  final String label;
  final Widget child;

  const _FieldRow({
    required this.palette,
    required this.label,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: alphaColor(p.editorFg, 0.8))),
          const SizedBox(height: 5),
          child,
        ],
      ),
    );
  }
}

class _InputBox extends StatelessWidget {
  final VSCodePalette palette;
  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final ValueChanged<String>? onChanged;

  const _InputBox({
    required this.palette,
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: p.inputBg,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: p.inputBorder),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 9),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        obscureText: obscure,
        onChanged: onChanged,
        style: TextStyle(fontSize: 12.5, color: p.inputFg),
        cursorColor: p.inputFg,
        cursorWidth: 1,
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          hintText: hint,
          hintStyle: TextStyle(fontSize: 12, color: p.inputPlaceholder),
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const _PrimaryButton({required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    return MouseRegion(
      cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: onTap == null ? alphaColor(p.buttonBg, 0.4) : p.buttonBg,
            borderRadius: BorderRadius.circular(3),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: onTap == null ? alphaColor(p.buttonFg, 0.6) : p.buttonFg,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  final VSCodePalette palette;
  final String label;
  final VoidCallback? onTap;
  final bool danger;
  const _SmallButton({
    required this.palette,
    required this.label,
    this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return MouseRegion(
      cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: danger
                ? alphaColor(p.isDark ? const Color(0xFFE53935) : const Color(0xFFC72E29),
                    p.isDark ? 0.12 : 0.08)
                : alphaColor(p.editorFg, 0.06),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: danger
                  ? alphaColor(p.isDark ? const Color(0xFFE53935) : const Color(0xFFC72E29),
                      p.isDark ? 0.6 : 0.45)
                  : alphaColor(p.editorFg, 0.2),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: onTap == null
                  ? alphaColor(p.editorFg, 0.35)
                  : (danger
                      ? (p.isDark ? const Color(0xFFF48771) : const Color(0xFFC72E29))
                      : p.editorFg),
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final VSCodePalette palette;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.palette,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF0E639C) : alphaColor(p.editorFg, 0.05),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: selected ? const Color(0xFF0E639C) : alphaColor(p.editorFg, 0.16),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: selected ? Colors.white : alphaColor(p.editorFg, 0.7)),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: selected ? Colors.white : p.editorFg,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final VSCodePalette palette;
  final String label;
  final VoidCallback onTap;
  const _PresetChip({required this.palette, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: alphaColor(p.editorFg, 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: alphaColor(p.editorFg, 0.15)),
          ),
          child: Text(label, style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.8))),
        ),
      ),
    );
  }
}

class _ModelChip extends StatelessWidget {
  final VSCodePalette palette;
  final String label;
  /// 当前默认使用中的模型（实心高亮）。
  final bool selected;
  /// 已勾选加入面板快捷切换列表（勾选角标 + 强调边框）。
  final bool checked;
  final VoidCallback onTap;
  const _ModelChip({
    required this.palette,
    required this.label,
    required this.selected,
    this.checked = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: selected
                ? p.buttonBg
                : (checked ? alphaColor(p.link, 0.12) : alphaColor(p.editorFg, 0.05)),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: selected
                  ? p.buttonBg
                  : (checked ? p.link : alphaColor(p.editorFg, 0.14)),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (checked && !selected) ...[
                Icon(Icons.check, size: 11, color: p.link),
                const SizedBox(width: 3),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: selected
                      ? p.buttonFg
                      : (checked ? p.link : alphaColor(p.editorFg, 0.78)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
