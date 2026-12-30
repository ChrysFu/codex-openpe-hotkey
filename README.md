<div align="center"><img src="assets/AppIcon.iconset/icon_128x128.png" width="92" alt="OpenPE Hotkey"></div>

# Codex OpenPE Hotkey

Rewrite a selected Codex prompt in place, then review it before sending.

<a href="#简体中文">简体中文</a> · <a href="#english">English</a> · [Releases](https://github.com/ChrysFu/codex-openpe-hotkey/releases/latest) · [CI](https://github.com/ChrysFu/codex-openpe-hotkey/actions/workflows/ci.yml)

<a id="简体中文"></a>
## 简体中文

### 从 Release 安装

1. 安装支持 `codex plugin` 的 Codex 桌面端。下载 [v0.6.4](https://github.com/ChrysFu/codex-openpe-hotkey/releases/tag/v0.6.4) 中对应安装包和同名 `.sha256`。每位用户配置自己的模型服务，安装包包含本地 openPE 服务程序。
2. macOS：在下载目录运行 `shasum -a 256 -c Codex-OpenPE-Hotkey-0.6.4-macOS-universal.dmg.sha256`。打开 DMG，双击 OpenPE Hotkey，应用会复制到 `~/Applications`。此构建使用临时签名；如遇系统拦截，核对来源后在「系统设置 → 隐私与安全性」选择「仍要打开」。
3. Windows：用 PowerShell 运行 `Get-FileHash .\Codex-OpenPE-Hotkey-0.6.4-Windows-x64-Setup.exe -Algorithm SHA256`，对照校验文件后运行当前用户安装程序。此 EXE 未使用发行商证书签名。

### 支持平台

| 系统 | 默认快捷键 | 使用体验 |
| --- | --- | --- |
| macOS 13+，Apple Silicon / Intel | ⌥Q | 选区旁浮条、三档详细程度、附件感知 |
| Windows 10/11 x64 | Alt+Q | 选中文字优化，进度显示在输入框内 |

### 快速配置

1. 打开 Mac 设置面板或 Windows 配置向导，填写兼容 OpenAI 的 API 地址、模型名和服务商要求的 API Key。Mac 可点「测试连接」，在「简洁 / 均衡 / 详细」中选择一档，默认均衡，智能匹配任务风格。
2. **Mac 默认开启附件感知**。按快捷键时，已关联的文件名、提取的全文或原图会随选中文字自动发给所配置的模型服务商。只想发送选中文字时，先关闭「附件感知」。
3. Mac 点「保存配置」，在「隐私与安全性 → 辅助功能」中授权已安装的 OpenPE Hotkey；Windows 点 Install。运行 `codex plugin list` 核对插件是否启用。密钥分别保存在本机钥匙串或 Windows 凭据管理器。

### 在 Codex 中试用

1. 在空白输入框键入「写一个支持升序和降序的排序函数」，选中文字并按快捷键。保持焦点和选区，等待改写结果。下图是 macOS 实际浮条。

   <img src="assets/readme/progress.png" width="264" alt="正在优化，显示秒数与取消快捷键">

2. 生成时再按一次快捷键即可取消。已提交的请求可能仍在服务商侧处理。完成后按 ⌘Z 或 Ctrl+Z 撤销，检查结果后自行发送。

   <img src="assets/readme/cancelled.png" width="174" alt="取消后保留原文">

3. Mac 附件示例：助手运行后，从 Finder 复制 CSV 并在 Codex 粘贴，或拖入文件，选中「分析这个文件」按 ⌥Q。观察浮条中的附件数量。关联依赖 Codex 提供的附件控件；未识别到控件和文件传入记录时仅处理文字。关联保存在内存中，最长一小时。
4. 路径缺失时，助手先核对当前输入框最近粘贴或拖入的文件，再用 Spotlight 按完整文件名查找。未命中时检查「下载」「桌面」「文稿」顶层同名文件，macOS 可能请求文件夹访问权限。来源明确时自动读取；仅有同名候选时，核对浮条列出的路径后点「使用这些文件」。同名冲突、搜索超时或目录未编入索引时，可点「仅优化文字」跳过全部附件，或取消后从访达重新粘贴。

### 架构和限制

[Swift 助手](Sources/CodexOpenPEHotkey/) 和 [C# 助手](windows/) 负责快捷键和回填。[插件技能](skills/codex-openpe-hotkey/SKILL.md) 提供安装与排错指引。纯文字经本机 `127.0.0.1:18980` 的 openPE 转发。Mac 附件直接使用服务商的 `chat/completions` 接口，远程地址要求 HTTPS。

确认文件后浮条会显示处理进度。若服务商拒绝附件请求（HTTP 403），会显示当前阶段与建议。选择「仅优化文字」可单独发送选区，或取消并保留原文。每次最多 10 个文件，合计 200 MB。支持 UTF-8 文本和 CSV、PDF（无文字层页面在 Mac 本机逐页 OCR，识别不到文字时停止，公式和表格需复核）、DOCX 文字、XLSX 单元格及 PPTX 幻灯片与备注。Office 解析另限 500 个内容分件和 25 MB XML。提取文字不包含原始版式和内嵌图片。单独的 PNG、JPEG、WebP、GIF 按原图发送，需要支持图片的模型。附件文字超过 24,000 字节时分批发给模型分析，再汇总生成提示词，最多 128 个分析请求，另有一次最终改写。多次调用会增加耗时和费用，服务商的上下文及大小限制仍适用。

### 开发与排错

在源码根目录，Mac 运行 `bash scripts/validate-project.sh`、`swift build -c release`；Windows 运行 `.\scripts\windows\validate.ps1`。安装后分别用 `bash scripts/status.sh` 或 `.\scripts\windows\status.ps1` 检查。若服务正常但改写失败，请核对模型权限、额度和输入大小。Mac 升级后如权限失效，重新授权新应用。卸载可用 Mac 源码中的 `scripts/uninstall.sh`（默认用户应用目录）或 Windows 已安装的应用。

<a id="english"></a>
## English

### Install from Releases

1. Install Codex desktop with support for `codex plugin`. Download the installer and matching `.sha256` from [v0.6.4](https://github.com/ChrysFu/codex-openpe-hotkey/releases/tag/v0.6.4). Both bundles include openPE. Supply your own provider settings.
2. macOS: run `shasum -a 256 -c Codex-OpenPE-Hotkey-0.6.4-macOS-universal.dmg.sha256`. Open the DMG and double-click OpenPE Hotkey to copy it to `~/Applications`. This build is ad-hoc signed. If blocked, verify the source and choose **Open Anyway** under Privacy & Security.
3. Windows: compare `Get-FileHash .\Codex-OpenPE-Hotkey-0.6.4-Windows-x64-Setup.exe -Algorithm SHA256` with the checksum file, then run the per-user installer. The EXE has no publisher signature.

### Supported platforms

| Platform | Default | Experience |
| --- | --- | --- |
| macOS 13+, Apple Silicon or Intel | Option+Q | Floating status, three detail levels and attachment sensing |
| Windows 10/11 x64 | Alt+Q | Selected text with inline progress |

### Quick configuration

1. Enter your OpenAI-compatible base URL, model and required API key in the Mac dashboard or Windows wizard. On Mac, test the connection and select Concise, Balanced (default) or Detailed. Style adapts to the task.
2. **Mac attachment sensing defaults to on.** The shortcut automatically sends linked filenames, extracted text or original images and selected text to your provider. Turn off **Use attachments** for text-only requests.
3. On Mac, click Save and grant the installed app Accessibility access under Privacy & Security. On Windows, click Install. Check `codex plugin list`. Keys use macOS Keychain or Windows Credential Manager.

### Demo

1. Type “Write a sorting function supporting ascending and descending order” in a blank Codex composer. Select it, press the shortcut and keep focus and selection steady. The Mac indicator shows elapsed time.

   <img src="assets/readme/progress.png" width="264" alt="Mac progress and cancel shortcut in Chinese">

2. Press the shortcut again to cancel. Your provider may still process submitted data. After replacement, undo with Command+Z or Ctrl+Z. Review the result and send it yourself.

   <img src="assets/readme/cancelled.png" width="174" alt="Mac cancellation feedback in Chinese">

3. On Mac, paste or drop a CSV from Finder while the helper runs. Select “Analyze this file” and trigger the shortcut. Check the count on the indicator. Detection depends on Codex attachment controls. Without controls or a recent transfer, only text is sent. Associations last up to one hour in memory.
4. Missing paths trigger a check of recent transfers into the same composer, then an exact filename search in Spotlight. Missing names are checked directly in the top level of Downloads, Desktop and Documents; macOS may request folder access. Verified sources load automatically. For name-only matches, check the paths and click **使用这些文件** (Use these files). On ambiguity, timeout or missing index coverage, choose **仅优化文字** (Text only) to skip all files or cancel and paste again from Finder.

### Architecture and limits

The [Swift](Sources/CodexOpenPEHotkey/) and [C#](windows/) helpers own shortcuts and replacement. The [Skill](skills/codex-openpe-hotkey/SKILL.md) guides setup and diagnosis. Text goes through openPE on `127.0.0.1:18980`. Mac attachment requests use the provider’s `chat/completions` directly, with HTTPS required for remote hosts.

The panel shows progress after file confirmation. If the provider refuses an attachment request (HTTP 403), check the stage and guidance. Choose “仅优化文字” to send just the selection, or cancel to keep the draft. Up to 10 files and 200 MB total. Extracts UTF-8 text, CSV, PDF text (local OCR for pages without text; an unreadable page stops extraction; check formulas and tables), DOCX text, XLSX cells and PPTX slides and notes. Office parsing allows 500 content parts and 25 MB of XML. Extraction omits layout and embedded images. Standalone PNG, JPEG, WebP and GIF are sent as original images to vision-capable models. Over 24,000 bytes of extracted text, the helper sends batches to the model for analysis and combines the notes for a final rewrite. Up to 128 analysis calls plus the rewrite can add cost and latency. Provider limits still apply.

### Development and troubleshooting

From source, run `bash scripts/validate-project.sh` and `swift build -c release` on Mac or `.\scripts\windows\validate.ps1` on Windows. Check the installation with `bash scripts/status.sh` or `.\scripts\windows\status.ps1`. If health passes but enhancement fails, check model access, quota and input size. Restore Accessibility access after upgrades if needed. Uninstall with `scripts/uninstall.sh` for the default user applications folder or Windows Installed Apps.

[MIT License](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md)
