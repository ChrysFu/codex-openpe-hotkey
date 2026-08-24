# Codex OpenPE Hotkey 竞品实践研究（2026-08）

## 研究范围与方法

- 研究窗口：2025-08-24 至 2026-08-24；只纳入该窗口内仍有代码提交或正式 Release 的项目。
- 覆盖范围：全局快捷键、选中文本改写、提示词优化、跨应用输入框自动化、Codex Plugin/Skill，以及与安装和后台生命周期直接相关的桌面工具。
- 证据边界：只使用项目 GitHub 仓库中的代码、Release、提交记录和官方文档。所有外部链接的访问日期均为 **2026-08-24**。
- 复用原则：提炼设计与验证方法，不复制许可证不兼容的实现代码。

## 当前项目基线

当前仓库已经具备以下完整链路：

1. macOS 使用 Carbon 注册可配置全局快捷键，通过 Accessibility 锁定 Codex 的选区，在原输入框内轮换进度文本并原地写回结果；前台应用或选区所有权变化时会尝试恢复原文（[HotKeyController.swift](../../Sources/CodexOpenPEHotkey/HotKeyController.swift)、[InlineSelectionSlot.swift](../../Sources/CodexOpenPEHotkey/InlineSelectionSlot.swift)）。
2. Windows 使用 `RegisterHotKey`、UI Automation `TextPattern`/`ValuePattern`、Windows Credential Manager 和每用户启动项完成同类流程（[OpenPEHotkey.Windows.cs](../../windows/OpenPEHotkey.Windows.cs)、[install.ps1](../../scripts/windows/install.ps1)）。
3. 两个平台都把 OpenPE 服务限制在 loopback 地址，并把 API key 和服务令牌存入系统凭据库，而非普通配置文件（[RuntimeConfiguration.swift](../../Sources/CodexOpenPEHotkeyCore/RuntimeConfiguration.swift)、[OpenPEHotkey.Windows.cs](../../windows/OpenPEHotkey.Windows.cs)）。
4. CI 已分别构建 macOS 与 Windows，Release 工作流生成 DMG、Windows Setup EXE 和 SHA-256 文件，并执行安装包 smoke test（[ci.yml](../../.github/workflows/ci.yml)、[release.yml](../../.github/workflows/release.yml)）。
5. 仓库同时提供原生 Helper、Codex Plugin manifest 和 Skill；研究启动时 manifest 仍标记为 `0.4.0`，目标 Release 为 `v0.5.0` 时必须同步更新（[plugin.json](../../.codex-plugin/plugin.json)、[SKILL.md](../../skills/codex-openpe-hotkey/SKILL.md)、[version.txt](../../release/version.txt)）。

### 当前最值得处理的风险

- macOS 的剪贴板快照恢复会无条件清空并重写剪贴板；如果用户或其他应用在一次替换轮询期间更新了剪贴板，现实现可能覆盖这次外部更新（[InlineSelectionSlot.swift](../../Sources/CodexOpenPEHotkey/InlineSelectionSlot.swift)）。
- macOS 的粘贴确认循环在主线程使用 `Thread.sleep`，最长可阻塞约一秒；可以改成可取消的异步轮询（[InlineSelectionSlot.swift](../../Sources/CodexOpenPEHotkey/InlineSelectionSlot.swift)）。
- 发送给服务的原文和返回结果都被 `trim`；这会丢失选区首尾空白或末尾换行，影响 Markdown、列表和多段文本的就地替换（[HotKeyController.swift](../../Sources/CodexOpenPEHotkey/HotKeyController.swift)、[OpenPEClient.swift](../../Sources/CodexOpenPEHotkey/OpenPEClient.swift)）。
- 本地测试覆盖配置、快捷键和进度文案，但 CI 尚未在真实交互桌面中验证“选区捕获 -> 进度替换 -> 最终替换 -> 撤销”的完整 Accessibility/UIA 链路（[CoreSelfTests](../../Tests/CoreSelfTests/main.swift)、[ci.yml](../../.github/workflows/ci.yml)）。
- 启动项由绝对路径指向安装后的 Helper；更新、从 DMG 直接运行或残留旧副本时，需要显式验证并修复陈旧路径，避免系统继续拉起旧版本（[install.sh](../../scripts/install.sh)、[ReleaseInstaller.swift](../../Sources/CodexOpenPEHotkey/ReleaseInstaller.swift)）。

