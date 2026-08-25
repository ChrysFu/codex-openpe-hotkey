<!-- README-ARCHITECT: visual-shell -->
<p align="center">
  <img src="assets/readme/codex-openpe-hotkey-banner.svg" alt="codex-openpe-hotkey project banner" width="100%" />
</p>
<p align="center">
  <a href="https://github.com/ChrysFu/codex-openpe-hotkey/stargazers"><img alt="GitHub stars" src="https://img.shields.io/github/stars/ChrysFu/codex-openpe-hotkey?style=for-the-badge&amp;logo=github" /></a>
  <a href="https://github.com/ChrysFu/codex-openpe-hotkey/commits/main"><img alt="Last commit" src="https://img.shields.io/github/last-commit/ChrysFu/codex-openpe-hotkey?style=for-the-badge" /></a>
  <a href="https://github.com/ChrysFu/codex-openpe-hotkey/search?l=C#"><img alt="Top language" src="https://img.shields.io/github/languages/top/ChrysFu/codex-openpe-hotkey?style=for-the-badge" /></a>
  <a href="https://github.com/ChrysFu/codex-openpe-hotkey/blob/main/LICENSE"><img alt="License" src="https://img.shields.io/github/license/ChrysFu/codex-openpe-hotkey?style=for-the-badge" /></a>
</p>
<!-- README-ARCHITECT: visual-shell end -->

<a id="readme-top"></a>

<div align="right"><a href="#english">English</a> | <a href="#简体中文">简体中文</a></div>

<div align="center">

# Codex OpenPE Hotkey

Inline prompt enhancement for Codex, triggered by a configurable desktop shortcut.

<p>
  <img src="https://readme-typing-svg.demolab.com?font=JetBrains+Mono&weight=600&size=21&duration=2800&pause=900&color=0969DA&center=true&vCenter=true&repeat=true&width=820&lines=Option%2BQ+on+macOS+%C2%B7+Alt%2BQ+on+Windows;Select+%E2%86%92+Enhance+%E2%86%92+Replace;Inline+progress+%C2%B7+No+floating+window" alt="Animated summary: configurable hotkey, inline prompt enhancement, and visible progress" />
</p>

<p>
  <a href="https://github.com/ChrysFu/codex-openpe-hotkey/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/ChrysFu/codex-openpe-hotkey/ci.yml?branch=main&style=for-the-badge&label=CI&labelColor=24292F" alt="CI status" /></a>
  <img src="https://img.shields.io/badge/version-0.5.1-0969DA?style=for-the-badge&labelColor=24292F" alt="Version 0.5.1" />
  <img src="https://img.shields.io/badge/macOS-13%2B-24292F?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 13 or later" />
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?style=for-the-badge&logo=windows&logoColor=white&labelColor=24292F" alt="Windows 10 or 11" />
  <img src="https://img.shields.io/badge/Codex-Plugin%20%2B%20Skill-0969DA?style=for-the-badge&logo=openai&logoColor=white&labelColor=24292F" alt="Codex plugin and Skill" />
  <a href="LICENSE"><img src="https://img.shields.io/github/license/ChrysFu/codex-openpe-hotkey?style=for-the-badge&color=1A7F37&labelColor=24292F" alt="MIT License" /></a>
  <a href="https://github.com/ChrysFu/codex-openpe-hotkey/stargazers"><img src="https://img.shields.io/github/stars/ChrysFu/codex-openpe-hotkey?style=for-the-badge&color=9A6700&labelColor=24292F" alt="GitHub stars" /></a>
</p>

