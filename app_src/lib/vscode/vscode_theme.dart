import 'package:flutter/material.dart';

/// 将颜色按 0~1 的比例调整透明度（兼容各 Flutter 版本）。
Color alphaColor(Color c, double opacity) =>
    c.withAlpha((opacity.clamp(0.0, 1.0) * 255).round());

/// VS Code 风格配色（Dark+ / Light+）。
class VSCodePalette {
  final bool isDark;

  // 标题栏 / 菜单
  final Color titleBarBg;
  final Color titleBarFg;
  final Color titleBarBorder;
  final Color menuBg;
  final Color menuFg;
  final Color menuHoverBg;
  final Color menuBorder;
  final Color menuShadow;

  // 活动栏
  final Color activityBarBg;
  final Color activityBarFg;
  final Color activityBarInactiveFg;
  final Color activityBarActiveBorder;

  // 侧边栏
  final Color sideBarBg;
  final Color sideBarFg;
  final Color sideBarTitleFg;
  final Color sideBarBorder;
  final Color sectionHeaderFg;

  // 编辑器
  final Color editorBg;
  final Color editorFg;
  final Color editorLineHighlight;
  final Color lineNumberFg;
  final Color lineNumberActiveFg;
  final Color gutterBorder;

  // 标签页 / 面包屑
  final Color tabBarBg;
  final Color tabActiveBg;
  final Color tabInactiveBg;
  final Color tabActiveFg;
  final Color tabInactiveFg;
  final Color tabActiveTopBorder;
  final Color tabBorder;
  final Color tabHoverBg;
  final Color breadcrumbBg;
  final Color breadcrumbFg;

  // 底部面板
  final Color panelBg;
  final Color panelBorder;
  final Color panelTabActiveFg;
  final Color panelTabInactiveFg;
  final Color panelTabActiveBorder;
  final Color panelTabHoverBg;

  // 状态栏
  final Color statusBarBg;
  final Color statusBarFg;
  final Color statusBarHoverBg;
  final Color statusBarBorder;

  // 列表
  final Color listHoverBg;
  final Color listActiveBg;
  final Color listActiveFg;
  final Color listInactiveFg;

  // 输入框 / 按钮
  final Color inputBg;
  final Color inputBorder;
  final Color inputFg;
  final Color inputPlaceholder;
  final Color buttonBg;
  final Color buttonHoverBg;
  final Color buttonFg;
  final Color badgeBg;
  final Color badgeFg;
  final Color focusBorder;
  final Color link;
  final Color scrollbar;
  final Color widgetBorder;
  final Color notificationBg;

  // 终端
  final Color terminalFg;
  final Color terminalPrompt;
  final Color terminalCursor;

  // 语法高亮
  final Color synKeyword;
  final Color synString;
  final Color synNumber;
  final Color synComment;
  final Color synType;
  final Color synFunction;
  final Color synVariable;
  final Color synConstant;
  final Color synPunctuation;
  final Color synTag;
  final Color synAttribute;

  const VSCodePalette({
    required this.isDark,
    required this.titleBarBg,
    required this.titleBarFg,
    required this.titleBarBorder,
    required this.menuBg,
    required this.menuFg,
    required this.menuHoverBg,
    required this.menuBorder,
    required this.menuShadow,
    required this.activityBarBg,
    required this.activityBarFg,
    required this.activityBarInactiveFg,
    required this.activityBarActiveBorder,
    required this.sideBarBg,
    required this.sideBarFg,
    required this.sideBarTitleFg,
    required this.sideBarBorder,
    required this.sectionHeaderFg,
    required this.editorBg,
    required this.editorFg,
    required this.editorLineHighlight,
    required this.lineNumberFg,
    required this.lineNumberActiveFg,
    required this.gutterBorder,
    required this.tabBarBg,
    required this.tabActiveBg,
    required this.tabInactiveBg,
    required this.tabActiveFg,
    required this.tabInactiveFg,
    required this.tabActiveTopBorder,
    required this.tabBorder,
    required this.tabHoverBg,
    required this.breadcrumbBg,
    required this.breadcrumbFg,
    required this.panelBg,
    required this.panelBorder,
    required this.panelTabActiveFg,
    required this.panelTabInactiveFg,
    required this.panelTabActiveBorder,
    required this.panelTabHoverBg,
    required this.statusBarBg,
    required this.statusBarFg,
    required this.statusBarHoverBg,
    required this.statusBarBorder,
    required this.listHoverBg,
    required this.listActiveBg,
    required this.listActiveFg,
    required this.listInactiveFg,
    required this.inputBg,
    required this.inputBorder,
    required this.inputFg,
    required this.inputPlaceholder,
    required this.buttonBg,
    required this.buttonHoverBg,
    required this.buttonFg,
    required this.badgeBg,
    required this.badgeFg,
    required this.focusBorder,
    required this.link,
    required this.scrollbar,
    required this.widgetBorder,
    required this.notificationBg,
    required this.terminalFg,
    required this.terminalPrompt,
    required this.terminalCursor,
    required this.synKeyword,
    required this.synString,
    required this.synNumber,
    required this.synComment,
    required this.synType,
    required this.synFunction,
    required this.synVariable,
    required this.synConstant,
    required this.synPunctuation,
    required this.synTag,
    required this.synAttribute,
  });