## 高相关项目与近期活跃性

| 项目 | 相关性 | 最近活动（研究窗口内） | 许可证与复用边界 |
|---|---|---|---|
| [WritingTools](https://github.com/theJayTea/WritingTools) | 最接近的跨平台系统级 AI 写作工具；包含选区捕获、剪贴板事务、输入框替换和大量 macOS 回归测试 | 2026-08-19 有提交，2026-05-10 发布 Windows v9/macOS v6.1（[提交](https://github.com/theJayTea/WritingTools/commit/0839d8c9a8b7775cce14d3b6eca0f9fe85ecd139)、[Release](https://github.com/theJayTea/WritingTools/releases/tag/Win_v9%2Bmac_OS_v6.1)，访问：2026-08-24） | GPL-3.0（[LICENSE](https://github.com/theJayTea/WritingTools/blob/main/LICENSE)，访问：2026-08-24）；可借鉴行为与测试思路，不可复制实现到本 MIT 仓库 |
| [Microsoft PowerToys / Advanced Paste](https://github.com/microsoft/PowerToys) | Windows 全局快捷键、剪贴板 AI 转换、设置管理、UI Automation 测试和安装验证的成熟参考 | 2026-08-23 有提交，2026-06-26 发布 v0.100.2（[提交](https://github.com/microsoft/PowerToys/commit/19c4d805321db86f3634e6968e14dbf25cbba14a)、[Release](https://github.com/microsoft/PowerToys/releases/tag/v0.100.2)，访问：2026-08-24） | MIT（[LICENSE](https://github.com/microsoft/PowerToys/blob/main/LICENSE)，访问：2026-08-24）；可在保留版权声明的前提下复用通用实现，但本项目应优先独立实现所需的小范围逻辑 |
| [Tippi](https://github.com/miwixyz/Tippi) | 原生 Swift 系统级 AI 写作工具，具有 Accessibility、剪贴板和模拟粘贴的分层回退 | 2026-07-29 有提交并发布 v1.19.0（[提交](https://github.com/miwixyz/Tippi/commit/40b502b52747cc44c7102a127419d968ef179c4b)、[Release](https://github.com/miwixyz/Tippi/releases/tag/v1.19.0)，访问：2026-08-24） | MIT（[LICENSE](https://github.com/miwixyz/Tippi/blob/main/LICENSE)，访问：2026-08-24）；可借鉴或在保留声明时复用，但建议按当前更窄的 Codex 用例独立实现 |
| [Dictidy](https://github.com/danb235/dictidy) | 与“选中文字后按全局快捷键原地改写”高度同构；包含取消、Keychain、发布前测试和未签名安装说明 | 2026-07-22 有提交并发布 v1.2.0（[提交](https://github.com/danb235/dictidy/commit/78ff2d86d9e3fc265446ec935006225d4ee8d9b4)、[Release](https://github.com/danb235/dictidy/releases/tag/v1.2.0)，访问：2026-08-24） | MIT（[LICENSE](https://github.com/danb235/dictidy/blob/main/LICENSE)，访问：2026-08-24） |
| [Espanso](https://github.com/espanso/espanso) | 成熟的跨平台文本注入工具；提供平台化键盘注入、剪贴板注入、可配置延迟和回退后端 | 2026-08-14 有提交，2026-07-21 发布 v2.4.0（[提交](https://github.com/espanso/espanso/commit/fb3f8254c01bcf74601b7ba0aeb96162894b80b3)、[Release](https://github.com/espanso/espanso/releases/tag/v2.4.0)，访问：2026-08-24） | GPL-3.0（[LICENSE](https://github.com/espanso/espanso/blob/dev/LICENSE)，访问：2026-08-24）；只提炼架构和参数化思路，不复制代码 |
| [OpenAI Codex](https://github.com/openai/codex) | Codex Plugin、Skill、marketplace、清单校验和更新流程的官方规范来源 | 2026-08-24 有提交并发布 0.149.1（[提交](https://github.com/openai/codex/commit/e3609f2d02a5896c391fa4c07335165c9272b686)、[Release](https://github.com/openai/codex/releases/tag/rust-v0.149.1)，访问：2026-08-24） | Apache-2.0（[LICENSE](https://github.com/openai/codex/blob/main/LICENSE)，访问：2026-08-24）；规范与示例可采用，复制代码时需保留 Apache NOTICE/声明要求 |
| [PopDraft](https://github.com/bachner/PopDraft) | 暴露了与本项目高度相关的 macOS 启动项陈旧路径和 Accessibility 重授权问题 | 2026-08-03 提交启动项自愈修复并发布 v3.0.54（[提交](https://github.com/bachner/PopDraft/commit/43cd96681252ea9d253e330fcdba244a02b85c94)、[Release](https://github.com/bachner/PopDraft/releases/tag/v3.0.54)，访问：2026-08-24） | MIT 加 Commons Clause（[LICENSE](https://github.com/bachner/PopDraft/blob/main/LICENSE)，访问：2026-08-24），存在商业使用限制；只采用问题模型与测试方法，不复制代码 |

## 可提炼的最佳实践

### 1. 把剪贴板操作视为有所有权的事务

WritingTools 会保存所有 pasteboard item/type，而不只保存纯文本；恢复前比较 `changeCount`，发现外部应用已修改剪贴板就跳过恢复，避免覆盖用户的新内容（[ClipboardSnapshot.swift](https://github.com/theJayTea/WritingTools/blob/main/macOS/WritingTools/Services/ClipboardSnapshot.swift)、[ClipboardCoordinator.swift](https://github.com/theJayTea/WritingTools/blob/main/macOS/WritingTools/Services/ClipboardCoordinator.swift)，访问：2026-08-24）。它还用带上限的递增轮询等待复制结果，并响应任务取消，而不是固定睡眠（[ClipboardWait.swift](https://github.com/theJayTea/WritingTools/blob/main/macOS/WritingTools/Services/ClipboardWait.swift)，访问：2026-08-24）。

Tippi 同样保存全部剪贴板类型，并在无法物化任何快照项时避免先清空用户剪贴板；临时粘贴内容还写入 `org.nspasteboard.ConcealedType`，减少被剪贴板历史工具收录的概率（[PasteboardSnapshot.swift](https://github.com/miwixyz/Tippi/blob/main/Tippi/Core/PasteboardSnapshot.swift)、[TextInsertion.swift](https://github.com/miwixyz/Tippi/blob/main/Tippi/Core/TextInsertion.swift)，访问：2026-08-24）。

**适用结论：** 当前 macOS `PasteboardSnapshot.restore` 应增加“快照可恢复性检查 + 预期 changeCount + 外部变化时跳过”的事务语义；Windows 若未来增加剪贴板粘贴回退，也应使用同一所有权模型。

### 2. 输入框兼容性依赖分层策略，而非单一路径

Tippi 的捕获顺序包含合成复制、Accessibility 直接读取、选区范围读取、AX Copy 和 System Events 回退；写入则优先 Accessibility，失败后再使用剪贴板粘贴，并在 Electron/Chromium 宣称成功但值未变化时检测无效写入（[TextCapture.swift](https://github.com/miwixyz/Tippi/blob/main/Tippi/Core/TextCapture.swift)、[TextInsertion.swift](https://github.com/miwixyz/Tippi/blob/main/Tippi/Core/TextInsertion.swift)，访问：2026-08-24）。

Espanso 把文本注入和剪贴板注入拆成平台后端，并把粘贴前延迟、按键事件间隔、剪贴板恢复延迟和备用注入器设为配置参数（[clipboard_injector.rs](https://github.com/espanso/espanso/blob/dev/espanso/src/cli/worker/engine/dispatch/executor/clipboard_injector.rs)、[default.rs](https://github.com/espanso/espanso/blob/dev/espanso-config/src/config/default.rs)，访问：2026-08-24）。

**适用结论：** v0.5.0 不应扩大默认支持应用范围，但可以把现有 Codex 专用路径抽象为可测试的 `capture/replace/verify/fallback` 策略，并为不同控件记录明确失败原因。回退必须在确认不会破坏选区或覆盖用户剪贴板后才能启用。

### 3. 取消、焦点变化与外部编辑必须进入同一状态机

Dictidy 只在处理期间安装本地和全局 Escape 监听器，空闲时不观察键盘；取消发生在粘贴交接前时会恢复原剪贴板，粘贴已发出后则等待目标应用消费完成再恢复（[EscapeKeyMonitor.swift](https://github.com/danb235/dictidy/blob/main/Sources/Dictidy/Services/EscapeKeyMonitor.swift)、[RewriteService.swift](https://github.com/danb235/dictidy/blob/main/Sources/Dictidy/Services/RewriteService.swift)，访问：2026-08-24）。

当前项目已经有 `ActiveSession`、前台进程核对和选区所有权检测，这是正确基础；缺少的是显式取消入口和可单元测试的状态转移。建议状态至少覆盖：`captured`、`showingProgress`、`requesting`、`ownershipLost`、`applying`、`completed`、`cancelled`、`failed`。

**适用结论：** 支持 Escape 或再次按下同一快捷键取消；只有仍拥有进度选区时才能恢复原文，失去所有权后只取消网络请求且不再写目标输入框。所有状态都要保证结束时停止定时器并释放网络任务。

### 4. 就地替换必须保留文本边界和原生撤销语义

WritingTools 对“原选区有末尾换行、模型输出没有”的情况做了独立归一化，并用专门测试覆盖空输出、多换行及输入输出组合（[NormalizedInlineReplacementTests.swift](https://github.com/theJayTea/WritingTools/blob/main/macOS/WritingToolsTests/NormalizedInlineReplacementTests.swift)，访问：2026-08-24）。它还为字符级差异应用建立了前置条件和边界测试，避免源文本不匹配时继续修改（[ApplyCharacterDiffTests.swift](https://github.com/theJayTea/WritingTools/blob/main/macOS/WritingToolsTests/ApplyCharacterDiffTests.swift)，访问：2026-08-24）。

**适用结论：** 不应对最终结果无条件 `trim`。应把“发送给模型的规范化文本”和“写回输入框的边界恢复”分开：服务请求可以拒绝纯空白输入，但最终写回应保留原选区的必要前后空白/末尾换行。继续通过一次原生粘贴或一次 UIA 赋值形成单个撤销单元，并添加 macOS `Command+Z`、Windows `Ctrl+Z` 的行为验证。

### 5. 快捷键配置需要冲突检测和即时反馈

PowerToys 的设置控件在录制时即时展示按键状态，保留最后一个有效组合，并为无障碍导航过滤 `Tab`/`Shift+Tab`；快捷键数据模型把修饰键和普通键分开验证（[hotkeycontrol.md](https://github.com/microsoft/PowerToys/blob/main/doc/devdocs/core/settings/hotkeycontrol.md)，访问：2026-08-24）。

**适用结论：** 当前字符串解析可继续向后兼容，但安装器/设置界面应在保存前试注册快捷键，明确区分“格式无效”和“已被其他应用占用”。失败时保留旧快捷键，而不是写入一个下次启动才报错的新值。

### 6. 真正的桌面自动化测试必须运行在交互会话

PowerToys 明确指出 UIA、前台输入、Explorer、快捷键和渲染无法在 session 0 中工作；其验证方法是在 Windows 10/11 的标准用户交互桌面运行聚焦测试，收集 TRX、日志、截图和录像，再扩大到完整套件（[ui-tests.md](https://github.com/microsoft/PowerToys/blob/main/doc/devdocs/development/ui-tests.md)，访问：2026-08-24）。WritingTools 则用纯逻辑测试覆盖换行、字符差异、命令执行和更新检查，降低 GUI 测试的必要范围（[macOS tests](https://github.com/theJayTea/WritingTools/tree/main/macOS/WritingToolsTests)，访问：2026-08-24）。

**适用结论：** 测试应分两层：

1. 大量快速纯逻辑测试：配置迁移、快捷键、状态机、边界恢复、剪贴板所有权、服务错误分类和发布版本一致性。
2. 少量真实桌面测试：在可交互的 macOS/Windows 会话中打开一个可控文本框，验证选中、进度动画、结果替换、取消、焦点切换和撤销。GitHub 托管 runner 无法稳定提供所有真实交互条件时，应提供可重复的人工/VM 验收脚本，而不是把“成功编译”标成端到端通过。

### 7. 后台启动项必须自愈，并拒绝由暂存副本接管

PopDraft 的 2026-08-03 修复记录显示：LaunchAgent 若保存了开发目录或 DMG 暂存目录中的绝对路径，会在登录时持续拉起旧副本，并因签名身份变化重新触发 Accessibility 授权。其策略是只有 `/Applications` 中的正式副本可以修复不匹配的启动路径，同时用纯逻辑测试覆盖旧路径、DMG 路径、损坏 plist 和非正式副本（[修复提交](https://github.com/bachner/PopDraft/commit/43cd96681252ea9d253e330fcdba244a02b85c94)、[测试](https://github.com/bachner/PopDraft/blob/main/tests/test-launchagent.swift)，访问：2026-08-24）。

**适用结论：** 本项目的安装器和状态诊断应验证 LaunchAgent/Startup shortcut 的目标就是当前正式安装路径；macOS DMG 中直接运行的副本不能写启动项。Windows 也应检查 Startup `.lnk` 是否指向当前安装目录，发现旧版本路径时原子重建。

### 8. Codex Plugin 必须遵守清单、缓存与重新加载契约

OpenAI Codex 官方规范要求 `.codex-plugin/plugin.json` 使用严格 semver、真实相对路径、存在的资源文件和完整的界面元数据；可选的 MCP/app 字段只能在对应文件真实存在时声明（[plugin JSON spec](https://github.com/openai/codex/blob/main/codex-rs/skills/src/assets/samples/plugin-creator/references/plugin-json-spec.md)，访问：2026-08-24）。官方更新流程通过 CLI 重装已配置的本地 marketplace 插件，并建议新任务中验证更新后的 Skill/工具，而不是手工修改 Codex 配置来假定缓存已经刷新（[installing-and-updating.md](https://github.com/openai/codex/blob/main/codex-rs/skills/src/assets/samples/plugin-creator/references/installing-and-updating.md)，访问：2026-08-24）。

**适用结论：** Release 校验必须断言 `release/version.txt`、Git tag、`plugin.json.version`、安装器版本和 README 展示版本一致；打包后再对归档内插件运行同一验证器。插件变更后的用户验证步骤要明确“重新安装插件并新建 Codex 任务”。

## 不应直接采用的内容

1. **GPL/AGPL 实现代码：** WritingTools 和 Espanso 的代码不能直接并入本项目的 MIT 发布物；只能采用独立推导的架构、测试和行为规范。
2. **Commons Clause 代码：** PopDraft 的附加限制不适合作为本项目实现来源；只保留其启动项失效案例与验收思路。
3. **遥测：** PowerToys 的遥测基础设施不符合本项目已确认的“无遥测”边界；不得引入。
4. **悬浮窗、菜单栏或托盘 UI：** Tippi、WritingTools、Dictidy 的独立 UI 不属于当前核心交互；本项目应继续在 Codex 输入框内展示进度。
5. **任意应用默认支持：** 同类工具的全系统目标会显著扩大 UI 控件矩阵和隐私边界；v0.5.0 应继续默认只允许 Codex，并把其他 bundle/process 名称保留为显式高级配置。
6. **多模型/多供应商扩张：** OpenPE 已提供服务抽象。本轮稳定性版本不应在 Helper 再造供应商路由、历史记录或提示词库。

## 面向 v0.5.0 的候选更新方案

### P0：发布阻断项

| 更新项 | 实现方向 | 最低验收 |
|---|---|---|
| 剪贴板事务安全 | 抽出跨调用的快照/所有权模型；保存全部类型；只有 changeCount 仍符合预期时恢复；空快照不清空现有剪贴板；临时粘贴标记为 concealed（macOS 可用时） | 单测覆盖空快照、富文本、多 item、外部更新、失败写入；真实粘贴后用户剪贴板不丢失 |
| 可取消会话状态机 | 把计时器、请求、焦点所有权和恢复决策收敛到可测试状态机；Escape 或再次按快捷键取消 | 每条终止路径只执行一次清理；所有权丢失后绝不写回；取消能恢复仍归本会话所有的原文 |
| 文本边界与撤销 | 分离请求规范化和写回规范化；保留末尾换行/必要空白；最终替换形成单一撤销单元 | 中文、英文、emoji、CRLF/LF、多段 Markdown、末尾换行测试通过；macOS `Command+Z` 与 Windows `Ctrl+Z` 恢复原选区文本 |
| 启动项自愈 | 安装/启动/状态检查都验证实际程序路径；只允许正式安装副本重写启动项 | macOS 旧 app、DMG 路径、Windows 旧安装目录和损坏启动项测试通过 |
| 真实桌面验收 | 新增可重复的 macOS 测试宿主与 Windows UIA 测试宿主/脚本，聚焦一个标准多行文本控件 | 两平台都保存日志和明确 PASS/FAIL；覆盖进度、替换、焦点切换、取消、撤销 |

### P1：同版本应完成的稳健性与发布改进

| 更新项 | 实现方向 | 最低验收 |
|---|---|---|
| 配置架构与迁移 | 为 Windows JSON 增加 schema/version；macOS 环境变量继续兼容；未知字段忽略、旧字段迁移、无效值保留旧配置 | v0.4 配置原样升级到 v0.5；快捷键和允许应用列表不重置 |
| 快捷键冲突反馈 | 保存前试注册；区分解析失败、系统保留、占用冲突；失败时不替换现有配置 | 默认 Option+Q/Alt+Q 和至少两个自定义组合通过；冲突测试给出可操作错误 |
| 网络与服务诊断 | 将连接拒绝、超时、401、429、5xx、无效 JSON、空结果分型；健康检查使用有上限退避；日志不输出提示词或凭据 | 每种错误有稳定错误码/文案；日志脱敏测试通过；服务冷启动不会立即误判失败 |
| Plugin/Release 一致性 | 单一版本源生成或校验 manifest、安装器、tag、Release 名称；归档后验证插件结构和安装命令 | `v0.5.0` 的所有版本字段一致；打包插件可被 Codex CLI 列出并安装；新 Codex 任务能加载 Skill |
| 发布物验证 | 延续 DMG/EXE 与 SHA-256；smoke test 增加卸载、升级保留配置、启动路径和无多余后台实例检查 | 干净安装、v0.4 升级、卸载后三条路径均通过；Release 只包含预期安装器和校验文件 |

### P2：后续版本候选，不阻塞 v0.5.0

- 为特定 Codex 控件提供可配置但默认关闭的捕获/注入策略参数；只有有真实回归证据时才增加新应用适配。
- 在不增加独立 UI 的前提下，为输入框内进度文本加入阶段化错误提示，但避免把服务响应或敏感信息留在输入框。
- 评估本地模型作为 OpenPE 服务层能力，而不是在桌面 Helper 内新增模型运行时。
- 若未来获得签名证书，再增加 Apple notarization、Windows Authenticode 和系统原生自动更新；未签名版本继续明确校验 SHA-256 与“仍要打开/仍要运行”。

## 推荐实施顺序

1. 先建立纯逻辑 seam 和失败测试：剪贴板所有权、状态机、文本边界、配置迁移和版本一致性。
2. 实现 macOS 剪贴板事务与异步替换轮询，再验证 Codex 输入框中的进度和撤销。
3. 对 Windows UIA 会话应用同一状态机和错误模型，补交互桌面测试宿主。
4. 修复两平台启动项自愈、升级和卸载行为。
5. 更新 Plugin/Skill、README 和 Release 文案，执行完整本地校验。
6. 推送 `main` 后等待 CI 成功，再创建并验证 `v0.5.0` Release 的 DMG、EXE 和 SHA-256 文件。

## 结论

当前项目的核心交互方向正确，且已经比许多同类工具更克制：默认只作用于 Codex、进度在输入框内显示、凭据进系统安全存储、服务只监听 loopback。v0.5.0 的最佳升级不是增加更多可见功能，而是把“这次替换是否仍属于本会话”贯彻到剪贴板、选区、焦点、取消、启动项和版本发布的每一步，并用真实桌面证据证明 macOS 与 Windows 的端到端行为。
