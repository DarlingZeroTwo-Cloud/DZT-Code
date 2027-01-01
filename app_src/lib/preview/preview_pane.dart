import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../ai/ai_controller.dart';
import '../ai/ai_models.dart';
import '../vscode/vscode_theme.dart';
import '../vscode/vscode_widgets.dart';
import 'model_loader.dart';
import 'model_painter.dart';

/// 旁侧预览分区：3D / VRM 预览 + 管线 JSON 编辑。
class PreviewPane extends StatefulWidget {
  final AiController ai;
  final VoidCallback onAskAi;
  final VoidCallback onOpenSettings;

  const PreviewPane({
    super.key,
    required this.ai,
    required this.onAskAi,
    required this.onOpenSettings,
  });

  @override
  State<PreviewPane> createState() => _PreviewPaneState();
}

class _PreviewPaneState extends State<PreviewPane> {
  final TextEditingController _pipelineCtrl = TextEditingController();
  LoadedModel? _model;
  String? _loadError;
  bool _loading = false;
  int _loadToken = 0;
  String _loadedSpec = '';
  String _mode = '3d'; // 3d / pipeline
  String _pipelineMsg = '';
  bool _pipelineMsgError = false;

  double _yaw = -24;
  double _pitch = -8;
  double _zoom = 1;

  Timer? _ticker;
  DateTime _lastTick = DateTime.now();
  String _lastPipelineJson = '';

  AiController get ai => widget.ai;

  @override
  void initState() {
    super.initState();
    _applyPipelineToUi(initial: true);
    ai.settingsRevision.addListener(_onSettingsChanged);
    _ticker = Timer.periodic(const Duration(milliseconds: 33), (_) => _tick());
  }

  @override
  void dispose() {
    ai.settingsRevision.removeListener(_onSettingsChanged);
    _ticker?.cancel();
    _pipelineCtrl.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    _applyPipelineToUi();
  }

  void _applyPipelineToUi({bool initial = false}) {
    final p = ai.pipeline;
    final json = const JsonEncoder.withIndent('  ').convert(p.toJson());
    final changed = json != _lastPipelineJson;
    if (!changed) return;
    _lastPipelineJson = json;
    _pipelineCtrl.text = json;
    _yaw = p.yaw;
    _pitch = p.pitch;
    _zoom = p.zoom;
    _pipelineMsg = '';
    if (initial || p.model != _loadedSpec) {
      _loadModel(p.model);
    }
    if (mounted) setState(() {});
  }

  void _onPipelineEdited() {
    final parsed = PreviewPipeline.tryParse(_pipelineCtrl.text);
    if (parsed == null) {
      setState(() {
        _pipelineMsg = 'JSON 无效：至少包含 model 等字段';
        _pipelineMsgError = true;
      });
      return;
    }
    ai.applyPipeline(parsed);
    setState(() {
      _pipelineMsg = '管线已应用';
      _pipelineMsgError = false;
    });
  }