[下载 Release](https://github.com/ChrysFu/codex-openpe-hotkey/releases/latest) · [演示](#zh-demo) · [快速使用](#zh-usage) · [一键安装](#zh-release-install) · [自定义快捷键](#zh-hotkey) · [English](#english)

</div>

---

<a id="english"></a>

## English

**Chinese project name:** Codex OpenPE 指令优化快捷键

Select a prompt in the Codex desktop composer and press a global hotkey to enhance it through a local [openPE](https://github.com/AoManoh/openpe) service. The composer shows live progress in the selected range and replaces that progress with the enhanced prompt when generation finishes.

| At a glance | Details |
| --- | --- |
| **Trigger** | macOS `Option+Q` · Windows `Alt+Q` · fully customizable |
| **Interaction** | Shows progress inside the selected Codex composer text, then replaces it with the result |
| **Runtime shape** | No floating window, Dock/taskbar icon, menu bar item, or system tray icon |
| **Local path** | Platform helper → `127.0.0.1:18980` → openPE → OpenAI-compatible gateway |
| **Credential storage** | macOS Keychain · Windows Credential Manager |
| **Cancel / undo** | Press the enhancement shortcut again to cancel · `Command+Z` / `Ctrl+Z` restores the original prompt after completion |

Default shortcuts:

| Platform | Default | Customizable |
| --- | --- | --- |
| macOS 13+ | `Option+Q` | `Command`, `Control`, `Option`, `Shift` + a letter, digit, or `F1`–`F12` |
| Windows 10/11 | `Alt+Q` | `Ctrl`, `Alt`, `Shift`, `Win` + a letter, digit, or `F1`–`F12` |

<a id="en-release-install"></a>

### 📦 One-Click Installation from Releases

Open [GitHub Releases](https://github.com/ChrysFu/codex-openpe-hotkey/releases/latest) and download the installer for your system. Each installer bundles the pinned `openpe-server`, Codex Plugin/Skill, and platform helper. Regular users do not need Git, Go, Swift, or manual scripts.

| Platform | Download | Installation |
| --- | --- | --- |
| **macOS Apple Silicon / Intel** | `Codex-OpenPE-Hotkey-0.5.1-macOS-universal.dmg` | Open the DMG and double-click `OpenPE Hotkey.app`; it copies itself to `~/Applications` and opens the setup wizard |
| **Windows x64** | `Codex-OpenPE-Hotkey-0.5.1-Windows-x64-Setup.exe` | Run the EXE and follow the per-user installer; administrator privileges are not required |

> [!WARNING]
> `v0.5.1` is not signed with an Apple Developer ID or Windows code-signing certificate. Download it only from this repository's GitHub Release and verify the matching `.sha256` file first.

<details>
<summary><strong>Verify SHA-256</strong></summary>

macOS, with the installer and `.sha256` file in the same directory:

```bash
shasum -a 256 -c Codex-OpenPE-Hotkey-0.5.1-macOS-universal.dmg.sha256
```

Windows PowerShell:

```powershell
Get-FileHash .\Codex-OpenPE-Hotkey-0.5.1-Windows-x64-Setup.exe -Algorithm SHA256
Get-Content .\Codex-OpenPE-Hotkey-0.5.1-Windows-x64-Setup.exe.sha256
```

The two hash values must match exactly.

</details>

#### First launch on macOS

1. If macOS blocks the app, open **System Settings → Privacy & Security**, find `OpenPE Hotkey.app` in the Security section, click **Open Anyway**, authenticate, and confirm the second prompt.
2. Enter the OpenAI-compatible API key, API base URL, model, and shortcut in the wizard. The default is `Option+Q`. The API key is written only to macOS Keychain.
3. Click **Install**. The wizard installs the bundled Codex Plugin/Skill, creates background LaunchAgents, starts openPE, and checks `/healthz`.
4. If the helper is not already authorized, enable `OpenPE Hotkey` under **System Settings → Privacy & Security → Accessibility**. The wizard does not reopen this setting when permission is already available; an unsigned update may still require authorization again.
5. To reconfigure later, run:

   ```bash
   open -a "$HOME/Applications/OpenPE Hotkey.app" --args --setup
   ```
6. To remove the app, Plugin, and local credentials completely:

   ```bash
   /bin/bash "$HOME/Applications/OpenPE Hotkey.app/Contents/Resources/uninstall.sh" --remove-plugin --purge-secrets
   ```

#### First launch on Windows

1. If Microsoft Defender SmartScreen blocks the installer, choose **More info → Run anyway**.
2. The WinForms setup wizard opens after installation. Enter the API key, API base URL, model, and shortcut. The default is `Alt+Q`. The API key is written only to Windows Credential Manager.
3. Click **Install**. The wizard installs the bundled Codex Plugin/Skill, starts the background helper and openPE, and checks `/healthz`; the installer also creates a per-user Startup shortcut.
4. To reconfigure later, open **Configure Codex OpenPE Hotkey** from the Start menu.
5. Uninstall through Windows Installed apps or **Uninstall Codex OpenPE Hotkey** in the Start menu. The uninstaller removes the Plugin, Startup entry, configuration, logs, and credentials.

On both platforms, finish by selecting a prompt in the real Codex composer and pressing the shortcut. Final setup is successful only when inline progress appears and is then replaced by the enhanced prompt.

<details>
<summary><strong>Table of Contents</strong></summary>

- [One-Click Installation from Releases](#en-release-install)
- [Features](#en-features)
- [Inline Progress Demo](#en-demo)
- [Quick Use in Codex](#en-usage)
- [User Setup Flow and Important Notes](#en-setup-flow)
- [Custom Hotkeys](#en-hotkey)
- [Architecture](#en-architecture)
- [Components and Plugins](#en-components)
- [Install and Develop from Source](#en-getting-started)
- [Configuration](#en-configuration)
- [Security Boundaries](#en-security)
- [Troubleshooting](#en-troubleshooting)
- [Development and Validation](#en-development)
- [Project Structure](#en-structure)
- [Contributing](#en-contributing)
- [License](#en-license)

</details>

<a id="en-features"></a>

### ⚡ Features

| Input Experience | Reliability and Security |
| --- | --- |
| **Inline enhancement**: works directly in the selected range with no extra interface | **Selection ownership**: stops unsafe injection after focus, window, or selection changes |
| **Visible progress**: shows stage, animation, and elapsed seconds | **Failure recovery**: restores source text when possible and falls back to the clipboard |
| **Cancel in place**: press the same shortcut again while generation is active | **Single-step undo**: one `Command+Z` / `Ctrl+Z` restores the original selected prompt |
| **Boundary preservation**: retains selected spaces and LF/CRLF line endings | **Clipboard ownership**: never overwrites clipboard content changed by another app during replacement |
| **Cross-platform hotkeys**: Carbon and Win32 `RegisterHotKey` | **Local boundary**: accepts only credential-free loopback endpoints and uses bearer authentication |
| **Custom shortcuts**: combines modifiers with letters, digits, or function keys | **Codex plugin workflow**: the Skill supports install, diagnosis, validation, and removal |
| **Update reminder**: checks GitHub Releases at most once per day without auto-installing | **Reproducible release**: pins bundled openPE to a recorded upstream commit and publishes SHA-256 files |

<a id="en-demo"></a>

Inline progress example:

```text
[OpenPE ⠋] Optimizing 3s
[OpenPE ⠴] Still generating 20s
[OpenPE ⠧] Network is slow 50s
```

<p align="center">
  <img src="assets/readme/inline-progress-demo.gif" alt="OpenPE dynamically showing optimizing, still generating, and slow network states inside the full Codex composer" width="100%" />
</p>

The GIF above accelerates the three real progress stages inside the full Codex composer. After the hotkey is pressed, the helper updates the animated indicator, current stage, and elapsed seconds directly inside the selected range. The enhanced prompt replaces this progress text in place when generation finishes, so users can distinguish active generation from a slower network response without watching a floating window.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<a id="en-usage"></a>

### 💡 Quick Use in Codex

1. Open the Codex desktop composer.
2. Select the complete prompt you want to improve.
3. Press the shortcut shown by the status script. The defaults are `Option+Q` on macOS and `Alt+Q` on Windows.
4. Keep the Codex window and selection unchanged.
5. Wait for the inline progress text to be replaced by the enhanced prompt. To cancel an active generation, press the same enhancement shortcut again; the helper stops the request and restores the original text only if it still owns the selected range.
6. To undo the newly generated prompt, keep the composer focused and press `Command+Z`; on Windows, press `Ctrl+Z`. The originally selected prompt will be restored.

If the window or selection changes during processing, the helper avoids writing into the wrong location and restores the original text when possible. Selected leading/trailing spaces and line endings are preserved. A successful inline replacement restores the previous clipboard only while the transaction still owns it; when safe write-back is impossible, the enhanced result remains on the clipboard.

<a id="en-setup-flow"></a>

### 🧭 User Setup Flow and Important Notes

> [!IMPORTANT]
> This project is not an MCP server that should be added to `~/.codex/config.toml`. The Codex Plugin/Skill provides discovery and installation guidance; the platform helper owns the global hotkey, inline progress, and text replacement; the local `openpe-server` performs prompt enhancement.

#### Optional flow: configure source with the Codex Skill

For regular users, prefer [One-Click Installation from Releases](#en-release-install). The following flow is for development, diagnosis, or users who want Codex to operate the source scripts.

1. Add the public GitHub Marketplace and install the plugin from a terminal:

   ```bash
   codex plugin marketplace add ChrysFu/codex-openpe-hotkey --ref main
   codex plugin add codex-openpe-hotkey@codex-openpe-hotkey
   ```

2. Start a new Codex task so it can discover the newly installed Skill, then enter:

   ```text
   $codex-openpe-hotkey Install and verify the OpenPE hotkey for this desktop platform.
   ```

3. Allow the task to perform the required local installation operations. Installation accesses Keychain or Windows Credential Manager, per-user startup configuration, log directories, and the app installation directory. If Codex is running in a restricted sandbox, approve the requested operations or use Full Access.
4. Follow the Skill to prepare `openpe-server`, then enter your OpenAI-compatible API key only in the local secure prompt. Never paste an API key into a Codex conversation, command argument, README, Issue, or log.
5. Complete the platform setup. macOS requires one Accessibility approval for the first stable-signed installation. Windows uses Windows PowerShell 5.1 and a per-user Startup shortcut, requires no administrator access, and must not be run under WSL or PowerShell 7.
6. Run the platform status script and finish with a real Codex composer test. Installation is complete only when inline progress appears first and is then replaced by the enhanced prompt.

For manual setup, clone the repository and run the platform commands under [Getting Started](#en-getting-started) from the project root. When using the Skill, it resolves the installed plugin directory itself; do not manually navigate into the Codex plugin cache.

#### Before you configure

| Check | What the user must confirm |
| --- | --- |
| **Codex version** | `codex plugin --help` lists `add`, `list`, and `marketplace`; update Codex desktop first if those commands are missing |
| **Codex plugin** | `codex plugin list` shows `codex-openpe-hotkey@codex-openpe-hotkey` as `installed, enabled`, with a version matching the current release (currently `0.5.1`) |
| **API key** | Enter it only in the local script's secure prompt; macOS stores it in Keychain and Windows stores it in Credential Manager |
| **System permission** | On macOS, add and enable `OpenPE Hotkey.app` only when `scripts/status.sh` reports `accessibility: unavailable`; do not repeatedly reopen System Settings |
| **Hotkey conflict** | If `Option+Q` or `Alt+Q` is already owned, choose another modified shortcut before rerunning the status check |
| **Local service** | The status script confirms the helper is running, `/healthz` succeeds, and signing/background-startup configuration is valid |
| **Final acceptance** | Select text in the real Codex composer, press the hotkey, and confirm progress appears and the result replaces it inline; passing CI does not replace local UI acceptance |

> [!NOTE]
> The macOS path has passed a real Codex composer end-to-end test. Windows build and automated self-tests run in GitHub Actions, but every Windows user must still complete the UI Automation end-to-end test in their own Codex desktop app.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<a id="en-hotkey"></a>

### ⌨️ Custom Hotkeys

Hotkeys are case-insensitive and must contain at least one modifier plus one ordinary key. A modifier-free `Q`, duplicate modifiers, and unsupported keys are rejected.

Release users can reopen the platform setup wizard and change the **Hotkey** field: use the `open ... --setup` command above on macOS or the Start-menu configurator on Windows. Source installations can also use the commands below.

macOS:

```bash
./scripts/install.sh --hotkey 'command+shift+p'
```

Windows:

```powershell
.\scripts\windows\configure.ps1 -HotKey "Ctrl+Shift+P"
```

Supported ordinary keys are `A`–`Z`, `0`–`9`, and `F1`–`F12`. If another application or the operating system already owns the combination, choose another one and rerun the status check. Existing custom hotkeys are preserved when the installer is run again.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<a id="en-architecture"></a>

### 🏗️ Architecture

<p align="center">
  <img src="assets/readme/architecture.png" alt="Codex OpenPE architecture" width="100%" />
</p>

<p align="center"><sub>Editable source: <a href="assets/readme/architecture.drawio">architecture.drawio</a></sub></p>

1. The user selects text in the Codex composer and presses the configured hotkey.
2. The platform helper verifies the foreground application, focus, and selection ownership, then renders progress in the selected range.
3. The helper calls `openpe-server` on `127.0.0.1:18980` with the local server token.
4. `openpe-server` calls the configured OpenAI-compatible gateway and model.
5. If the selection is still owned by the request, the result replaces the progress text; otherwise it is copied to the clipboard only.

> [!NOTE]
> MCP cannot register an operating-system global hotkey or directly modify the native Codex composer. The project therefore separates the Codex plugin/Skill, platform helper, and local openPE service.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<a id="en-components"></a>

### 🧩 Components and Plugins

This is not a single MCP service. It is a set of focused plugins and desktop components: the Codex plugin provides workflow discovery, each platform helper owns the global hotkey and composer selection, and openPE performs the prompt enhancement.

| Component | Project location | Responsibility |
| --- | --- | --- |
| **Codex Marketplace** | [`.agents/plugins/marketplace.json`](.agents/plugins/marketplace.json) | Lets users add this GitHub repository and discover the plugin |
| **Codex Plugin** | [`.codex-plugin/plugin.json`](.codex-plugin/plugin.json) | Declares plugin metadata, version, capabilities, and Skill directory |
| **Codex Skill** | [`skills/codex-openpe-hotkey/SKILL.md`](skills/codex-openpe-hotkey/SKILL.md) | Guides Codex through installation, configuration, diagnosis, validation, and removal |
| **macOS Helper** | [`Sources/CodexOpenPEHotkey/`](Sources/CodexOpenPEHotkey/) | Carbon hotkey, Accessibility selection control, and inline progress |
| **Windows Helper** | [`windows/OpenPEHotkey.Windows.cs`](windows/OpenPEHotkey.Windows.cs) | Win32 hotkey, UI Automation, background startup, and progress replacement |
| **Native setup wizards** | [`Sources/CodexOpenPEHotkey/SetupWindowController.swift`](Sources/CodexOpenPEHotkey/SetupWindowController.swift), [`windows/SetupWizard.cs`](windows/SetupWizard.cs) | Securely collect local configuration, install the Plugin/Skill, start services, and run health checks |
| **openPE Server** | [AoManoh/openpe](https://github.com/AoManoh/openpe) | Exposes the local enhancement API and connects to the configured model gateway |

<p align="center">
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 5.9 or later" />
  <img src="https://img.shields.io/badge/.NET%20Framework-4.8-512BD4?style=for-the-badge&logo=dotnet&logoColor=white" alt=".NET Framework 4.8" />
  <img src="https://img.shields.io/badge/PowerShell-5.1-5391FE?style=for-the-badge&logo=powershell&logoColor=white" alt="Windows PowerShell 5.1" />
  <img src="https://img.shields.io/badge/GitHub%20Actions-macOS%20%2B%20Windows-2088FF?style=for-the-badge&logo=githubactions&logoColor=white" alt="GitHub Actions on macOS and Windows" />
</p>

> [!TIP]
> Installing only the Codex Plugin provides the installation and diagnostic workflow. The platform helper still registers the actual operating-system global hotkey.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<a id="en-getting-started"></a>

### 🚀 Install and Develop from Source

> [!NOTE]
> This section is for developers. Release installers already bundle openPE, the Plugin/Skill, and the helper, so regular users do not need the build steps below.

#### 1. Shared prerequisites

- Codex or ChatGPT desktop
- [Git](https://git-scm.com/) when cloning the repository or installing from a remote Git Marketplace
- [Go 1.25+](https://go.dev/dl/) to build the current openPE source
- An OpenAI-compatible API key, gateway, and model

Build `openpe-server`:

```bash
git clone https://github.com/AoManoh/openpe.git
cd openpe
go install ./cmd/openpe-server
```

The default output is `~/go/bin/openpe-server` on macOS and `%USERPROFILE%\go\bin\openpe-server.exe` on Windows.

#### 2. Get the project files

With Git:

```bash
git clone https://github.com/ChrysFu/codex-openpe-hotkey.git
cd codex-openpe-hotkey
```

Windows PowerShell:

```powershell
git clone https://github.com/ChrysFu/codex-openpe-hotkey.git
Set-Location .\codex-openpe-hotkey
```

Alternatively, choose **Code → Download ZIP** on the GitHub repository page, extract it, and open a terminal in the project root.

#### 3. Install the Codex plugin from GitHub

To install the plugin from source:

```bash
codex plugin marketplace add ChrysFu/codex-openpe-hotkey --ref main
codex plugin add codex-openpe-hotkey@codex-openpe-hotkey
```

Start a new Codex task and invoke:

```text
$codex-openpe-hotkey Install and verify the OpenPE hotkey for this desktop platform.
```

> [!IMPORTANT]
> Installing the Codex plugin provides the installation and diagnostic workflow. The operating-system helper must still be installed using the platform steps below.

#### 4A. Install on Windows

Requirements: Windows 10/11, Windows PowerShell 5.1, `.NET Framework 4.8`, and Windows UI Automation. Do not run the helper under WSL or PowerShell 7.

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

.\scripts\windows\install.ps1 `
  -OpenPEServer "$env:USERPROFILE\go\bin\openpe-server.exe" `
  -BaseUrl "https://api.openai.com/v1" `
  -Model "gpt-5.4-mini"
```

The script securely prompts for the API key and stores it in Windows Credential Manager. Administrator privileges are not required.

Verify the installation:

```powershell
.\scripts\windows\status.ps1
```

The status must confirm that the helper is running, both `health` and `authenticated info` return HTTP 200, and the Startup shortcut exists.

#### 4B. Install on macOS

Requirements: macOS 13+, Swift 5.9+, and an executable `openpe-server`.

```bash
./scripts/configure.sh \
  --base-url https://api.openai.com/v1 \
  --model gpt-5.4-mini

./scripts/setup-local-signing.sh
./scripts/install.sh
```

Run `setup-local-signing.sh` once on each Mac. It creates a dedicated local code-signing certificate and keychain so the Accessibility code requirement remains stable across application updates. The certificate is never uploaded, is not an Apple Developer ID, and does not provide distribution or notarization trust.

If `openpe-server` is not on `PATH` or in `~/go/bin`:

```bash
./scripts/install.sh --openpe-server /absolute/path/to/openpe-server
```

For the first install with this stable identity, add and enable the installed `OpenPE Hotkey.app` once in System Settings → Privacy & Security → Accessibility, then run:

```bash
./scripts/status.sh
```

Only `accessibility: available` in the status output proves that the running helper has permission. The visual state of the System Settings toggle is not sufficient. Later builds signed with the same local identity should not require permission again.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<a id="en-configuration"></a>

### ⚙️ Configuration

| Setting | Default | Platform | Purpose |
| --- | --- | --- | --- |
| `OPENPE_BASE_URL` / `BaseUrl` | Required | Both | OpenAI-compatible gateway |
| `OPENPE_MODEL` / `Model` | Required | Both | Enhancement model |
| `OPENPE_LANGUAGE` / `Language` | `zh` | Both | Enhanced-output language |
| `OPENPE_TIMEOUT` / `OpenPETimeout` | `60s` | Both | openPE upstream timeout |
| `OPENPE_ENDPOINT` / `Endpoint` | `http://127.0.0.1:18980/v1/prompt-enhance` | Both | Local enhancement endpoint |
| `OPENPE_HOTKEY_TIMEOUT_SECONDS` / `RequestTimeoutSeconds` | `75` | Both | Hotkey client timeout |
| `OPENPE_HOTKEY` / `HotKey` | `Option+Q` / `Alt+Q` | macOS / Windows | Global hotkey |
| `OPENPE_ALLOWED_BUNDLE_IDS` | `com.openai.codex` | macOS | Allowed bundle IDs |
| `AllowedProcessNames` | `Codex,ChatGPT` | Windows | Allowed process names |
| `OPENPE_PROGRESS_LANGUAGE` / `ProgressLanguage` | `zh` | Both | Inline progress language |
| `CODESIGN_IDENTITY` | stable local identity or `-` | macOS | Explicit macOS signing override; otherwise the installer loads the local signing configuration |
| `CODESIGN_KEYCHAIN` | dedicated local keychain | macOS | Optional keychain path paired with an explicit signing identity |

Change the Windows gateway, model, or API key:

```powershell
.\scripts\windows\configure.ps1 `
  -BaseUrl "https://your-gateway.invalid/v1" `
  -Model "your-model"

.\scripts\windows\configure.ps1 -ReplaceApiKey
```

The macOS configuration is written to `~/.config/openpe/.env` by default. Set the same `OPENPE_CONFIG_DIR` for `configure.sh` and `install.sh` to use another directory.

<a id="en-security"></a>

### 🔒 Security Boundaries

- Processes only text the user explicitly selected; it does not read unselected composer content.
- Responds only to desktop applications in the platform allowlist by default.
- Stores the API key and server token in macOS Keychain or Windows Credential Manager.
- Does not place secrets in the repository, JSON, `.env`, plist, shortcut, or command line.
- Accepts only a loopback client endpoint without URL-embedded credentials and verifies `/v1/info` with the bearer token.
- Restores a clipboard snapshot only while its change counter/sequence number still belongs to the active replacement, so a newer user or application copy is preserved.
- Verifies command line or executable path before stopping a PID, reducing the risk of terminating a reused PID.

<a id="en-troubleshooting"></a>

### 🩺 Troubleshooting

| Symptom | Check |
| --- | --- |
| The shortcut does nothing | Run the platform status script and check whether another application owns the shortcut |
| `Option+Q` types `œ` on macOS | The hotkey Helper is not loaded, so the key event reached the composer. Open the installed `OpenPE Hotkey.app` once; v0.5.1 reloads both LaunchAgents automatically, then rerun `scripts/status.sh` |
| macOS only plays a beep | Run `scripts/status.sh`, require `accessibility: available`, then confirm Codex focus and a non-empty selection |
| Accessibility permission is lost after every update | Run `scripts/setup-local-signing.sh` once and reinstall; do not replace the app with an ad-hoc-signed build |
| Windows only plays a beep | Confirm the actual process name is in `AllowedProcessNames` |
| Progress stops or original text returns | Check local service health, gateway model availability, and timeouts |
| Result is not applied inline | Focus or selection ownership changed; inspect the clipboard for the enhanced prompt |
| Cancel an active generation | Press the configured enhancement shortcut a second time; no additional Escape listener is installed |
| Undo the completed enhancement | Keep the composer focused and press `Command+Z` on macOS or `Ctrl+Z` on Windows |

Log locations:

```text
# macOS
~/Library/Logs/openpe-hotkey-error.log
~/Library/Logs/openpe-server-error.log

# Windows
%LOCALAPPDATA%\CodexOpenPEHotkey\hotkey-error.log
%LOCALAPPDATA%\CodexOpenPEHotkey\openpe-server.log
```

<a id="en-development"></a>

### 🧪 Development and Validation

macOS:

```bash
make validate
swift build -c release
```

Windows PowerShell:

```powershell
dotnet build .\windows\CodexOpenPEHotkey.Windows.csproj -c Release
dotnet build .\windows\CodexOpenPEHotkey.Setup.csproj -c Release
.\scripts\windows\validate.ps1
```

GitHub Actions builds and validates the platform implementations on separate macOS and Windows runners. Windows runs a clean install/startup/health/uninstall smoke test; macOS verifies the DMG bundle, server health, and isolated uninstall cleanup without touching runner or developer LaunchAgents. The workflows also verify the exact Release asset set and publish build provenance attestations. A real Codex composer test must still cover progress, cancellation, final replacement, and undo on both platforms because hosted runners cannot replace an interactive Accessibility/UI Automation session. The source-backed competitive research for v0.5.0 is in [`docs/research/competitive-practices-2026-08.md`](docs/research/competitive-practices-2026-08.md).

<a id="en-structure"></a>

### 📂 Project Structure

<details>
<summary>Expand the directory map</summary>

```text
.
├── .agents/plugins/marketplace.json       # Codex Marketplace
├── .codex-plugin/plugin.json              # Plugin manifest
├── Sources/                               # macOS Swift helper
├── Tests/CoreSelfTests/                   # macOS core self-tests
├── windows/                               # Windows .NET Framework helper
├── installer/windows/                     # Windows Inno Setup installer
├── scripts/                               # macOS install and maintenance
├── scripts/windows/                       # Windows install and maintenance
├── scripts/release/                       # Pinned dependency builds, packaging, and installer smoke tests
├── release/                               # Release version and pinned openPE commit
├── launchd/                               # macOS LaunchAgent templates
├── skills/codex-openpe-hotkey/            # Codex Skill
└── assets/readme/                         # README diagram source and export
```

</details>

<a id="en-contributing"></a>

### 🤝 Contributing

Issues and pull requests are welcome. After changing runtime code, run the platform build, project validation script, Codex plugin validator, and Skill validator. State whether a real Codex composer end-to-end test was completed.

<a id="en-license"></a>

### 📄 License

Released under the [MIT License](LICENSE).

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<a id="简体中文"></a>

## 简体中文

**中文项目名：Codex OpenPE 指令优化快捷键**

在 Codex 桌面输入框中选中提示词，按下全局快捷键，通过本地 [openPE](https://github.com/AoManoh/openpe) 服务优化指令。生成期间，输入框会直接显示动态进度；完成后，进度文字会被优化结果原地替换。

| 一眼概览 | 说明 |
| --- | --- |
| **触发方式** | macOS `Option+Q` · Windows `Alt+Q` · 支持自定义 |
| **交互位置** | 直接在 Codex 已选中的输入框文字中显示进度并替换结果 |
| **运行形态** | 无悬浮窗、无 Dock/任务栏图标、无菜单栏/系统托盘图标 |
| **本地链路** | 平台后台程序 → `127.0.0.1:18980` → openPE → OpenAI-compatible 网关 |
| **凭据存储** | macOS Keychain · Windows Credential Manager |
| **取消 / 撤回** | 生成时再次按优化快捷键可取消 · 完成后用 `Command+Z` / `Ctrl+Z` 恢复原指令 |

默认快捷键：

| 平台 | 默认值 | 可自定义 |
| --- | --- | --- |
| macOS 13+ | `Option+Q` | `Command`、`Control`、`Option`、`Shift` + 字母、数字或 `F1`–`F12` |
| Windows 10/11 | `Alt+Q` | `Ctrl`、`Alt`、`Shift`、`Win` + 字母、数字或 `F1`–`F12` |

<a id="zh-release-install"></a>

### 📦 从 Release 一键安装

前往 [GitHub Releases](https://github.com/ChrysFu/codex-openpe-hotkey/releases/latest)，下载与系统对应的安装包。安装包已内置固定版本的 `openpe-server`、Codex Plugin/Skill 和平台 Helper；普通用户不需要安装 Git、Go、Swift 或手动运行脚本。

| 平台 | 下载文件 | 安装步骤 |
| --- | --- | --- |
| **macOS Apple Silicon / Intel** | `Codex-OpenPE-Hotkey-0.5.1-macOS-universal.dmg` | 打开 DMG，双击 `OpenPE Hotkey.app`；应用会复制到 `~/Applications` 并启动配置向导 |
| **Windows x64** | `Codex-OpenPE-Hotkey-0.5.1-Windows-x64-Setup.exe` | 双击 EXE，按安装器提示完成当前用户安装；无需管理员权限 |

> [!WARNING]
> `v0.5.1` 没有 Apple Developer ID 或 Windows 代码签名证书。请只从本仓库的 GitHub Release 下载，并先核对同一 Release 中的 `.sha256` 文件。

<details>
<summary><strong>核对 SHA-256</strong></summary>

macOS（安装包与 `.sha256` 文件位于同一目录）：

```bash
shasum -a 256 -c Codex-OpenPE-Hotkey-0.5.1-macOS-universal.dmg.sha256
```

Windows PowerShell：

```powershell
Get-FileHash .\Codex-OpenPE-Hotkey-0.5.1-Windows-x64-Setup.exe -Algorithm SHA256
Get-Content .\Codex-OpenPE-Hotkey-0.5.1-Windows-x64-Setup.exe.sha256
```

两行哈希值必须完全一致。

</details>

#### macOS 首次打开

1. 如果 macOS 阻止启动，打开 **系统设置 → 隐私与安全性**，在“安全性”区域找到 `OpenPE Hotkey.app`，点击 **仍要打开**，验证后再次确认打开。
2. 在配置向导中填写 OpenAI-compatible API key、API base URL、模型和快捷键；默认快捷键为 `Option+Q`。API key 只会写入 macOS Keychain。
3. 点击 **Install**。向导会安装内置 Codex Plugin/Skill、创建后台 LaunchAgent、启动 openPE 并检查 `/healthz`。
4. 如果 Helper 尚未获得权限，请在 **系统设置 → 隐私与安全性 → 辅助功能** 中启用 `OpenPE Hotkey`。权限已可用时，向导不会重复打开该设置；未签名版本更新后仍可能需要重新授权一次。
5. 需要重新配置时运行：

   ```bash
   open -a "$HOME/Applications/OpenPE Hotkey.app" --args --setup
   ```
6. 完整卸载（包括 Plugin 与本机凭据）：

   ```bash
   /bin/bash "$HOME/Applications/OpenPE Hotkey.app/Contents/Resources/uninstall.sh" --remove-plugin --purge-secrets
   ```

#### Windows 首次打开

1. 如果 Microsoft Defender SmartScreen 阻止启动，选择 **更多信息 → 仍要运行**。
2. 安装完成后，WinForms 配置向导会自动打开。填写 API key、API base URL、模型和快捷键；默认快捷键为 `Alt+Q`。API key 只会写入 Windows Credential Manager。
3. 点击 **Install**。向导会安装内置 Codex Plugin/Skill、启动后台 Helper 与 openPE，并检查 `/healthz`；安装器同时创建当前用户的 Startup 快捷方式。
4. 需要重新配置时，从开始菜单打开 **Configure Codex OpenPE Hotkey**。
5. 卸载时使用 Windows 的“已安装的应用”或开始菜单中的 **Uninstall Codex OpenPE Hotkey**；卸载器会移除 Plugin、Startup、配置、日志和凭据。

两端完成后都必须在真实 Codex 输入框中选中一段提示词并按快捷键。看到输入框内动态进度，随后被优化结果原地替换，才表示最终配置成功。

<details>
<summary><strong>目录</strong></summary>

- [从 Release 一键安装](#zh-release-install)
- [核心能力](#zh-features)
- [输入框内进度演示](#zh-demo)
- [在 Codex 中快速使用](#zh-usage)
- [用户配置流程与注意事项](#zh-setup-flow)
- [自定义快捷键](#zh-hotkey)
- [工作方式](#zh-architecture)
- [组件与插件](#zh-components)
- [从源码安装与开发](#zh-getting-started)
- [配置参考](#zh-configuration)
- [安全边界](#zh-security)
- [故障排查](#zh-troubleshooting)
- [开发与验证](#zh-development)
- [项目结构](#zh-structure)
- [贡献](#zh-contributing)
- [许可证](#zh-license)

</details>

<a id="zh-features"></a>

### ⚡ 核心能力

| 输入体验 | 可靠性与安全 |
| --- | --- |
| **输入框内优化**：直接处理选区，不显示额外界面 | **选区所有权保护**：焦点、窗口或选区变化后停止错误注入 |
| **可见生成进度**：展示阶段、动画和已用秒数 | **失败恢复**：失败或超时尽力恢复原文，必要时回退到剪贴板 |
| **原地取消**：生成期间再次按同一快捷键即可取消 | **单步撤回**：一次 `Command+Z` / `Ctrl+Z` 恢复原来选中的指令 |
| **边界保留**：保留选区首尾空格及 LF/CRLF 换行 | **剪贴板所有权**：替换期间其他应用更新剪贴板时不会被旧快照覆盖 |
| **双平台快捷键**：Carbon 与 Win32 `RegisterHotKey` | **本地安全边界**：只连接不含内嵌凭据的 loopback endpoint，并使用 bearer token |
| **快捷键可自定义**：支持修饰键与字母、数字、功能键组合 | **Codex 插件工作流**：Skill 协助安装、诊断、验证和卸载 |
| **版本提醒**：每天最多检查一次 GitHub Release，不自动安装 | **可复现发布**：内置 openPE 固定到记录的上游 commit，并提供 SHA-256 |

<a id="zh-demo"></a>

输入框中的进度示例：

```text
[OpenPE ⠋] 正在优化 3s
[OpenPE ⠴] 仍在生成 20s
[OpenPE ⠧] 网络较慢 50s
```

<p align="center">
  <img src="assets/readme/inline-progress-demo.gif" alt="OpenPE 在完整 Codex 输入框内动态显示正在优化、仍在生成和网络较慢" width="100%" />
</p>

上方 GIF 在完整 Codex 输入框中加速展示了真实的三段进度状态。触发快捷键后，插件会在当前选区内直接更新动画符号、处理阶段和已用秒数；优化完成后，这段进度会被生成结果原地替换。因此无需查看悬浮窗，也能直观判断任务仍在生成还是网络响应较慢。

<p align="right">(<a href="#readme-top">返回顶部</a>)</p>

<a id="zh-usage"></a>

### 💡 在 Codex 中快速使用

1. 打开 Codex 桌面输入框。
2. 选中需要优化的完整提示词。
3. 按状态脚本显示的快捷键。默认值为 macOS `Option+Q`、Windows `Alt+Q`。
4. 保持 Codex 窗口和选区不变。
5. 等待输入框内的动态进度被优化结果替换。如需取消正在进行的生成，再按一次相同的优化快捷键；后台程序会停止请求，并且仅在仍拥有当前选区时恢复原文。
6. 如果希望撤回新生成的指令，请保持输入框处于焦点状态并按 `Command+Z`；Windows 用户按 `Ctrl+Z`，即可返回本次优化前所选中的原指令。

如果处理期间切换窗口或改变选区，后台程序会避免向错误位置写入，并在可能时恢复原文。选区首尾空格和换行会被保留。原地替换成功时，只有剪贴板仍属于本次事务才会恢复操作前的内容；无法安全写回时，优化结果会保留在剪贴板中。

<a id="zh-setup-flow"></a>

### 🧭 用户配置流程与注意事项

> [!IMPORTANT]
> 本项目不是需要写入 `~/.codex/config.toml` 的 MCP Server。Codex Plugin/Skill 负责发现和指导安装；真正的全局快捷键、输入框内进度和文字替换由平台 Helper 完成；提示词优化由本地 `openpe-server` 完成。

#### 可选流程：让 Codex Skill 协助源码配置

对普通用户，优先使用[从 Release 一键安装](#zh-release-install)。以下流程适合开发、诊断或希望由 Codex 操作源码脚本的用户。

1. 在终端中从公开 GitHub 仓库添加 Marketplace 并安装插件：

   ```bash
   codex plugin marketplace add ChrysFu/codex-openpe-hotkey --ref main
   codex plugin add codex-openpe-hotkey@codex-openpe-hotkey
   ```

2. 新建一个 Codex 任务，使新安装的 Skill 被当前任务发现，然后输入：

   ```text
   $codex-openpe-hotkey 帮我安装并验证当前系统的 OpenPE 快捷键
   ```

3. 允许该任务执行安装所需的本机操作。安装会访问 Keychain 或 Windows Credential Manager、用户级启动项、日志目录和应用安装目录；如果 Codex 使用受限沙箱，请在它请求时批准相应操作或使用“完全访问”。
4. 按 Skill 指引准备 `openpe-server`，并在本机安全提示中输入自己的 OpenAI-compatible API key。不要把 API key 粘贴到 Codex 对话、命令参数、README、Issue 或日志中。
5. 完成平台安装：macOS 首次运行稳定签名版本时需要授予一次辅助功能权限；Windows 使用 Windows PowerShell 5.1 和用户级 Startup 快捷方式，无需管理员权限，也不要在 WSL 或 PowerShell 7 中运行。
6. 运行平台状态脚本，并在真实 Codex 输入框中完成最终测试。只有输入框先显示动态进度、随后被优化结果替换，才算安装完成。

手动配置时，请先克隆仓库并在项目根目录执行[快速开始](#zh-getting-started)中的平台命令；通过 Skill 配置时，Skill 会自行解析已安装插件的目录，无需手动进入 Codex 插件缓存路径。

#### 配置前必读

| 项目 | 用户需要确认的事项 |
| --- | --- |
| **Codex 版本** | `codex plugin --help` 应能看到 `add`、`list` 和 `marketplace`；若没有，请先更新 Codex 桌面版 |
| **Codex 插件** | `codex plugin list` 应显示 `codex-openpe-hotkey@codex-openpe-hotkey` 为 `installed, enabled`，版本应与当前发布版一致（当前为 `0.5.1`） |
| **API key** | 只在本机脚本的安全提示中输入；macOS 保存到 Keychain，Windows 保存到 Credential Manager |
| **系统权限** | macOS 仅在 `scripts/status.sh` 报告 `accessibility: unavailable` 时添加并启用 `OpenPE Hotkey.app`；不要反复打开系统设置 |
| **快捷键冲突** | 若默认 `Option+Q` 或 `Alt+Q` 已被占用，请先改用其他带修饰键的组合，再重新检查状态 |
| **本地服务** | 状态脚本必须确认 Helper 正在运行、`/healthz` 正常、签名/后台启动配置有效 |
| **最终验收** | 必须在真实 Codex 输入框选中文字并按快捷键，确认动态进度出现且最终结果原地替换；CI 通过不能代替本机 UI 验收 |

> [!NOTE]
> macOS 已完成真实 Codex 输入框端到端验证。Windows 的构建和自动化自检由 GitHub Actions 覆盖，但每位 Windows 用户仍需在自己的 Codex 桌面版中完成 UI Automation 端到端测试。

<p align="right">(<a href="#readme-top">返回顶部</a>)</p>

<a id="zh-hotkey"></a>

### ⌨️ 自定义快捷键

快捷键不区分大小写，必须包含至少一个修饰键和一个普通按键。不允许无修饰键的 `Q`、重复修饰键或未支持的按键。

Release 用户可以重新打开平台配置向导并修改 **Hotkey** 字段：macOS 使用上方 `open ... --setup` 命令，Windows 从开始菜单打开配置工具。源码安装用户也可以使用以下命令。

macOS：

```bash
./scripts/install.sh --hotkey 'command+shift+p'
```

Windows：

```powershell
.\scripts\windows\configure.ps1 -HotKey "Ctrl+Shift+P"
```

支持的普通按键为 `A`–`Z`、`0`–`9`、`F1`–`F12`。若组合已被系统或其他应用占用，请更换组合并重新运行状态检查。再次运行安装脚本时，已有自定义快捷键会被保留。

<p align="right">(<a href="#readme-top">返回顶部</a>)</p>

<a id="zh-architecture"></a>

### 🏗️ 工作方式

<p align="center">
  <img src="assets/readme/architecture.png" alt="Codex OpenPE 架构图" width="100%" />
</p>

<p align="center"><sub>可编辑源文件：<a href="assets/readme/architecture.drawio">architecture.drawio</a></sub></p>

1. 用户在 Codex 输入框中选中文字并按下已配置的快捷键。
2. 平台后台程序确认前台应用、焦点与选区所有权，然后在原选区显示动态进度。
3. 后台程序携带本地 server token 请求 `127.0.0.1:18980` 上的 `openpe-server`。
4. `openpe-server` 调用用户配置的 OpenAI-compatible 网关和模型。
5. 若选区仍归本次请求所有，优化结果会原地替换进度文字；否则仅复制到剪贴板。

> [!NOTE]
> MCP 本身不能注册系统全局快捷键，也不能直接修改 Codex 原生输入框。本项目因此将 Codex 插件/Skill、平台后台程序和本地 openPE 服务分开实现。

<p align="right">(<a href="#readme-top">返回顶部</a>)</p>

<a id="zh-components"></a>

### 🧩 组件与插件

这不是单一 MCP 服务，而是一套各司其职的插件与桌面组件。Codex 插件负责工作流发现，平台后台程序负责系统快捷键和输入框选区，openPE 负责实际提示词优化。

| 组件 | 项目位置 | 职责 |
| --- | --- | --- |
| **Codex Marketplace** | [`.agents/plugins/marketplace.json`](.agents/plugins/marketplace.json) | 让其他用户从 GitHub 添加本仓库并发现插件 |
| **Codex Plugin** | [`.codex-plugin/plugin.json`](.codex-plugin/plugin.json) | 声明插件元数据、版本、能力和 Skill 目录 |
| **Codex Skill** | [`skills/codex-openpe-hotkey/SKILL.md`](skills/codex-openpe-hotkey/SKILL.md) | 指导 Codex 安装、配置、诊断、验证和卸载 |
| **macOS Helper** | [`Sources/CodexOpenPEHotkey/`](Sources/CodexOpenPEHotkey/) | Carbon 全局快捷键、Accessibility 选区操作和输入框内进度 |
| **Windows Helper** | [`windows/OpenPEHotkey.Windows.cs`](windows/OpenPEHotkey.Windows.cs) | Win32 快捷键、UI Automation、后台启动和进度替换 |
| **原生配置向导** | [`Sources/CodexOpenPEHotkey/SetupWindowController.swift`](Sources/CodexOpenPEHotkey/SetupWindowController.swift)、[`windows/SetupWizard.cs`](windows/SetupWizard.cs) | 安全收集本机配置、安装 Plugin/Skill、启动服务并执行健康检查 |
| **openPE Server** | [AoManoh/openpe](https://github.com/AoManoh/openpe) | 在本地提供提示词增强 API 并连接已配置模型网关 |

<p align="center">
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 5.9 or later" />
  <img src="https://img.shields.io/badge/.NET%20Framework-4.8-512BD4?style=for-the-badge&logo=dotnet&logoColor=white" alt=".NET Framework 4.8" />
  <img src="https://img.shields.io/badge/PowerShell-5.1-5391FE?style=for-the-badge&logo=powershell&logoColor=white" alt="Windows PowerShell 5.1" />
  <img src="https://img.shields.io/badge/GitHub%20Actions-macOS%20%2B%20Windows-2088FF?style=for-the-badge&logo=githubactions&logoColor=white" alt="GitHub Actions on macOS and Windows" />
</p>

> [!TIP]
> 只安装 Codex Plugin 会获得安装与诊断工作流；真正的系统全局快捷键仍由对应平台 Helper 注册。

<p align="right">(<a href="#readme-top">返回顶部</a>)</p>

<a id="zh-getting-started"></a>

### 🚀 从源码安装与开发

> [!NOTE]
> 本节面向开发者。Release 安装包已经内置 openPE、Plugin/Skill 和 Helper，普通用户无需执行以下构建步骤。

#### 1. 公共依赖

- Codex 或 ChatGPT 桌面版
- [Git](https://git-scm.com/)（克隆仓库或从远程 Git Marketplace 安装插件时）
- [Go 1.25+](https://go.dev/dl/)（从源码构建当前 openPE）
- 一个可用的 OpenAI-compatible API key、网关和模型

构建 `openpe-server`：

```bash
git clone https://github.com/AoManoh/openpe.git
cd openpe
go install ./cmd/openpe-server
```

默认输出位置：macOS 为 `~/go/bin/openpe-server`，Windows 为 `%USERPROFILE%\go\bin\openpe-server.exe`。

#### 2. 获取项目文件

使用 Git：

```bash
git clone https://github.com/ChrysFu/codex-openpe-hotkey.git
cd codex-openpe-hotkey
```

Windows PowerShell：

```powershell
git clone https://github.com/ChrysFu/codex-openpe-hotkey.git
Set-Location .\codex-openpe-hotkey
```

也可以在 GitHub 仓库页面选择 **Code → Download ZIP**，解压后在项目根目录打开终端。

#### 3. 从 GitHub 安装 Codex 插件

使用源码方式安装插件：

```bash
codex plugin marketplace add ChrysFu/codex-openpe-hotkey --ref main
codex plugin add codex-openpe-hotkey@codex-openpe-hotkey
```

新建一个 Codex 任务并调用：

```text
$codex-openpe-hotkey 帮我安装并验证当前系统的 OpenPE 快捷键
```

> [!IMPORTANT]
> 安装 Codex 插件只会提供安装和诊断工作流。全局快捷键仍需按下方步骤安装对应平台的后台程序。

#### 4A. Windows 安装

系统要求：Windows 10/11、Windows PowerShell 5.1、`.NET Framework 4.8`、Windows UI Automation。不要在 WSL 或 PowerShell 7 中运行。

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

.\scripts\windows\install.ps1 `
  -OpenPEServer "$env:USERPROFILE\go\bin\openpe-server.exe" `
  -BaseUrl "https://api.openai.com/v1" `
  -Model "gpt-5.4-mini"
```

脚本会安全提示输入 API key，并将它保存到 Windows Credential Manager。无需管理员权限。

核验：

```powershell
.\scripts\windows\status.ps1
```

状态必须同时确认 helper 正在运行、`health` 与 `authenticated info` 返回 HTTP 200，并且 Startup 快捷方式存在。

#### 4B. macOS 安装

系统要求：macOS 13+、Swift 5.9+、可执行的 `openpe-server`。

```bash
./scripts/configure.sh \
  --base-url https://api.openai.com/v1 \
  --model gpt-5.4-mini

./scripts/setup-local-signing.sh
./scripts/install.sh
```

`setup-local-signing.sh` 只需在每台 Mac 上运行一次。它会创建专用于本项目的本地代码签名证书和钥匙串，使应用更新后的辅助功能代码身份保持稳定。证书不上传、不包含 Apple Developer ID，也不用于发布或公证。

若 `openpe-server` 不在 `PATH` 或 `~/go/bin`：

```bash
./scripts/install.sh --openpe-server /absolute/path/to/openpe-server
```

首次使用该稳定签名安装时，在“系统设置 → 隐私与安全性 → 辅助功能”中添加并启用已安装的 `OpenPE Hotkey.app` 一次，然后运行：

```bash
./scripts/status.sh
```

只有状态输出中的 `accessibility: available` 才表示助手进程实际获得权限；系统设置中的开关外观本身不能作为验收依据。后续版本继续复用同一本地证书时，不需要因每次更新而重新授权。

<p align="right">(<a href="#readme-top">返回顶部</a>)</p>

<a id="zh-configuration"></a>

### ⚙️ 配置参考

| 配置 | 默认值 | 平台 | 用途 |
| --- | --- | --- | --- |
| `OPENPE_BASE_URL` / `BaseUrl` | 必填 | 双平台 | OpenAI-compatible 网关 |
| `OPENPE_MODEL` / `Model` | 必填 | 双平台 | 优化模型 |
| `OPENPE_LANGUAGE` / `Language` | `zh` | 双平台 | 优化结果语言 |
| `OPENPE_TIMEOUT` / `OpenPETimeout` | `60s` | 双平台 | openPE 上游超时 |
| `OPENPE_ENDPOINT` / `Endpoint` | `http://127.0.0.1:18980/v1/prompt-enhance` | 双平台 | 本地增强接口 |
| `OPENPE_HOTKEY_TIMEOUT_SECONDS` / `RequestTimeoutSeconds` | `75` | 双平台 | 快捷键客户端超时 |
| `OPENPE_HOTKEY` / `HotKey` | `Option+Q` / `Alt+Q` | macOS / Windows | 全局快捷键 |
| `OPENPE_ALLOWED_BUNDLE_IDS` | `com.openai.codex` | macOS | 允许响应的 bundle ID |
| `AllowedProcessNames` | `Codex,ChatGPT` | Windows | 允许响应的进程名 |
| `OPENPE_PROGRESS_LANGUAGE` / `ProgressLanguage` | `zh` | 双平台 | 输入框内进度语言 |
| `CODESIGN_IDENTITY` | 本地稳定身份或 `-` | macOS | 显式覆盖 macOS 签名身份；未设置时自动读取本地签名配置 |
| `CODESIGN_KEYCHAIN` | 本地专用钥匙串 | macOS | 与显式签名身份配套的可选钥匙串路径 |

Windows 更换网关、模型或 API key：

```powershell
.\scripts\windows\configure.ps1 `
  -BaseUrl "https://your-gateway.invalid/v1" `
  -Model "your-model"

.\scripts\windows\configure.ps1 -ReplaceApiKey
```

macOS 配置默认写入 `~/.config/openpe/.env`。可以为 `configure.sh` 和 `install.sh` 设置相同的 `OPENPE_CONFIG_DIR`，使用其他配置目录。

<a id="zh-security"></a>

### 🔒 安全边界

- 仅处理用户明确选中的文字，不读取未选中的输入框内容。
- 默认只响应 Codex/ChatGPT 允许列表中的桌面进程。
- API key 与 server token 分别保存在 macOS Keychain 或 Windows Credential Manager。
- 密钥不会写入仓库、JSON、`.env`、plist、快捷方式或命令行。
- 本地客户端只接受不含 URL 内嵌凭据的 loopback endpoint，并使用 bearer token 核验 `/v1/info`。
- 只有剪贴板 change counter/sequence number 仍属于本次替换事务时才恢复快照，不覆盖用户或其他应用后来复制的新内容。
- PID 停止操作会核对命令行或可执行路径，避免 PID 复用导致误停其他进程。

<a id="zh-troubleshooting"></a>

### 🩺 故障排查

| 现象 | 检查项 |
| --- | --- |
| 按快捷键无反应 | 运行平台状态脚本，检查快捷键是否被其他应用占用 |
| macOS 按 `Option+Q` 输入了 `œ` | 说明快捷键 Helper 未加载，按键事件直接进入了输入框。打开一次已经安装的 `OpenPE Hotkey.app`；v0.5.1 会自动重新加载两个 LaunchAgent，然后再次运行 `scripts/status.sh` |
| macOS 只响提示音 | 运行 `scripts/status.sh`，必须看到 `accessibility: available`，并确认 Codex 在前台且已选中文字 |
| 更新后反复失去辅助功能权限 | 运行一次 `scripts/setup-local-signing.sh` 后重新安装；不要再用 ad-hoc 签名覆盖应用 |
| Windows 只响提示音 | 检查实际进程名是否在 `AllowedProcessNames` 中 |
| 进度停止或恢复原文 | 检查本地服务健康、网关模型和请求超时配置 |
| 结果没有原地写入 | 焦点或选区所有权已变化；检查剪贴板中的优化结果 |
| 取消正在生成的任务 | 再按一次已配置的优化快捷键；程序不会额外安装 Escape 键监听器 |
| 撤回已经完成的优化 | 保持输入框焦点，macOS 按 `Command+Z`，Windows 按 `Ctrl+Z` |

日志位置：

```text
# macOS
~/Library/Logs/openpe-hotkey-error.log
~/Library/Logs/openpe-server-error.log

# Windows
%LOCALAPPDATA%\CodexOpenPEHotkey\hotkey-error.log
%LOCALAPPDATA%\CodexOpenPEHotkey\openpe-server.log
```

<a id="zh-development"></a>

### 🧪 开发与验证

macOS：

```bash
make validate
swift build -c release
```

Windows PowerShell：

```powershell
dotnet build .\windows\CodexOpenPEHotkey.Windows.csproj -c Release
dotnet build .\windows\CodexOpenPEHotkey.Setup.csproj -c Release
.\scripts\windows\validate.ps1
```

GitHub Actions 会分别在 macOS 和 Windows runner 上构建对应实现。Windows 执行干净安装、启动、健康检查和卸载 smoke test；macOS 验证 DMG 内容、Server 健康状态与隔离的卸载清理，不触碰 runner 或开发者正在使用的 LaunchAgent。工作流还会核对精确的 Release 产物集合，并发布 build provenance attestation。发布前仍必须在两个平台的真实 Codex 输入框中验证进度、取消、最终替换和撤回，因为托管 runner 无法替代交互式辅助功能或 UI Automation 会话。v0.5.0 的一手资料竞品研究见 [`docs/research/competitive-practices-2026-08.md`](docs/research/competitive-practices-2026-08.md)。

<a id="zh-structure"></a>

### 📂 项目结构

<details>
<summary>展开目录</summary>

```text
.
├── .agents/plugins/marketplace.json       # Codex Marketplace
├── .codex-plugin/plugin.json              # 插件清单
├── Sources/                               # macOS Swift 后台程序
├── Tests/CoreSelfTests/                   # macOS 核心自检
├── windows/                               # Windows .NET Framework 后台程序
├── installer/windows/                     # Windows Inno Setup 安装器
├── scripts/                               # macOS 安装和维护脚本
├── scripts/windows/                       # Windows 安装和维护脚本
├── scripts/release/                       # 固定依赖、打包和安装烟雾测试
├── release/                               # 发布版本和 openPE commit 锁定
├── launchd/                               # macOS LaunchAgent 模板
├── skills/codex-openpe-hotkey/            # Codex Skill
└── assets/readme/                         # README 架构图源文件与导出图
```

</details>

<a id="zh-contributing"></a>

### 🤝 贡献

欢迎提交问题和 Pull Request。修改运行时代码后，请执行对应平台构建、项目验证脚本、Codex 插件验证器和 Skill 验证器，并说明是否完成了真实 Codex 输入框端到端测试。

<a id="zh-license"></a>

### 📄 许可证

本项目使用 [MIT License](LICENSE)。

<p align="right">(<a href="#readme-top">返回顶部</a>)</p>

---
