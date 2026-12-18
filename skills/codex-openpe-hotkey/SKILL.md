---
name: codex-openpe-hotkey
description: Install, configure, verify, diagnose, or uninstall the Codex OpenPE prompt-enhancement hotkey helper on macOS or Windows. Use when a user asks for Option+Q, Alt+Q, a custom prompt-enhancement shortcut inside the Codex desktop composer, inline generation progress, cancellation, Command+Z or Ctrl+Z undo, OpenPE local-server setup, hotkey troubleshooting, macOS Accessibility permission checks, Windows startup checks, or removal of this integration.
---

# Codex OpenPE Hotkey

## Overview

Operate the plugin's local desktop helper without exposing secrets or modifying unrelated Codex settings. The helper operates in allowed applications. With macOS attachment sensing enabled (default), the hotkey automatically sends linked document text or images to the configured provider. Use a blank composer with no attachments for text-only tests. It defaults to `com.openai.codex` on macOS and the `Codex` or `ChatGPT` process on Windows.

## Resolve Paths

Set `skill_dir` to the directory containing this `SKILL.md`, then resolve the plugin root as `skill_dir/../..`. For packaged installs with no bundled scripts, use the installed settings panel and the matching release source checkout for script-based checks. Use scripts from `<plugin-root>/scripts/`; do not guess cache paths or copy script bodies into shell commands.

## Select Platform

- On macOS, use the root `scripts/*.sh` tools. The default is `Option+Q`; pass `--hotkey <shortcut>` to `install.sh` to customize it.
- On Windows, use `scripts/windows/*.ps1`. The default is `Alt+Q`; pass `-HotKey <shortcut>` to `install.ps1` or `configure.ps1` to customize it.
- Stop with an unsupported-platform explanation on Linux. Do not try to run the desktop helper under WSL.

## Install

1. Read the root `README.md` before changing the installation.
2. For regular users, prefer the matching installer from the latest GitHub Release. It bundles the pinned `openpe-server`, Plugin/Skill, and Helper. On unsigned builds, follow the README's macOS **Open Anyway** or Windows SmartScreen **More info → Run anyway** steps; do not disable system-wide security controls.
3. Use the source scripts only for development, diagnosis, or when the user explicitly prefers source installation. Confirm the platform prerequisites and an executable `openpe-server` before using that path.
4. Preserve existing OpenPE and hotkey configuration unless the user explicitly requests reconfiguration. Do not reset a custom shortcut to its platform default during maintenance.
5. Never print, read back, log, or place API keys or bearer tokens on a command line.
6. On macOS source installations, run `scripts/configure.sh` when needed, run `scripts/setup-local-signing.sh` once, then run `scripts/install.sh`. Ask the user to authorize `OpenPE Hotkey` only after `scripts/status.sh` reports `accessibility: unavailable`; do not infer permission from the System Settings toggle alone.
7. On Windows source installations, run `scripts/windows/install.ps1`; it stores credentials in Windows Credential Manager and creates a per-user Startup shortcut. Do not request administrator elevation.
8. Require the installer health check or platform status script to pass, including the installed LaunchAgent/Startup target path. Then have the user select a harmless prompt in Codex, press the platform hotkey, keep Codex focused, and confirm the result replaces the selection after floating progress on macOS or inline progress on Windows.
9. Verify cancellation by starting another harmless enhancement and pressing the same configured hotkey again. The original text should return only while the helper still owns the selected range.
10. Verify undo after a completed enhancement: use `Command+Z` on macOS or `Ctrl+Z` on Windows and confirm the originally selected prompt, including its leading/trailing spaces and line endings, is restored in one step.

Do not claim completion before the real Codex composer test succeeds.

## Diagnose

Run `scripts/status.sh` on macOS or `scripts/windows/status.ps1` on Windows. Inspect only the platform's relevant OpenPE logs.

Run status checks with enough sandbox access for local loopback requests, LaunchAgent inspection, and macOS code-signing trust evaluation. If the execution environment returns `operation not permitted`, blocks `127.0.0.1`, or prevents Keychain-backed signature validation, label those checks `inconclusive in the current sandbox`; do not report the installed service or signature as failed solely from sandbox-denied probes. Confirm the same checks in the normal host environment before diagnosing a runtime failure.

- `~/Library/Logs/openpe-hotkey-error.log`
- `~/Library/Logs/openpe-server-error.log`

Interpret common results as follows:

- `accessibility: unavailable`: the running helper itself failed `AXIsProcessTrusted()`. If this is the first stable-signature install, remove the stale entry, add the installed app once in Accessibility settings, and restart the hotkey LaunchAgent. Do not repeatedly reopen System Settings.
- `frontmost application is not allowed`: keep Codex focused or adjust `OPENPE_ALLOWED_BUNDLE_IDS` intentionally.
- `inline selection changed`: the user moved the selection; on macOS the edit is cancelled; Windows can use the clipboard fallback.
- `enhancement request cancelled by hotkey`: the user pressed the configured enhancement shortcut again; this is an expected cancellation, not a service failure.
- `enhancement request failed`: verify local server health, gateway model availability, and the configured timeout.
- Repeated permission loss after rebuild: run `scripts/setup-local-signing.sh` and reinstall. Do not replace that identity with ad-hoc signatures during later updates.
- Windows helper not running: check the per-user Startup shortcut and `%LOCALAPPDATA%\CodexOpenPEHotkey\hotkey-error.log`.
- Stale LaunchAgent or Startup target: rerun the platform configuration/install flow so the startup entry points to the current formally installed app, not a DMG, development directory, or old version.
- Windows foreground application rejected: verify the actual executable name and update `AllowedProcessNames` intentionally with `configure.ps1`.
- Hotkey registration failure: the combination is invalid or already owned. Configure at least one supported modifier plus `A-Z`, `0-9`, or `F1-F12`, restart, and rerun the status check.

Never inspect or configure other agent applications unless the user explicitly includes them.

## Uninstall

Run `scripts/uninstall.sh` on macOS or `scripts/windows/uninstall.ps1` on Windows. Preserve shared OpenPE configuration and stored credentials by default. Use the platform purge-secrets option only when the user explicitly asks to remove credentials.

## Develop

After source changes, run `scripts/validate-project.sh`, `scripts/windows/validate.ps1` on Windows, the Codex plugin validator, and the Skill quick validator. Rebuild before repeating the real composer test. Do not alter a live installation merely to validate source code.