  Future<void> _loadModel(String spec) async {
    _loadedSpec = spec.trim();
    final token = ++_loadToken;
    // 空白视口：不加载任何模型
    if (_loadedSpec.isEmpty) {
      setState(() {
        _model = null;
        _loading = false;
        _loadError = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final m = await ModelLoader.load(spec);
      if (!mounted || token != _loadToken) return;
      setState(() {
        _model = m;
        _loading = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _model = null;
        _loading = false;
        _loadError = e is ModelParseException ? e.message : '模型加载失败：$e';
      });
    }
  }

  void _tick() {
    if (!mounted) return;
    final p = ai.pipeline;
    if (!p.autoRotate || _mode != '3d' || _loading) {
      _lastTick = DateTime.now();
      return;
    }
    final now = DateTime.now();
    final dt = now.difference(_lastTick).inMicroseconds / 1000000.0;
    _lastTick = now;
    if (dt <= 0 || dt > 0.5) return;
    setState(() {
      _yaw += p.speed * dt;
    });
  }

  Future<void> _pickModel() async {
    try {
      const group = XTypeGroup(
        label: '3D 模型',
        extensions: ['vrm', 'glb', 'gltf', 'VRM', 'GLB', 'GLTF'],
      );
      final XFile? file = await openFile(acceptedTypeGroups: const [group]);
      if (file == null) return;
      final np = ai.pipeline.copy()..model = file.path;
      await ai.applyPipeline(np);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = '选择模型失败：$e';
        });
      }
    }
  }

  Color _parseColor(String hex, Color fallback) {
    var s = hex.trim().replaceFirst('#', '');
    if (s.length == 6) s = 'FF$s';
    if (s.length != 8) return fallback;
    final v = int.tryParse(s, radix: 16);
    if (v == null) return fallback;
    return Color(v);
  }

  Color _overlayBg(VSCodePalette p) =>
      p.isDark ? const Color(0x99101720) : const Color(0xEBFFFFFF);
  Color _overlayFg(VSCodePalette p) =>
      p.isDark ? const Color(0xFFE6EDF3) : const Color(0xFF1F2328);
  Color _overlayMuted(VSCodePalette p) =>
      p.isDark ? const Color(0xFF8FA3B8) : alphaColor(const Color(0xFF1F2328), 0.62);
  Color _hoverBg(VSCodePalette p) =>
      p.isDark ? alphaColor(Colors.white, 0.08) : alphaColor(Colors.black, 0.06);

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    final pipe = ai.pipeline;
    final bg = pipe.background.trim().isEmpty ||
            (!p.isDark && pipe.background.trim().toLowerCase() == '#0b1220')
        ? p.editorBg
        : _parseColor(pipe.background, p.editorBg);
    return Container(
      decoration: BoxDecoration(
        color: p.editorBg,
        border: Border(left: BorderSide(color: p.sideBarBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(p, pipe),
          Expanded(
            child: _mode == '3d' ? _buildViewport(p, pipe, bg) : _buildPipelineEditor(p),
          ),
        ],
      ),
    );
  }

  /// 空白视口引导：默认不加载任何模型，从这里选择。
  Widget _buildEmptyHint(VSCodePalette p) {
    Widget item(String label, IconData icon, String spec) => TextButton.icon(
          onPressed: () {
            if (spec == '__open') {
              _pickModel();
              return;
            }
            final np = ai.pipeline.copy()..model = spec;
            ai.applyPipeline(np);
          },
          icon: Icon(icon, size: 15, color: alphaColor(p.titleBarFg, 0.8)),
          label: Text(label, style: TextStyle(fontSize: 12, color: alphaColor(p.titleBarFg, 0.85))),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
        );
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: _overlayBg(p),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: alphaColor(p.titleBarFg, 0.16)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.view_in_ar_outlined, size: 30, color: alphaColor(p.titleBarFg, 0.5)),
            const SizedBox(height: 8),
            Text(
              '空白预览',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: alphaColor(p.titleBarFg, 0.8)),
            ),
            const SizedBox(height: 3),
            Text(
              '打开本地模型，或从内置模型开始',
              style: TextStyle(fontSize: 11, color: alphaColor(p.titleBarFg, 0.5)),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                item('机器人', Icons.smart_toy_outlined, 'builtin:robot'),
                item('立方体', Icons.crop_square_outlined, 'builtin:cube'),
                item('球体', Icons.circle_outlined, 'builtin:sphere'),
                item('打开模型…', Icons.folder_open, '__open'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(VSCodePalette p, PreviewPipeline pipe) {
    return Container(
      height: 35,
      padding: const EdgeInsets.only(left: 10, right: 4),
      decoration: BoxDecoration(
        color: p.tabBarBg,
        border: Border(bottom: BorderSide(color: p.tabBorder)),
      ),
      child: Row(
        children: [
          Icon(Icons.view_in_ar_outlined, size: 15, color: alphaColor(p.titleBarFg, 0.8)),
          const SizedBox(width: 6),
          Text(
            '预览',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: p.titleBarFg,
            ),
          ),
          const SizedBox(width: 10),
          _PreviewModeTab(
            palette: p,
            label: '3D 模型',
            active: _mode == '3d',
            onTap: () => setState(() => _mode = '3d'),
          ),
          _PreviewModeTab(
            palette: p,
            label: '管线',
            active: _mode == 'pipeline',
            onTap: () => setState(() => _mode = 'pipeline'),
          ),
          const Spacer(),
          VscodeIconButton(
            icon: Icons.auto_awesome,
            tooltip: '让 AI 编写 / 修改管线',
            iconSize: 15,
            color: p.link,
            hoverBg: _hoverBg(p),
            onTap: widget.onAskAi,
          ),
          if (_mode == '3d') ...[
            VscodeIconButton(
              icon: Icons.sync,
              tooltip: pipe.autoRotate ? '自动旋转：开' : '自动旋转：关',
              iconSize: 15,
              color: pipe.autoRotate
                  ? p.link
                  : alphaColor(p.titleBarFg, 0.5),
              hoverBg: _hoverBg(p),
              onTap: () {
                final np = ai.pipeline.copy()..autoRotate = !ai.pipeline.autoRotate;
                ai.applyPipeline(np);
              },
            ),
            VscodeIconButton(
              icon: Icons.restart_alt,
              tooltip: '重置视角',
              iconSize: 16,
              color: alphaColor(p.titleBarFg, 0.7),
              hoverBg: _hoverBg(p),
              onTap: () {
                setState(() {
                  _yaw = ai.pipeline.yaw;
                  _pitch = ai.pipeline.pitch;
                  _zoom = ai.pipeline.zoom;
                });
              },
            ),
            VscodeIconButton(
              icon: Icons.folder_open,
              tooltip: '打开 .vrm / .glb / .gltf 模型',
              iconSize: 15,
              color: alphaColor(p.titleBarFg, 0.7),
              hoverBg: _hoverBg(p),
              onTap: _pickModel,
            ),
            PopupMenuButton<String>(
              tooltip: '切换模型（内置 / 空白）',
              position: PopupMenuPosition.under,
              padding: EdgeInsets.zero,
              color: p.menuBg,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
                side: BorderSide(color: p.menuBorder),
              ),
              onSelected: (value) {
                if (value == '__open') {
                  _pickModel();
                  return;
                }
                final np = ai.pipeline.copy()..model = value;
                ai.applyPipeline(np);
              },
              itemBuilder: (ctx) => [
                for (final e in const [
                  ('空白视口', '', Icons.remove),
                  ('内置机器人', 'builtin:robot', Icons.smart_toy_outlined),
                  ('内置立方体', 'builtin:cube', Icons.crop_square_outlined),
                  ('内置球体', 'builtin:sphere', Icons.circle_outlined),
                ])
                  PopupMenuItem<String>(
                    value: e.$2,
                    height: 32,
                    child: Row(
                      children: [
                        Icon(e.$3, size: 14, color: alphaColor(p.titleBarFg, 0.7)),
                        const SizedBox(width: 7),
                        Text(e.$1, style: TextStyle(fontSize: 12, color: p.menuFg)),
                        const Spacer(),
                        if (pipe.model == e.$2)
                          Icon(Icons.check, size: 13, color: p.link),
                      ],
                    ),
                  ),
                PopupMenuItem<String>(
                  enabled: false,
                  height: 8,
                  padding: EdgeInsets.zero,
                  child: Divider(height: 1, color: alphaColor(p.menuFg, 0.15)),
                ),
                PopupMenuItem<String>(
                  value: '__open',
                  height: 32,
                  child: Row(
                    children: [
                      Icon(Icons.folder_open, size: 14, color: alphaColor(p.menuFg, 0.65)),
                      const SizedBox(width: 7),
                      Text('打开本地模型 (.vrm/.glb/.gltf)…',
                          style: TextStyle(fontSize: 12, color: p.menuFg)),
                    ],
                  ),
                ),
              ],
              child: Icon(Icons.layers_outlined,
                  size: 15, color: alphaColor(p.titleBarFg, 0.7)),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }

  Widget _buildViewport(VSCodePalette p, PreviewPipeline pipe, Color bg) {
    final tint = pipe.color.trim().isEmpty ? null : _parseColor(pipe.color, Colors.transparent);
    return Container(
      color: bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) {
              setState(() {
                _yaw += d.delta.dx * 0.45;
                _pitch = (_pitch + d.delta.dy * 0.35).clamp(-85.0, 85.0);
              });
            },
            onDoubleTap: () {
              setState(() {
                _yaw = pipe.yaw;
                _pitch = pipe.pitch;
                _zoom = pipe.zoom;
              });
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: Listener(
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent) {
                    setState(() {
                      final factor = event.scrollDelta.dy > 0 ? 0.92 : 1.08;
                      _zoom = (_zoom * factor).clamp(0.25, 5.0);
                    });
                  }
                },
                child: CustomPaint(
                  painter: _model == null
                      ? null
                      : ModelPainter(
                          model: _model!,
                          yawRad: _yaw * math.pi / 180,
                          pitchRad: _pitch * math.pi / 180,
                          zoom: _zoom * pipe.scale,
                          tint: tint,
                          wireframe: pipe.wireframe,
                          wireframeColor: p.isDark
                              ? const Color(0x99C8D6E5)
                              : const Color(0xAA1F4E79),
                        ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          if (_model == null && !_loading && _loadError == null) _buildEmptyHint(p),
          if (_loading)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: p.link),
                  ),
                  const SizedBox(height: 10),
                  Text('正在解析模型…', style: TextStyle(fontSize: 12, color: _overlayMuted(p))),
                ],
              ),
            ),
          if (_loadError != null)
            Center(
              child: Container(
                margin: const EdgeInsets.all(18),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.isDark ? const Color(0xE61A1F2B) : const Color(0xFFFFF0EF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: p.isDark ? const Color(0xFF7A2E2E) : const Color(0xFFF0B7B0)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: p.isDark ? const Color(0xFFF48771) : const Color(0xFFC72E29),
                        size: 26),
                    const SizedBox(height: 8),
                    Text(
                      _loadError!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: p.isDark ? const Color(0xFFF2B8B5) : const Color(0xFF8E1F1A),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MiniBtn(
                          label: '重试',
                          onTap: () => _loadModel(ai.pipeline.model),
                        ),
                        const SizedBox(width: 8),
                        _MiniBtn(label: '使用内置机器人', onTap: () {
                          final np = ai.pipeline.copy()..model = 'builtin:robot';
                          ai.applyPipeline(np);
                        }),
                        const SizedBox(width: 8),
                        _MiniBtn(label: '打开模型…', onTap: _pickModel),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (_model != null && !_loading && _loadError == null) ...[
            Positioned(
              left: 10,
              top: 9,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: _overlayBg(p),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: alphaColor(p.editorFg, p.isDark ? 0.08 : 0.14),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _model!.name,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _overlayFg(p),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${_model!.triangleCount} 三角面 · ${_model!.vertexCount} 顶点',
                      style: TextStyle(fontSize: 10, color: _overlayMuted(p)),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 10,
              top: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: _overlayBg(p),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: alphaColor(p.editorFg, p.isDark ? 0.08 : 0.14),
                  ),
                ),
                child: Text(
                  'Y ${_yaw.round()}°  X ${_pitch.round()}°  ${(_zoom * 100).round()}%',
                  style: TextStyle(fontSize: 10, color: _overlayMuted(p)),
                ),
              ),
            ),
            Positioned(
              left: 10,
              bottom: 9,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _overlayBg(p),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: alphaColor(p.editorFg, p.isDark ? 0.08 : 0.14),
                  ),
                ),
                child: Text(
                  '拖拽旋转 · 滚轮缩放 · 双击重置',
                  style: TextStyle(fontSize: 10, color: _overlayMuted(p)),
                ),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 9,
              child: Container(
                decoration: BoxDecoration(
                  color: _overlayBg(p),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: alphaColor(p.editorFg, p.isDark ? 0.08 : 0.14),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ViewportBtn(
                      palette: p,
                      icon: Icons.remove,
                      onTap: () => setState(() => _zoom = (_zoom * 0.88).clamp(0.25, 5.0)),
                    ),
                    _ViewportBtn(
                      palette: p,
                      icon: Icons.add,
                      onTap: () => setState(() => _zoom = (_zoom * 1.14).clamp(0.25, 5.0)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPipelineEditor(VSCodePalette p) {
    return Container(
      color: p.editorBg,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'AI 可以编写/修改这份管线 JSON，点击“应用到管线”或在对话中直接应用；模型路径支持 builtin:* 与本地 .vrm/.glb/.gltf。',
            style: TextStyle(fontSize: 11, height: 1.5, color: alphaColor(p.editorFg, 0.55)),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: p.isDark ? const Color(0xFF12161C) : p.inputBg,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: p.inputBorder),
              ),
              padding: const EdgeInsets.all(9),
              child: TextField(
                controller: _pipelineCtrl,
                maxLines: null,
                expands: true,
                style: TextStyle(
                  fontFamily: 'Consolas',
                  fontFamilyFallback: const ['JetBrains Mono', 'DejaVu Sans Mono', 'monospace'],
                  fontSize: 12,
                  height: 1.5,
                  color: p.editorFg,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _MiniBtn(label: '应用到管线', primary: true, onTap: _onPipelineEdited),
              const SizedBox(width: 8),
              _MiniBtn(
                label: '恢复默认',
                onTap: () {
                  final def = PreviewPipeline();
                  ai.applyPipeline(def);
                },
              ),
              const SizedBox(width: 8),
              _MiniBtn(label: '打开模型…', onTap: _pickModel),
              const SizedBox(width: 10),
              if (_pipelineMsg.isNotEmpty)
                Expanded(
                  child: Text(
                    _pipelineMsg,
                    style: TextStyle(
                      fontSize: 11,
                      color: _pipelineMsgError
                          ? (p.isDark ? const Color(0xFFF48771) : const Color(0xFFC72E29))
                          : (p.isDark ? const Color(0xFF3FB950) : const Color(0xFF16825D)),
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

class _PreviewModeTab extends StatelessWidget {
  final VSCodePalette palette;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _PreviewModeTab({
    required this.palette,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 35,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          margin: const EdgeInsets.only(right: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? p.tabActiveTopBorder : Colors.transparent,
                width: 1.5,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: active ? p.titleBarFg : alphaColor(p.titleBarFg, 0.55),
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniBtn extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  const _MiniBtn({required this.label, this.onTap, this.primary = false});

  @override
  State<_MiniBtn> createState() => _MiniBtnState();
}

class _MiniBtnState extends State<_MiniBtn> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    final bg = widget.primary
        ? p.buttonBg
        : (_hover ? alphaColor(p.editorFg, 0.12) : alphaColor(p.editorFg, 0.06));
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          height: 27,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(3),
            border: widget.primary ? null : Border.all(color: alphaColor(p.editorFg, 0.16)),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 11.5,
              color: widget.primary ? p.buttonFg : p.editorFg,
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewportBtn extends StatelessWidget {
  final VSCodePalette palette;
  final IconData icon;
  final VoidCallback onTap;
  const _ViewportBtn({
    required this.palette,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 24,
          height: 24,
          child: Icon(icon, size: 15, color: palette.titleBarFg),
        ),
      ),
    );
  }
}
