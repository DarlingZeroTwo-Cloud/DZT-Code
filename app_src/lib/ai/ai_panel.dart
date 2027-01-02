import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../vscode/vscode_theme.dart';
import '../vscode/vscode_widgets.dart';
import 'ai_controller.dart';
import 'ai_models.dart';
import 'markdown_view.dart';

/// 右侧常驻 AI 分区。
class AiPanel extends StatefulWidget {
  final AiController ai;
  final VoidCallback onOpenSettings;
  final VoidCallback onCollapse;
  final void Function(String code, String language) onApplyCode;
  final VoidCallback onCompleteCode;
  final VoidCallback onAskPreview;

  const AiPanel({
    super.key,
    required this.ai,
    required this.onOpenSettings,
    required this.onCollapse,
    required this.onApplyCode,
    required this.onCompleteCode,
    required this.onAskPreview,
  });

  @override
  State<AiPanel> createState() => _AiPanelState();
}

class _AiPanelState extends State<AiPanel> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final FocusNode _inputFocus = FocusNode();

  AiController get ai => widget.ai;

  @override
  void initState() {
    super.initState();
    ai.addListener(_onAiChanged);
  }

  @override
  void didUpdateWidget(covariant AiPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ai != widget.ai) {
      oldWidget.ai.removeListener(_onAiChanged);
      widget.ai.addListener(_onAiChanged);
    }
  }

  @override
  void dispose() {
    ai.removeListener(_onAiChanged);
    _inputCtrl.dispose();
    _scroll.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _onAiChanged() {
    // 新消息 / 流式增量时保持滚动到底部
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (_scroll.offset >= max - 160) {
        _scroll.jumpTo(max);
      }
    });
  }

  void _sendCurrent({bool? interject}) {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    // 生成中：未显式选择时按设置的默认行为（排队 / 插话）
    final doInterject = interject ?? (ai.isStreaming && ai.busySendMode == 'interject');
    _inputCtrl.clear();
    ai.send(text, interject: doInterject);
    if (!ai.isStreaming) {
      // 等待 controller 进入 streaming 状态后再滚动
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _openHistory() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _HistoryDialog(ai: ai),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    final accent = Color(ai.accentColor);
    return Container(
      decoration: BoxDecoration(
        color: p.sideBarBg,
        border: Border(left: BorderSide(color: p.sideBarBorder)),
      ),
      child: AnimatedBuilder(
        animation: ai,
        builder: (context, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(p, accent),
              if (!ai.isConfigured) _buildConfigBanner(p, accent),
              if (ai.lastError != null) _buildErrorBanner(p),
              Expanded(child: _buildMessages(p, accent)),
              _buildComposer(p, accent),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(VSCodePalette p, Color accent) {
    final provider = ai.activeProvider;
    final model = ai.activeModelName;
    final title = provider == null
        ? '未配置提供商'
        : (model.isEmpty ? provider.name : '${provider.name} · $model');
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: p.sideBarBg,
        border: Border(bottom: BorderSide(color: alphaColor(p.sideBarFg, 0.08))),
      ),
      child: Row(
        children: [
          DztMark(size: 18),
          const SizedBox(width: 7),
          Text(
            'DZT AI',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: p.sideBarFg,
            ),
          ),
          if (ai.isStreaming) ...[
            const SizedBox(width: 7),
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFF3FB950),
                shape: BoxShape.circle,
              ),
            ),
          ],
          const SizedBox(width: 8),
          Expanded(
            child: PopupMenuButton<String>(
              tooltip: '切换提供商 / 模型',
              position: PopupMenuPosition.under,
              padding: EdgeInsets.zero,
              color: p.menuBg,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
                side: BorderSide(color: p.widgetBorder),
              ),
              onSelected: (value) {
                if (value == '__settings') {
                  widget.onOpenSettings();
                } else if (value.startsWith('__prov:')) {
                  final pid = value.substring('__prov:'.length);
                  for (final pr in ai.providers) {
                    if (pr.id == pid) {
                      ai.setActiveSelection(pr.id, pr.model);
                      break;
                    }
                  }
                } else {
                  ai.setActiveSelection(ai.activeProviderId, value);
                }
              },
              itemBuilder: (ctx) {
                final items = <PopupMenuEntry<String>>[];
                final cur = ai.activeProvider;
                final models = cur?.switchableModels ?? const <String>[];
                // 当前提供商的多模型列表
                for (final m in models) {
                  items.add(PopupMenuItem<String>(
                    value: m,
                    height: 32,
                    child: SizedBox(
                      width: 250,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              m,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: p.menuFg,
                                fontWeight: m == ai.activeModelName.trim()
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                          if (m == ai.activeModelName.trim())
                            Icon(Icons.check, size: 14, color: accent),
                        ],
                      ),
                    ),
                  ));
                }
                if (cur != null && models.isEmpty) {
                  items.add(PopupMenuItem<String>(
                    enabled: false,
                    height: 32,
                    child: Text('（未设置模型，请在设置中配置）',
                        style: TextStyle(fontSize: 12, color: alphaColor(p.menuFg, 0.5))),
                  ));
                }
                // 其他提供商
                final others = ai.providers.where((e) => e.id != ai.activeProviderId).toList();
                if (others.isNotEmpty) {
                  items.add(PopupMenuItem<String>(
                    enabled: false,
                    height: 8,
                    padding: EdgeInsets.zero,
                    child: Divider(height: 1, color: alphaColor(p.menuFg, 0.12)),
                  ));
                  for (final pr in others) {
                    items.add(PopupMenuItem<String>(
                      value: '__prov:${pr.id}',
                      height: 32,
                      child: SizedBox(
                        width: 250,
                        child: Row(
                          children: [
                            Icon(Icons.dns_outlined, size: 13, color: alphaColor(p.menuFg, 0.55)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${pr.name} · ${pr.model.isEmpty ? '未设置模型' : pr.model}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: alphaColor(p.menuFg, 0.8)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ));
                  }
                }
                items.add(PopupMenuItem<String>(
                  enabled: false,
                  height: 8,
                  padding: EdgeInsets.zero,
                  child: Divider(height: 1, color: alphaColor(p.menuFg, 0.12)),
                ));
                items.add(PopupMenuItem<String>(
                  value: '__settings',
                  height: 32,
                  child: Text(
                    '管理提供商与模型…',
                    style: TextStyle(fontSize: 12, color: p.link),
                  ),
                ));
                return items;
              },
              child: Container(
                height: 26,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: alphaColor(p.sideBarFg, 0.06),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: alphaColor(p.sideBarFg, 0.8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(Icons.expand_more, size: 14, color: alphaColor(p.sideBarFg, 0.6)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          VscodeIconButton(
            icon: Icons.add_comment_outlined,
            tooltip: ai.isStreaming ? '生成中，暂不能新建会话' : '新建对话',
            iconSize: 17,
            color: ai.isStreaming
                ? alphaColor(p.sideBarFg, 0.3)
                : alphaColor(p.sideBarFg, 0.82),
            hoverBg: panelHover(p),
            onTap: ai.isStreaming
                ? null
                : () {
                    ai.newConversation();
                    _inputCtrl.clear();
                  },
          ),
          VscodeIconButton(
            icon: Icons.history,
            tooltip: '本地对话历史',
            iconSize: 17,
            color: alphaColor(p.sideBarFg, 0.82),
            hoverBg: panelHover(p),
            onTap: _openHistory,
          ),
          VscodeIconButton(
            icon: Icons.tune,
            tooltip: 'AI 设置',
            iconSize: 17,
            color: alphaColor(p.sideBarFg, 0.82),
            hoverBg: panelHover(p),
            onTap: widget.onOpenSettings,
          ),
          VscodeIconButton(
            icon: Icons.last_page,
            tooltip: '收起 AI 面板 (Ctrl+Shift+A)',
            iconSize: 17,
            color: alphaColor(p.sideBarFg, 0.6),
            hoverBg: panelHover(p),
            onTap: widget.onCollapse,
          ),
        ],
      ),
    );
  }

  Widget _buildConfigBanner(VSCodePalette p, Color accent) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 4),
      padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
      decoration: BoxDecoration(
        color: alphaColor(accent, 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: alphaColor(accent, 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, size: 16, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '尚未配置 AI 提供商。设置接口地址、密钥与模型后即可开始对话。',
              style: TextStyle(fontSize: 12, height: 1.4, color: p.sideBarFg),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: widget.onOpenSettings,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                '去设置',
                style: TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(VSCodePalette p) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF3A1D1D) : const Color(0xFFFFF0EF),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: p.isDark ? const Color(0xFF7A2E2E) : const Color(0xFFF0B7B0),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.error_outline, size: 15,
                color: p.isDark ? const Color(0xFFF48771) : const Color(0xFFC72E29)),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              ai.lastError!,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: p.isDark ? const Color(0xFFF2B8B5) : const Color(0xFF8E1F1A),
              ),
            ),
          ),
          VscodeIconButton(
            icon: Icons.close,
            iconSize: 13,
            color: p.isDark ? const Color(0xFFF2B8B5) : const Color(0xFF8E1F1A),
            padding: const EdgeInsets.all(3),
            onTap: ai.clearError,
          ),
        ],
      ),
    );
  }

  Widget _buildMessages(VSCodePalette p, Color accent) {
    final children = <Widget>[];
    final inTurn = ai.turnStartedAt != null && ai.turnFinishedAt == null;
    if (ai.messages.isEmpty &&
        !ai.isWorking &&
        !inTurn &&
        ai.queuedTexts.isEmpty) {
      children.add(_buildWelcome(p, accent));
    } else {
      for (final m in ai.messages) {
        if (m.role == 'system' || m.internal) continue;
        if (m.role == 'user') {
          if (m.content.startsWith(kCommandResultTag)) {
            children.add(_CommandRunTile(
              palette: p,
              accent: accent,
              text: m.content,
            ));
          } else {
            children.add(_UserBubble(palette: p, accent: accent, text: m.content));
          }
        } else {
          children.add(_AssistantMessage(
            palette: p,
            accent: accent,
            text: m.content,
            isError: m.error,
            streaming: false,
            onApplyCode: widget.onApplyCode,
            onApplyPipeline: (json) {
              if (!ai.applyPipelineFromText(json)) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(content: Text('管线 JSON 解析失败')),
                );
              }
            },
            onRunCommand:
                ai.toolPermission == kToolNone ? null : _runAiCommand,
          ));
        }
      }
      // 排队中的用户消息
      for (final q in ai.queuedTexts) {
        children.add(_QueuedBubble(palette: p, accent: accent, text: q));
      }
      // 正在流式生成的正文（尚未吐字时由 _TurnStatus 展示思考动画）
      if (ai.isStreaming && ai.streamText.isNotEmpty) {
        children.add(_AssistantMessage(
          palette: p,
          accent: accent,
          text: ai.streamText,
          streaming: true,
          onApplyCode: widget.onApplyCode,
          onApplyPipeline: (_) {},
        ));
      }
      // 思考 / 执行状态头：动画思考点、已处理耗时、后台命令状态
      if (inTurn || ai.runningCommands > 0) {
        children.add(_TurnStatus(
          palette: p,
          accent: accent,
          ai: ai,
          showAvatar: ai.isStreaming &&
              ai.streamText.isEmpty &&
              ai.runningCommands == 0,
        ));
      }
    }
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(11, 10, 11, 18),
      children: children,
    );
  }

  /// 「按需请求」下用户点击命令块的「执行」：执行并把结果回灌给 AI 继续。
  Future<void> _runAiCommand(String cmd) async {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text('正在执行命令：$cmd'),
        duration: const Duration(seconds: 2),
      ),
    );
    final result = await ai.runLocalCommand(cmd);
    if (!mounted) return;
    await ai.continueFromCommandResult(result);
  }

  Widget _buildWelcome(VSCodePalette p, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 26),
        Center(child: DztMark(size: 46)),
        const SizedBox(height: 14),
        Text(
          'DZT AI 编程助手',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: p.sideBarFg,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '以 AI 为核心的本地编程工作台\n本地无限上下文 · 实时流式 · 队列不中断',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            height: 1.6,
            color: alphaColor(p.sideBarFg, 0.55),
          ),
        ),
        const SizedBox(height: 22),
        _QuickAction(
          palette: p,
          accent: accent,
          icon: Icons.auto_awesome,
          title: '为 3D 预览编写管线',
          subtitle: '让 AI 生成/修改 VRM 预览管线 JSON',
          onTap: widget.onAskPreview,
        ),
        _QuickAction(
          palette: p,
          accent: accent,
          icon: Icons.code,
          title: '解释当前编辑器代码',
          subtitle: '分析逻辑并给出改进建议',
          onTap: () =>
              ai.send('请解释当前编辑器中的代码，指出关键逻辑与可改进之处。'),
        ),
        _QuickAction(
          palette: p,
          accent: accent,
          icon: Icons.bolt,
          title: '帮我补全代码',
          subtitle: '在光标处调用 AI 补全',
          onTap: widget.onCompleteCode,
        ),
        _QuickAction(
          palette: p,
          accent: accent,
          icon: Icons.view_in_ar_outlined,
          title: '生成旋转机器人预览',
          subtitle: '输出可直接应用到 3D 预览的管线',
          onTap: () => ai.send(
            '请输出一个 3D 预览管线 JSON：使用内置机器人模型 builtin:robot，autoRotate 为 true，speed 为 30，只返回 JSON 代码块。',
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.save_outlined, size: 12, color: alphaColor(p.sideBarFg, 0.4)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '上下文实时写入本地 ${ai.store.root.path}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: alphaColor(p.sideBarFg, 0.4)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildComposer(VSCodePalette p, Color accent) {
    return Container(
      decoration: BoxDecoration(
        color: p.editorBg,
        border: Border(top: BorderSide(color: alphaColor(p.sideBarFg, 0.09))),
      ),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.storage_outlined, size: 12, color: alphaColor(p.sideBarFg, 0.45)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '本地上下文 ${ai.messages.length} 条 · 不压缩 · 按时间全量读取',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: alphaColor(p.sideBarFg, 0.45)),
                ),
              ),
              if (ai.isStreaming)
                Text(
                  ai.queuedTexts.isEmpty
                      ? '生成中…'
                      : '生成中 · 队列 ${ai.queuedTexts.length}',
                  style: TextStyle(fontSize: 10.5, color: accent),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: p.inputBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: p.inputBorder),
            ),
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.enter &&
                    !HardwareKeyboard.instance.isShiftPressed) {
                  _sendCurrent();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: _inputCtrl,
                focusNode: _inputFocus,
                minLines: 1,
                maxLines: 5,
                style: TextStyle(fontSize: 13, height: 1.4, color: p.editorFg),
                cursorColor: accent,
                cursorWidth: 1.4,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: ai.isStreaming
                      ? (ai.busySendMode == 'interject'
                          ? '生成中：Enter 直接插话 / Shift+Enter 换行'
                          : '生成中：Enter 排队发送 / Shift+Enter 换行')
                      : '向 DZT AI 发送指令…（Enter 发送 / Shift+Enter 换行）',
                  hintStyle: TextStyle(fontSize: 12, color: p.inputPlaceholder),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Text(
                '完全服从指令模式',
                style: TextStyle(fontSize: 10.5, color: alphaColor(p.sideBarFg, 0.4)),
              ),
              const SizedBox(width: 8),
              Icon(
                ai.toolPermission == kToolFull
                    ? Icons.verified_user_outlined
                    : ai.toolPermission == kToolNone
                        ? Icons.block_outlined
                        : Icons.touch_app_outlined,
                size: 11,
                color: alphaColor(p.sideBarFg, 0.4),
              ),
              const SizedBox(width: 2),
              Text(
                ai.toolPermission == kToolFull
                    ? '本地执行：完全访问'
                    : ai.toolPermission == kToolNone
                        ? '本地执行：不可访问'
                        : '本地执行：按需请求',
                style: TextStyle(fontSize: 10.5, color: alphaColor(p.sideBarFg, 0.4)),
              ),
              const Spacer(),
              if (ai.isStreaming) ...[
                Tooltip(
                  message: '停止当前生成',
                  child: GestureDetector(
                    onTap: ai.stop,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: alphaColor(
                          p.isDark ? const Color(0xFFE53935) : const Color(0xFFC72E29),
                          p.isDark ? 0.18 : 0.10,
                        ),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: p.isDark ? const Color(0xFFE53935) : const Color(0xFFC72E29),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(Icons.stop, size: 16,
                          color: p.isDark ? const Color(0xFFF48771) : const Color(0xFFC72E29)),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Tooltip(
                  message: '直接插话：打断当前生成并立即发送（已生成内容会保留，排队消息不受影响）',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => _sendCurrent(interject: true),
                      child: Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: alphaColor(
                            p.isDark ? const Color(0xFFD7BA7E) : const Color(0xFF9A6700),
                            p.isDark ? 0.14 : 0.10,
                          ),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: alphaColor(
                              p.isDark ? const Color(0xFFD7BA7E) : const Color(0xFF9A6700),
                              p.isDark ? 0.65 : 0.55,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.bolt, size: 15,
                                color: p.isDark ? const Color(0xFFD7BA7E) : const Color(0xFF9A6700)),
                            const SizedBox(width: 4),
                            Text(
                              '插话发送',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: p.isDark ? const Color(0xFFD7BA7E) : const Color(0xFF9A6700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
              ],
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: _sendCurrent,
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          ai.isStreaming ? Icons.queue : Icons.send,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          ai.isStreaming ? '排队发送' : '发送',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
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

class _QuickAction extends StatefulWidget {
  final VSCodePalette palette;
  final Color accent;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickAction({
    required this.palette,
    required this.accent,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<_QuickAction> createState() => _QuickActionState();
}

class _QuickActionState extends State<_QuickAction> {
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
          margin: const EdgeInsets.only(bottom: 7),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: _hover
                ? alphaColor(widget.accent, 0.14)
                : alphaColor(p.sideBarFg, 0.04),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: _hover
                  ? alphaColor(widget.accent, 0.5)
                  : alphaColor(p.sideBarFg, 0.1),
            ),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 16, color: widget.accent),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: p.sideBarFg,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      widget.subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: alphaColor(p.sideBarFg, 0.5),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 15, color: alphaColor(p.sideBarFg, 0.35)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 命令摘要（单行显示，过长截断）。
String summarizeCommand(String cmd) {
  final s = cmd.replaceAll('\r', ' ').replaceAll('\n', ' ').trim();
  return s.length > 48 ? '${s.substring(0, 48)}…' : s;
}

/// 从「退出码: 0  耗时: 128ms」提取紧凑状态文案。
String compactCommandMeta(String meta) {
  final code = RegExp(r'退出码:\s*(-?\d+)').firstMatch(meta)?.group(1) ?? '';
  final ms = RegExp(r'耗时:\s*(\d+)ms').firstMatch(meta)?.group(1) ?? '';
  if (code.isEmpty) return meta;
  return ms.isEmpty ? '退出码 $code' : '$code · ${ms}ms';
}

/// 格式化任务已处理时长。
String formatElapsedSeconds(int seconds) {
  if (seconds < 60) return '${seconds}s';
  final m = seconds ~/ 60;
  final r = seconds % 60;
  return r == 0 ? '${m}m' : '${m}m ${r.toString().padLeft(2, '0')}s';
}

/// 单行命令工具条：默认只占一行，点击展开完整命令与输出。
class _CommandRunTile extends StatefulWidget {
  final VSCodePalette palette;
  final Color accent;
  final String text;

  const _CommandRunTile({
    required this.palette,
    required this.accent,
    required this.text,
  });

  @override
  State<_CommandRunTile> createState() => _CommandRunTileState();
}

class _CommandRunTileState extends State<_CommandRunTile> {
  bool _expanded = false;
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final lines = widget.text.replaceAll('\r\n', '\n').split('\n');
    var command = '';
    var meta = '';
    final body = StringBuffer();
    for (final l in lines) {
      if (l.startsWith('\$ ')) {
        command = l.substring(2);
      } else if (l.startsWith('退出码:')) {
        meta = l;
      } else if (l == kCommandResultTag ||
          l.trim().isEmpty ||
          l.startsWith('--- ')) {
        continue;
      } else {
        body.writeln(l);
      }
    }
    final fullBody = body.toString().trim();
    final bodyLines = fullBody.isEmpty ? const <String>[] : fullBody.split('\n');
    final ok = meta.contains('退出码: 0');
    final okColor = p.isDark ? const Color(0xFF3FB950) : const Color(0xFF16825D);
    final failColor = p.isDark ? const Color(0xFFF48771) : const Color(0xFFC72E29);
    final statusColor = ok ? okColor : failColor;
    final mono = TextStyle(
      fontFamily: 'Consolas',
      fontFamilyFallback: const ['JetBrains Mono', 'DejaVu Sans Mono', 'monospace'],
      fontSize: 11.5,
      height: 1.45,
      color: p.editorFg,
    );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 7, top: 2),
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF161B22) : const Color(0xFFF6F8FA),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
            color: alphaColor(statusColor, p.isDark ? 0.28 : 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  Icon(ok ? Icons.check_circle_outline : Icons.error_outline,
                      size: 14, color: statusColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '执行命令：${summarizeCommand(command)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: p.editorFg),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    compactCommandMeta(meta),
                    style: TextStyle(
                        fontSize: 10, color: alphaColor(p.editorFg, 0.48)),
                  ),
                  if (bodyLines.isNotEmpty) ...[
                    const SizedBox(width: 5),
                    Text('${bodyLines.length} 行',
                        style: TextStyle(
                            fontSize: 10, color: alphaColor(p.editorFg, 0.38))),
                  ],
                  const SizedBox(width: 3),
                  Icon(_expanded ? Icons.expand_less : Icons.expand_more,
                      size: 14, color: alphaColor(p.editorFg, 0.55)),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            Divider(height: 1, color: alphaColor(p.sideBarFg, 0.10)),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 7, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: SelectableText('\$ $command', style: mono)),
                      const SizedBox(width: 6),
                      _TinyAction(
                        palette: p,
                        icon: _copied ? Icons.check : Icons.copy_rounded,
                        label: _copied ? '已复制' : '复制',
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: widget.text));
                          setState(() => _copied = true);
                        },
                      ),
                    ],
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(meta,
                        style: TextStyle(
                            fontSize: 10.5,
                            color: alphaColor(p.editorFg, 0.55))),
                  ],
                  if (fullBody.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: SingleChildScrollView(
                        child: SelectableText(fullBody, style: mono),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 思考时的三连跳动圆点动画。
class _ThinkingDots extends StatelessWidget {
  final AnimationController ctrl;
  final VSCodePalette palette;
  final Color accent;
  final String label;

  const _ThinkingDots({
    required this.ctrl,
    required this.palette,
    required this.accent,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                  fontSize: 11.5, color: alphaColor(palette.editorFg, 0.72)),
            ),
            const SizedBox(width: 5),
            for (var i = 0; i < 3; i++) ...[
              Builder(builder: (_) {
                final phase = (ctrl.value - i / 3) % 1.0;
                final wave = 0.5 - 0.5 * math.cos(phase * math.pi * 2);
                return Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  transform: Matrix4.translationValues(0, -2.5 * wave, 0),
                  decoration: BoxDecoration(
                    color: alphaColor(accent, 0.25 + 0.75 * wave),
                    shape: BoxShape.circle,
                  ),
                );
              }),
            ],
          ],
        );
      },
    );
  }
}

