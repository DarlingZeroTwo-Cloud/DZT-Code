# DZT Code

**以 AI 为核心的本地编程工作台**，基于 [darling-ai](https://github.com/DarlingZeroTwo-Cloud/Darling-ai) 重构而来。
界面保持 VS Code 的熟悉感，但把 AI 放在右侧常驻分区，并围绕 AI 补齐了上下文、代码补全与 3D 预览管线。

![AI 工作台](docs/screenshots/ai-workspace.png)

## 下载安装

最新版本见 [GitHub Releases](https://github.com/DarlingZeroTwo-Cloud/DZT-Code/releases)：

| 平台 | 安装包 | 说明 |
| --- | --- | --- |
| Windows | `dzt-code-<版本>-windows-setup.exe` | 安装向导（中文界面，可选桌面快捷方式） |
| Windows | `dzt-code-<版本>-windows-x64-portable.zip` | 免安装便携版，解压后运行 `dzt_code.exe` |
| Linux | `dzt-code-<版本>-amd64.deb` | Debian / Ubuntu 安装包，自带全部运行时，仅依赖系统 GTK3 |
| Linux | `dzt-code-<版本>-linux-x64-portable.tar.gz` | 免安装便携版 |

安装包由 GitHub Actions（[build.yml](.github/workflows/build.yml)）在 tag 推送时自动构建并发布。

## 核心特性

### 右侧常驻 AI 分区
- 流式对话（SSE），实时显示 token；支持多会话与本地历史
- **多模型切换**：每个提供商可勾选多个常用模型，AI 面板顶栏下拉随时切换当前生成用的模型（也可一键切到其他提供商）
- **生成中再发送可选「排队」或「插话」**：
  - 排队——当前回复不打断，结束后自动依次处理队列；气泡上会标注「排队中 · 当前回复结束后发送」
  - 插话——立即打断当前生成（已生成的部分保留并写入本地上下文），新消息马上执行，原有排队消息不受影响
  - 生成中输入框旁同时提供「⚡ 插话发送」「排队发送」两个按钮，Enter 默认行为可在设置 → AI 行为中配置
- 显式停止按钮才会停止当前生成（并清空队列），已生成的部分内容保留
- **标准 Markdown 渲染**：标题、粗体 / 斜体、行内代码、链接、引用、有序 / 无序列表、分割线、对齐表格，文本仍可选中复制
- **思考与执行动画**：生成前显示「正在思考」跳动圆点与「已处理 Xs」计时；流式输出末尾为呼吸闪烁光标；命令执行中显示旋转状态与「N 个后台任务运行中」
- 回复中的代码块可直接「应用到编辑器」，JSON 管线块可直接「应用到管线」
- 系统提示词默认「完全服从用户指令」模式，可在设置中自定义

![Markdown 渲染](docs/screenshots/markdown-render.png)

### 本地命令执行（三档权限）

![本地执行权限](docs/screenshots/tool-permission-settings.png)

- 设置 → AI 行为 → 本地执行权限：**完全访问**（AI 请求的命令自动执行并把结果回传给 AI 继续，最多连续 6 轮）/ **按需请求**（默认，每个命令块需你点击「▶ 执行」放行）/ **不可访问**（不提供执行入口）
- AI 以 ` ```bash …``` ` 命令块请求执行，执行结果（stdout / stderr / 退出码 / 耗时）写回本地上下文并触发 AI 继续；超时 120 秒自动终止，输出过长自动截断

![命令块执行](docs/screenshots/command-exec.png)

- **单行命令工具条**：执行结果默认只占一行（状态图标 + 命令摘要 + 退出码 / 耗时 + 输出行数），点击整行展开完整命令、stdout / stderr 与复制入口；AI 自动回灌提示不再在对话区刷屏；完全访问下每轮最多执行 3 条命令、连续最多 6 轮，点击「停止」会立即终止正在执行的命令且不再自动继续
- Windows 下自动切换 UTF-8 代码页（`chcp 65001`），SSE 与命令输出均做 UTF-8 容错与非法字符清理，消除中文乱码

![思考动画](docs/screenshots/thinking-animation.png)
![命令执行中状态](docs/screenshots/command-running.png)
![单行命令工具条](docs/screenshots/command-tile.png)

### 多模型切换

![多模型选择](docs/screenshots/model-multi-select.png)

### 本地无限上下文（我们自己的上下文）
- 所有对话实时追加写入 `~/.dzt_code/contexts/<会话ID>.jsonl`（追加式 JSONL，**不压缩、不截断、不设上限**）
- 用户消息发送即落盘；AI 回复完成后立即落盘，停止/异常时也会保存已生成部分
- 每次运行 AI 前读取该会话**全部**本地上下文，按时间戳升序排列（更早的在前、更晚的在后）并完整发送，不依赖提供商原本的 256K / 1M 窗口配置
- 设置 → 本地上下文 可查看存储路径、消息数、占用空间并清空

### 模型服务（多提供商）
- 支持任意 OpenAI 兼容接口（`/chat/completions`、`/models`）
- 内置快速模板：OpenAI / DeepSeek / 智谱 BigModel / 通义千问 / 硅基流动 / Ollama 本地
- 提供商的新建、编辑、删除、设为当前；拉取模型列表、测试连接
- 配置保存在 `~/.dzt_code/config.json`

### 个性化
- Dark+ / Light+ 主题切换
- 7 种强调色、编辑器字体大小调节
- 背景图片（路径或文件选择器），背景不透明度、模糊度实时调节，作用于编辑器区域

### 3D / VRM 预览与 AI 管线
- 编辑器右侧独立预览分区，可与代码并排查看
- **默认空白视口**，引导一键选择：内置机器人 / 立方体 / 球体，或本地 `.vrm` / `.glb` / `.gltf`（GLB 二进制与 JSON 形式）；标题栏「切换模型」下拉随时更换
- 拖拽旋转、滚轮缩放、双击重置、自动旋转、线框、叠色、背景色
- **预览管线 JSON** 可在「管线」标签或设置中直接编辑；AI 回复中的管线 JSON 块可一键「应用到管线」
- 预览标题栏的 ✨ 按钮可让 AI 根据当前管线继续修改

### 代码编辑与 AI 补全
- 可编辑代码编辑器：行号、语法高亮（Dart / JSON / YAML / Python / Markdown）、Minimap
- `Ctrl+Space` 或面包屑上的「AI 补全」：把光标前后代码发给 AI，只插入补全内容
- AI 回复中的代码块「应用到编辑器」：覆盖当前文件或生成新文件
- 编辑内容持久化到 `~/.dzt_code/edits.json`

### 工作台
- **单套自绘标题栏**：Windows / Linux 均隐藏系统标题栏，不存在双最小化 / 双关闭按钮；菜单栏、预览与 AI 开关、最小化 / 最大化 / 关闭按钮全部真实可用，拖动标题栏空白处可移动窗口
- **浅色模式全量适配**：编辑器、预览视口与浮层、AI 面板、设置弹窗、错误提示与悬停高亮均随 Dark+ / Light+ 切换，无残留黑块
- 标题栏 / 菜单栏、活动栏、资源管理器、搜索、源代码管理、运行与调试、扩展
- 命令面板 `Ctrl+Shift+P`、快速打开 `Ctrl+P`、全局快捷键
- 底部面板：问题 / 输出 / 调试控制台 / 终端（默认收起）
- 状态栏：行列、编码、语言模式等

![AI 生成并应用 3D 管线](docs/screenshots/ai-pipeline.png)
![背景图片与浅色主题](docs/screenshots/background-light.png)
![浅色模式完整界面](docs/screenshots/light-theme-full.png)
![浅色设置弹窗](docs/screenshots/light-settings.png)
![AI 代码补全](docs/screenshots/ai-code-completion.png)

## 设置界面

| 模型服务 | 个性化 |
|---|---|
| ![设置-模型服务](docs/screenshots/settings-providers.png) | ![设置-个性化](docs/screenshots/settings-personalization.png) |

![设置-AI 行为（排队/插话默认值）](docs/screenshots/settings-behavior.png)

## 生成中发送：排队与插话

| 生成中按钮 | 排队效果 | 插话打断 |
|---|---|---|
| ![生成中按钮](docs/screenshots/busy-send-buttons.png) | ![排队](docs/screenshots/busy-queue.png) | ![插话](docs/screenshots/busy-interject.png) |

![设置-本地上下文](docs/screenshots/settings-local-context.png)

## 快捷操作

| 快捷键 | 功能 |
|---|---|
| `Ctrl+Shift+P` | 命令面板 |
| `Ctrl+P` | 快速打开文件 |
| `Ctrl+Shift+A` | 展开/收起右侧 AI 面板 |
| 生成中 Enter | 按默认行为发送（排队 / 插话，可在设置中配置） |
| `Ctrl+Space` | AI 补全当前代码 |
| `Ctrl+Shift+E / F / G / D / X` | 资源管理器 / 搜索 / 源代码管理 / 运行 / 扩展 |
| `Ctrl+B` / `Ctrl+J` / `` Ctrl+` `` | 侧边栏 / 面板 / 终端 |

## 目录结构

```
app/
  lib/main.dart              应用入口（加载本地配置、主题与主界面）
  lib/ai/                    本地 AI 核心
    ai_models.dart           提供商 / 消息 / 管线 / 会话模型
    ai_store.dart            JSONL 上下文、配置、编辑持久化
    ai_client.dart           OpenAI 兼容流式/非流式客户端
    ai_controller.dart       队列、不中断流式、上下文装配、补全、设置状态
    ai_panel.dart            右侧 AI 面板
    settings_dialog.dart     设置弹窗（提供商/个性化/行为/上下文/管线）
  lib/preview/               3D 预览
    model_loader.dart        VRM/GLB/GLTF 解析与内置模型
    model_painter.dart       软件光照渲染（drawVertices）
    preview_pane.dart        预览分区与管线编辑
  lib/vscode/                工作台界面（标题栏、侧边栏、编辑器、面板、状态栏）
  test/                      Widget / 存储 / 模型解析测试
app_src/                     与 app/lib 同步的源码（供 CI 打包）
assets/icon/                 应用图标
docs/screenshots/            界面截图
legacy_ui/                   重构前的旧版 UI（归档）
```

## 运行

```bash
cd app
flutter pub get
flutter run -d windows   # 需 Flutter 3.24+ / Dart 3.5+
```

## 说明与限制

- AI 接口直接由客户端调用 OpenAI 兼容服务，不依赖 Python 后端即可对话与补全
- 当前 `.vrm` / `.glb` / `.gltf` 以几何网格（绑定姿态）渲染，暂未还原蒙皮动画、形态键与贴图
- 工作区文件树仍为演示数据源，编辑内容保存在本地 `edits.json`；接入真实文件系统后即可读写磁盘
- 终端 / 调试 / 源代码管理为界面与流程占位，后续版本接入真实进程
