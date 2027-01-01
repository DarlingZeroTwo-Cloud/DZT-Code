# DZT Code

面向本地 AI 编程的桌面工作台，基于 [darling-ai](https://github.com/DarlingZeroTwo-Cloud/Darling-ai) 重构而来。
UI 全面仿照 **VS Code**（Dark+ / Light+），当前版本先完成界面层重构，AI 能力将在后续版本接入。

![编辑器（Dark+）](docs/screenshots/editor-dark.png)

## 已完成的界面能力

- **标题栏与菜单栏**：DZT Code 图标、文件 / 编辑 / 选择 / 查看 / 转到 / 运行 / 终端 / 帮助菜单、窗口控制按钮
- **活动栏与侧边栏**：资源管理器（文件树 / 打开的编辑器）、搜索（支持结果分组与高亮）、源代码管理（更改列表与提交）、运行和调试、扩展市场，侧边栏可拖拽调宽
- **编辑器区域**：标签页（可开关）、面包屑、行号、Dart / JSON / YAML / Python / Markdown 语法高亮、当前行高亮、代码缩略图（Minimap）、图片预览
- **欢迎页**：开始操作、最近项目、走查卡片
- **底部面板**：问题、输出、调试控制台、终端（可拖拽调高 / 最大化 / 关闭）
- **状态栏**：分支、同步、错误/警告计数、行/列、缩进、编码、行尾、语言模式、通知
- **命令面板**：`Ctrl+Shift+P` 搜索并执行命令，`Ctrl+P` 快速打开文件，`Ctrl+B` 切换侧边栏，`Ctrl+J` 切换面板，`` Ctrl+` `` 打开终端
- **主题**：内置 VS Code Dark+ 与 Light+，可在命令面板中执行「首选项: 颜色主题」切换
- **应用图标**：全新的深蓝代码风格 DZT Code 图标（`assets/icon/icon.png`、`app.ico`、Windows runner 图标）

![浅色主题](docs/screenshots/editor-light.png)
![命令面板](docs/screenshots/command-palette.png)

## 目录结构

```
app/                     Flutter 发布工程（含 Windows runner）
  lib/main.dart          应用入口与主题
  lib/vscode/            VS Code 风格界面（shell / 编辑器 / 侧边栏 / 面板 / 标题栏 / 主题 / 高亮）
  assets/icon.png        应用图标资源
  test/                  Widget 测试
app_src/                 Flutter 源码（与 app/lib 同步，供 CI 打包使用）
backend/                 Python 核心（bridge_server.py 等，AI 部分后续接入）
assets/icon/             应用图标（design source）
legacy_ui/               重构前的旧版 UI 代码（归档保留）
docs/screenshots/        界面截图
```

## 后续计划

- 接入 AI 对话、代码补全与重构（DZT AI）
- 接入真实工作区文件读写（打开文件夹 / 保存 / 编辑）
- 接入内置终端与任务运行、调试器
- 完善插件系统

## 从源码运行

```bash
cd app
flutter pub get
flutter run -d windows
```

> 当前为界面预览版本：AI 对话与后端桥接尚未接入，界面可独立离线运行。