/// 流式输出末尾的呼吸闪烁光标。
class _BlinkingCaret extends StatefulWidget {
  final Color accent;
  const _BlinkingCaret({required this.accent});

  @override
  State<_BlinkingCaret> createState() => _BlinkingCaretState();
}

class _BlinkingCaretState extends State<_BlinkingCaret>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _curve = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, _) => Opacity(
        opacity: 0.18 + 0.82 * _curve.value,
        child: Container(
          width: 7,
          height: 13,
          decoration: BoxDecoration(
            color: widget.accent,
            borderRadius: BorderRadius.circular(1),
          ),
        ),
      ),
    );
  }
}

/// 一轮任务的进行中状态：已处理耗时、思考动画、命令与后台任务数。
class _TurnStatus extends StatefulWidget {
  final VSCodePalette palette;
  final Color accent;
  final AiController ai;
  final bool showAvatar;

  const _TurnStatus({
    required this.palette,
    required this.accent,
    required this.ai,
    required this.showAvatar,
  });

  @override
  State<_TurnStatus> createState() => _TurnStatusState();
}

class _TurnStatusState extends State<_TurnStatus>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  Timer? _tick;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    // 必须在 initState 中创建：否则组件挂载后立即移除时，dispose 访问
    // late final 会延迟创建 ticker，触发 "deactivated widget's ancestor" 异常。
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _refreshElapsed());
    _refreshElapsed();
  }

  @override
  void didUpdateWidget(covariant _TurnStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ai.turnStartedAt != widget.ai.turnStartedAt) {
      _seconds = 0;
      _refreshElapsed();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _refreshElapsed() {
    final start = widget.ai.turnStartedAt;
    if (start == null) return;
    final s = DateTime.now().difference(start).inSeconds;
    if (s != _seconds && mounted) setState(() => _seconds = s);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final ai = widget.ai;
    final running = ai.runningCommands;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10, top: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF161B22) : const Color(0xFFF6F8FA),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: alphaColor(p.sideBarFg, 0.11)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (widget.showAvatar) ...[
            DztMark(size: 16),
            const SizedBox(width: 7),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (widget.showAvatar) ...[
                      Text(
                        'DZT AI',
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: p.sideBarFg),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      '已处理 ${formatElapsedSeconds(_seconds)}',
                      style: TextStyle(
                          fontSize: 10.5, color: alphaColor(p.sideBarFg, 0.5)),
                    ),
                    if (ai.queuedTexts.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Text(
                        '· 队列 ${ai.queuedTexts.length}',
                        style: TextStyle(
                            fontSize: 10.5,
                            color: alphaColor(p.sideBarFg, 0.45)),
                      ),
                    ],
                    const Spacer(),
                    if (running > 0)
                      SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.6,
                          valueColor: AlwaysStoppedAnimation(widget.accent),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                if (running > 0) ...[
                  Row(
                    children: [
                      Icon(Icons.terminal, size: 13, color: widget.accent),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '执行命令：${summarizeCommand(ai.activeCommand ?? '')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: p.editorFg),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(Icons.timelapse, size: 12, color: widget.accent),
                      const SizedBox(width: 5),
                      Text(
                        '$running 个后台任务运行中',
                        style: TextStyle(fontSize: 10.5, color: widget.accent),
                      ),
                    ],
                  ),
                ] else
                  _ThinkingDots(
                    ctrl: _ctrl,
                    palette: p,
                    accent: widget.accent,
                    label: ai.streamText.isEmpty ? '正在思考' : '正在生成回复',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  final VSCodePalette palette;
  final Color accent;
  final String text;
  final bool queued;

  const _UserBubble({
    required this.palette,
    required this.accent,
    required this.text,
    this.queued = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 310),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10, top: 2),
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
          decoration: BoxDecoration(
            color: alphaColor(accent, queued ? 0.10 : 0.22),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(9),
              topRight: Radius.circular(9),
              bottomLeft: Radius.circular(9),
              bottomRight: Radius.circular(3),
            ),
            border: Border.all(
              color: alphaColor(accent, queued ? 0.3 : 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (queued)
                Text(
                  '排队中 · 当前回复结束后发送',
                  style: TextStyle(
                    fontSize: 10,
                    color: alphaColor(p.editorFg, 0.55),
                  ),
                ),
              if (queued) const SizedBox(height: 3),
              SelectableText(
                text,
                style: TextStyle(fontSize: 13, height: 1.45, color: p.editorFg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QueuedBubble extends StatelessWidget {
  final VSCodePalette palette;
  final Color accent;
  final String text;
  const _QueuedBubble({required this.palette, required this.accent, required this.text});

  @override
  Widget build(BuildContext context) {
    return _UserBubble(palette: palette, accent: accent, text: text, queued: true);
  }
}

class _CodeBlockData {
  final String language;
  final String code;
  const _CodeBlockData(this.language, this.code);
}

class _AssistantMessage extends StatelessWidget {
  final VSCodePalette palette;
  final Color accent;
  final String text;
  final bool streaming;
  final bool isError;
  final void Function(String code, String language) onApplyCode;
  final ValueChanged<String> onApplyPipeline;
  final Future<void> Function(String cmd)? onRunCommand;

  const _AssistantMessage({
    required this.palette,
    required this.accent,
    required this.text,
    required this.streaming,
    required this.onApplyCode,
    required this.onApplyPipeline,
    this.isError = false,
    this.onRunCommand,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: DztMark(size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isError)
                  Text(
                    text,
                    style: TextStyle(
                      color: p.isDark ? const Color(0xFFF48771) : const Color(0xFFC72E29),
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  )
                else
                  _AssistantContent(
                    palette: p,
                    accent: accent,
                    text: text,
                    streaming: streaming,
                    onApplyCode: onApplyCode,
                    onApplyPipeline: onApplyPipeline,
                    onRunCommand: streaming ? null : onRunCommand,
                  ),
                if (!streaming)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Text(
                          streaming ? '生成中' : 'DZT AI',
                          style: TextStyle(
                            fontSize: 10,
                            color: alphaColor(p.sideBarFg, 0.35),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (!isError)
                          _TinyAction(
                            palette: p,
                            icon: Icons.copy_rounded,
                            label: '复制',
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: text));
                              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                const SnackBar(
                                  content: Text('已复制回复内容'),
                                  duration: Duration(seconds: 1),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 将 AI 回复按 ``` 代码块拆分为文本与代码块，并渲染操作按钮。
class _AssistantContent extends StatelessWidget {
  final VSCodePalette palette;
  final Color accent;
  final String text;
  final bool streaming;
  final void Function(String code, String language) onApplyCode;
  final ValueChanged<String> onApplyPipeline;
  final Future<void> Function(String cmd)? onRunCommand;

  const _AssistantContent({
    required this.palette,
    required this.accent,
    required this.text,
    required this.streaming,
    required this.onApplyCode,
    required this.onApplyPipeline,
    this.onRunCommand,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final blocks = <Object>[]; // String | _CodeBlockData
    final pattern = RegExp(r'```([^\n`]*)\n?([\s\S]*?)```');
    var last = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.start > last) {
        final seg = text.substring(last, m.start).trim();
        if (seg.isNotEmpty) blocks.add(seg);
      }
      blocks.add(_CodeBlockData(
        (m.group(1) ?? '').trim().toLowerCase(),
        (m.group(2) ?? '').replaceFirst(RegExp(r'\n$'), ''),
      ));
      last = m.end;
    }
    if (last < text.length) {
      final tail = text.substring(last).trim();
      if (tail.isNotEmpty) blocks.add(tail);
    }
    if (blocks.isEmpty && text.trim().isNotEmpty) blocks.add(text.trim());

    final children = <Widget>[];
    for (final b in blocks) {
      if (b is String) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: MarkdownView(text: b, palette: p),
        ));
      } else if (b is _CodeBlockData) {
        PreviewPipeline? parsed;
        try {
          parsed = PreviewPipeline.tryParse(b.code);
        } catch (_) {
          parsed = null;
        }
        children.add(_CodeBlock(
          palette: p,
          accent: accent,
          data: b,
          streaming: streaming,
          pipeline: parsed,
          onApplyCode: onApplyCode,
          onApplyPipeline: onApplyPipeline,
          onRunCommand: streaming ? null : onRunCommand,
        ));
      }
    }
    if (streaming) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _BlinkingCaret(accent: accent),
          ],
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}

class _TinyAction extends StatefulWidget {
  final VSCodePalette palette;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _TinyAction({
    required this.palette,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  State<_TinyAction> createState() => _TinyActionState();
}

class _TinyActionState extends State<_TinyAction> {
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
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: _hover ? alphaColor(p.sideBarFg, 0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(3),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 12, color: alphaColor(p.sideBarFg, 0.55)),
              const SizedBox(width: 3),
              Text(
                widget.label,
                style: TextStyle(fontSize: 10.5, color: alphaColor(p.sideBarFg, 0.55)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CodeBlock extends StatefulWidget {
  final VSCodePalette palette;
  final Color accent;
  final _CodeBlockData data;
  final bool streaming;
  final PreviewPipeline? pipeline;
  final void Function(String code, String language) onApplyCode;
  final ValueChanged<String> onApplyPipeline;
  final Future<void> Function(String cmd)? onRunCommand;

  const _CodeBlock({
    required this.palette,
    required this.accent,
    required this.data,
    required this.streaming,
    required this.pipeline,
    required this.onApplyCode,
    required this.onApplyPipeline,
    this.onRunCommand,
  });

  @override
  State<_CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<_CodeBlock> {
  bool _copied = false;
  bool _running = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final d = widget.data;
    final langLabel = d.language.isEmpty ? 'code' : d.language;
    final runnable = widget.onRunCommand != null &&
        !widget.streaming &&
        !_running &&
        isRunnableLanguage(d.language) &&
        d.code.trim().length <= 3000;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 2, bottom: 8),
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF12161C) : const Color(0xFFF6F8FA),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: _running
              ? alphaColor(p.link, 0.7)
              : alphaColor(p.sideBarFg, 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 27,
            padding: const EdgeInsets.only(left: 9, right: 4),
            decoration: BoxDecoration(
              color: alphaColor(p.sideBarFg, 0.06),
              border: Border(
                bottom: BorderSide(color: alphaColor(p.sideBarFg, 0.1)),
              ),
            ),
            child: Row(
              children: [
                Text(
                  langLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: alphaColor(p.sideBarFg, 0.55),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                if (runnable) ...[
                  _TinyAction(
                    palette: p,
                    icon: _running ? Icons.hourglass_top : Icons.play_arrow_rounded,
                    label: _running ? '执行中…' : '执行',
                    onTap: () async {
                      setState(() => _running = true);
                      try {
                        await widget.onRunCommand!.call(d.code.trim());
                      } finally {
                        if (mounted) setState(() => _running = false);
                      }
                    },
                  ),
                  const SizedBox(width: 2),
                ],
                if (!widget.streaming) ...[
                  _TinyAction(
                    palette: p,
                    icon: _copied ? Icons.check : Icons.copy_rounded,
                    label: _copied ? '已复制' : '复制',
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: d.code));
                      setState(() => _copied = true);
                      Future.delayed(const Duration(milliseconds: 1500), () {
                        if (mounted) setState(() => _copied = false);
                      });
                    },
                  ),
                  if (widget.pipeline != null) ...[
                    const SizedBox(width: 2),
                    _TinyAction(
                      palette: p,
                      icon: Icons.view_in_ar_outlined,
                      label: '应用到管线',
                      onTap: () => widget.onApplyPipeline(d.code),
                    ),
                  ],
                  const SizedBox(width: 2),
                  _TinyAction(
                    palette: p,
                    icon: Icons.edit_note,
                    label: '应用到编辑器',
                    onTap: () => widget.onApplyCode(d.code, d.language),
                  ),
                ],
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
            child: SelectableText(
              d.code,
              style: TextStyle(
                fontFamily: 'Consolas',
                fontFamilyFallback: const ['JetBrains Mono', 'DejaVu Sans Mono', 'monospace'],
                fontSize: 11.5,
                height: 1.5,
                color: p.isDark ? const Color(0xFFD4D4D4) : const Color(0xFF1F2328),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryDialog extends StatefulWidget {
  final AiController ai;
  const _HistoryDialog({required this.ai});

  @override
  State<_HistoryDialog> createState() => _HistoryDialogState();
}

class _HistoryDialogState extends State<_HistoryDialog> {
  @override
  void initState() {
    super.initState();
    widget.ai.refreshConversations();
  }

  @override
  Widget build(BuildContext context) {
    final p = VSCodePalette.of(context);
    final ai = widget.ai;
    return Dialog(
      backgroundColor: p.menuBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: p.widgetBorder),
      ),
      child: Container(
        width: 520,
        height: 460,
        padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.history, size: 18, color: p.link),
                const SizedBox(width: 8),
                Text(
                  '本地对话历史',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.editorFg,
                  ),
                ),
                const Spacer(),
                VscodeIconButton(
                  icon: Icons.close,
                  iconSize: 18,
                  color: alphaColor(p.editorFg, 0.7),
                  hoverBg: panelHover(p),
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '所有对话均以追加式 JSONL 保存在本地，不压缩、不限长度。',
              style: TextStyle(fontSize: 11.5, color: alphaColor(p.editorFg, 0.5)),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: AnimatedBuilder(
                animation: ai,
                builder: (context, _) {
                  final list = ai.conversations;
                  if (list.isEmpty) {
                    return Center(
                      child: Text(
                        '暂无历史对话',
                        style: TextStyle(fontSize: 13, color: alphaColor(p.editorFg, 0.45)),
                      ),
                    );
                  }
                  return ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final c = list[i];
                      final active = c.id == ai.conversationId;
                      String time = '';
                      try {
                        time =
                            '${c.updatedAt.month}/${c.updatedAt.day} ${c.updatedAt.hour.toString().padLeft(2, '0')}:${c.updatedAt.minute.toString().padLeft(2, '0')}';
                      } catch (_) {}
                      return Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: active ? alphaColor(p.link, 0.16) : Colors.transparent,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: ai.isStreaming
                                    ? null
                                    : () {
                                        ai.loadConversation(c.id);
                                        Navigator.pop(context);
                                      },
                                borderRadius: BorderRadius.circular(5),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.chat_bubble_outline,
                                        size: 14,
                                        color: active ? p.link : alphaColor(p.editorFg, 0.45),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              c.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                                                color: p.editorFg,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${c.messageCount} 条消息 · $time',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: alphaColor(p.editorFg, 0.45),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            VscodeIconButton(
                              icon: Icons.delete_outline,
                              tooltip: '删除对话',
                              iconSize: 15,
                              color: alphaColor(p.editorFg, 0.55),
                              hoverBg: panelHover(p),
                              onTap: () => ai.deleteConversation(c.id),
                            ),
                            const SizedBox(width: 4),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color panelHover(VSCodePalette p) =>
    p.isDark ? alphaColor(Colors.white, 0.08) : alphaColor(Colors.black, 0.06);
