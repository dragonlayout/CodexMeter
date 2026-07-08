# CodexMeter

[English](README.md) | [简体中文](README_CN.md)

CodexMeter 是一个非官方的 macOS 菜单栏应用，用来查看 Codex / ChatGPT 账号的配额状态，并在多个本地 Codex 账号之间快速切换。

它会读取和写入本机的 `~/.codex/auth.json`，适合需要频繁切换 Codex 账号、关注 5 小时窗口和周配额剩余量的用户。

## 功能

- 菜单栏常驻显示 Codex 配额信息，包括 5H 配额、Weekly 配额和 Reset credits。
- 支持通过 ChatGPT OAuth 登录新增账号。
- 支持导入当前 `~/.codex/auth.json`，并保存为可切换账号。
- 支持多账号列表、账号切换、token 刷新和所有账号配额刷新。
- 切换账号前会自动备份当前 `auth.json`。
- 支持开机启动、菜单栏显示项、分隔符和配额组件显示配置。
- 提供隐私和存储设置页，方便查看本地数据文件位置。

## 项目状态

这是一个个人工具项目，并非 OpenAI 官方应用。项目依赖 ChatGPT / Codex 当前的 OAuth 与配额接口行为，这些接口未来可能变化。

Token 与账号信息只保存在本机 JSON 文件中，但它们属于敏感凭据。请不要把 `accounts.json`、`auth.json` 或备份文件提交到 Git 仓库。

## 环境要求

- macOS
- Xcode 26 或更新版本
- Swift 5

当前 Xcode 工程配置的 Deployment Target 为 macOS 26.5。如果你希望支持更低版本，需要在 Xcode 中调整部署目标并重新验证。

## 构建与运行

1. 克隆仓库：

   ```bash
   git clone https://github.com/<your-name>/CodexMeter.git
   cd CodexMeter
   ```

2. 使用 Xcode 打开工程：

   ```bash
   open CodexMeter.xcodeproj
   ```

3. 在 Xcode 中选择 `CodexMeter` target，按需配置 Signing Team。

4. 运行应用。CodexMeter 是菜单栏应用，启动后不会显示 Dock 图标，请在 macOS 菜单栏中找到它。

## 使用方式

- 单击菜单栏图标：打开状态面板，查看当前账号、配额状态和账号切换列表。
- 右键菜单栏图标：打开快捷菜单，可新增账号、导入当前 auth、刷新、打开设置或退出。
- `Settings...`：进入设置窗口，可配置应用启动、账号、本地存储、隐私信息和菜单栏展示。
- `Add Account`：通过浏览器打开 ChatGPT 登录流程，完成后保存账号。
- `Import auth.json`：导入当前 `~/.codex/auth.json`。
- `Switch`：将选中的账号写入 `~/.codex/auth.json`。切换后建议重启正在运行的 Codex 客户端。

## 本地数据

CodexMeter 使用以下本地路径：

- 账号列表：`~/Library/Application Support/CodexMeter/accounts.json`
- auth 备份：`~/Library/Application Support/CodexMeter/Backups/`
- Codex 运行时 auth：`~/.codex/auth.json`

应用会尽量使用仅当前用户可读写的权限保存这些文件。

## 参考与致谢

本项目参考并借鉴了以下开源项目：

- [exelban/stats](https://github.com/exelban/stats) - CodexMeter 中的 `CodexStatsMenuBarKit.swift` 有部分代码复制或改写自该项目，用于实现菜单栏组件和设置交互。上游项目使用 MIT License，相关版权和许可声明已保留在源码文件中。

感谢这些优秀开源项目提供的思路和实现基础。

## License

本项目使用 MIT License，详见 [LICENSE](LICENSE)。

第三方项目的代码片段仍遵循其原始许可声明。