  static VSCodePalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  static const VSCodePalette dark = VSCodePalette(
    isDark: true,
    titleBarBg: Color(0xFF3C3C3C),
    titleBarFg: Color(0xFFCCCCCC),
    titleBarBorder: Color(0xFF2B2B2B),
    menuBg: Color(0xFF252526),
    menuFg: Color(0xFFCCCCCC),
    menuHoverBg: Color(0xFF094771),
    menuBorder: Color(0xFF454545),
    menuShadow: Color(0x66000000),
    activityBarBg: Color(0xFF333333),
    activityBarFg: Color(0xFFFFFFFF),
    activityBarInactiveFg: Color(0xFF858585),
    activityBarActiveBorder: Color(0xFFFFFFFF),
    sideBarBg: Color(0xFF252526),
    sideBarFg: Color(0xFFCCCCCC),
    sideBarTitleFg: Color(0xFFBBBBBB),
    sideBarBorder: Color(0xFF1E1E1E),
    sectionHeaderFg: Color(0xFFBBBBBB),
    editorBg: Color(0xFF1E1E1E),
    editorFg: Color(0xFFD4D4D4),
    editorLineHighlight: Color(0xFF282828),
    lineNumberFg: Color(0xFF858585),
    lineNumberActiveFg: Color(0xFFC6C6C6),
    gutterBorder: Color(0x14FFFFFF),
    tabBarBg: Color(0xFF252526),
    tabActiveBg: Color(0xFF1E1E1E),
    tabInactiveBg: Color(0xFF2D2D2D),
    tabActiveFg: Color(0xFFFFFFFF),
    tabInactiveFg: Color(0xFF969696),
    tabActiveTopBorder: Color(0xFF007ACC),
    tabBorder: Color(0xFF252526),
    tabHoverBg: Color(0xFF2D2D2D),
    breadcrumbBg: Color(0xFF1E1E1E),
    breadcrumbFg: Color(0xFFA9A9A9),
    panelBg: Color(0xFF1E1E1E),
    panelBorder: Color(0xFF2B2B2B),
    panelTabActiveFg: Color(0xFFFFFFFF),
    panelTabInactiveFg: Color(0xFFA0A0A0),
    panelTabActiveBorder: Color(0xFF007ACC),
    panelTabHoverBg: Color(0xFF2D2D2D),
    statusBarBg: Color(0xFF007ACC),
    statusBarFg: Color(0xFFFFFFFF),
    statusBarHoverBg: Color(0xFF1F8AD2),
    statusBarBorder: Color(0xFF007ACC),
    listHoverBg: Color(0xFF2A2D2E),
    listActiveBg: Color(0xFF37373D),
    listActiveFg: Color(0xFFFFFFFF),
    listInactiveFg: Color(0xFFCCCCCC),
    inputBg: Color(0xFF3C3C3C),
    inputBorder: Color(0xFF3C3C3C),
    inputFg: Color(0xFFCCCCCC),
    inputPlaceholder: Color(0xFFA0A0A0),
    buttonBg: Color(0xFF0E639C),
    buttonHoverBg: Color(0xFF1177BB),
    buttonFg: Color(0xFFFFFFFF),
    badgeBg: Color(0xFF007ACC),
    badgeFg: Color(0xFFFFFFFF),
    focusBorder: Color(0xFF007FD4),
    link: Color(0xFF3794FF),
    scrollbar: Color(0x66797979),
    widgetBorder: Color(0xFF454545),
    notificationBg: Color(0xFF252526),
    terminalFg: Color(0xFFCCCCCC),
    terminalPrompt: Color(0xFF569CD6),
    terminalCursor: Color(0xFFAEAFAD),
    synKeyword: Color(0xFF569CD6),
    synString: Color(0xFFCE9178),
    synNumber: Color(0xFFB5CEA8),
    synComment: Color(0xFF6A9955),
    synType: Color(0xFF4EC9B0),
    synFunction: Color(0xFFDCDCAA),
    synVariable: Color(0xFF9CDCFE),
    synConstant: Color(0xFF4FC1FF),
    synPunctuation: Color(0xFFD4D4D4),
    synTag: Color(0xFF569CD6),
    synAttribute: Color(0xFF9CDCFE),
  );

  static const VSCodePalette light = VSCodePalette(
    isDark: false,
    titleBarBg: Color(0xFFDDDDDD),
    titleBarFg: Color(0xFF333333),
    titleBarBorder: Color(0xFFC8C8C8),
    menuBg: Color(0xFFF3F3F3),
    menuFg: Color(0xFF333333),
    menuHoverBg: Color(0xFFE8E8E8),
    menuBorder: Color(0xFFC8C8C8),
    menuShadow: Color(0x33000000),
    activityBarBg: Color(0xFF2C2C2C),
    activityBarFg: Color(0xFFFFFFFF),
    activityBarInactiveFg: Color(0xFF858585),
    activityBarActiveBorder: Color(0xFFFFFFFF),
    sideBarBg: Color(0xFFF3F3F3),
    sideBarFg: Color(0xFF333333),
    sideBarTitleFg: Color(0xFF616161),
    sideBarBorder: Color(0xFFE0E0E0),
    sectionHeaderFg: Color(0xFF616161),
    editorBg: Color(0xFFFFFFFF),
    editorFg: Color(0xFF000000),
    editorLineHighlight: Color(0xFFF0F0F0),
    lineNumberFg: Color(0xFF237893),
    lineNumberActiveFg: Color(0xFF0B216F),
    gutterBorder: Color(0x14000000),
    tabBarBg: Color(0xFFECECEC),
    tabActiveBg: Color(0xFFFFFFFF),
    tabInactiveBg: Color(0xFFECECEC),
    tabActiveFg: Color(0xFF333333),
    tabInactiveFg: Color(0xFF6F6F6F),
    tabActiveTopBorder: Color(0xFF007ACC),
    tabBorder: Color(0xFFDADADA),
    tabHoverBg: Color(0xFFE8E8E8),
    breadcrumbBg: Color(0xFFFFFFFF),
    breadcrumbFg: Color(0xFF616161),
    panelBg: Color(0xFFFFFFFF),
    panelBorder: Color(0xFFE0E0E0),
    panelTabActiveFg: Color(0xFF333333),
    panelTabInactiveFg: Color(0xFF6F6F6F),
    panelTabActiveBorder: Color(0xFF007ACC),
    panelTabHoverBg: Color(0xFFF0F0F0),
    statusBarBg: Color(0xFF007ACC),
    statusBarFg: Color(0xFFFFFFFF),
    statusBarHoverBg: Color(0xFF1F8AD2),
    statusBarBorder: Color(0xFF007ACC),
    listHoverBg: Color(0xFFE8E8E8),
    listActiveBg: Color(0xFFE4E6F1),
    listActiveFg: Color(0xFF000000),
    listInactiveFg: Color(0xFF333333),
    inputBg: Color(0xFFFFFFFF),
    inputBorder: Color(0xFFCECECE),
    inputFg: Color(0xFF333333),
    inputPlaceholder: Color(0xFF767676),
    buttonBg: Color(0xFF007ACC),
    buttonHoverBg: Color(0xFF0062A3),
    buttonFg: Color(0xFFFFFFFF),
    badgeBg: Color(0xFF007ACC),
    badgeFg: Color(0xFFFFFFFF),
    focusBorder: Color(0xFF0090F1),
    link: Color(0xFF006AB1),
    scrollbar: Color(0x66797979),
    widgetBorder: Color(0xFFCECECE),
    notificationBg: Color(0xFFF3F3F3),
    terminalFg: Color(0xFF333333),
    terminalPrompt: Color(0xFF0000FF),
    terminalCursor: Color(0xFF333333),
    synKeyword: Color(0xFF0000FF),
    synString: Color(0xFFA31515),
    synNumber: Color(0xFF098658),
    synComment: Color(0xFF008000),
    synType: Color(0xFF267F99),
    synFunction: Color(0xFF795E26),
    synVariable: Color(0xFF001080),
    synConstant: Color(0xFF0070C1),
    synPunctuation: Color(0xFF000000),
    synTag: Color(0xFF800000),
    synAttribute: Color(0xFFFF0000),
  );
}
