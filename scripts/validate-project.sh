#!/bin/bash
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"

swift build
swift run CoreSelfTests
swiftc -emit-module -emit-library -module-name CodexOpenPEHotkeyCore \
  Sources/CodexOpenPEHotkeyCore/{FeedbackPhase,ProgressIndicator}.swift \
  -o .build/libCodexOpenPEHotkeyCore.dylib
swiftc -I .build -L .build -lCodexOpenPEHotkeyCore -Xlinker -rpath -Xlinker @executable_path \
  Sources/CodexOpenPEHotkey/FeedbackPanel.swift scripts/validate-feedback.swift -o .build/validate-feedback
.build/validate-feedback
swiftc Sources/CodexOpenPEHotkey/AttachmentSearch.swift scripts/validate-spotlight.swift -o .build/validate-spotlight
.build/validate-spotlight

for script in scripts/*.sh scripts/release/*.sh; do
  /bin/bash -n "$script"
done

/usr/bin/plutil -lint config/Info.plist launchd/*.plist
/usr/bin/jq -e '.name == "codex-openpe-hotkey" and .skills == "./skills/"' \
  .codex-plugin/plugin.json >/dev/null
/usr/bin/jq -e '
  .name == "codex-openpe-hotkey" and
  (.plugins | length) == 1 and
  .plugins[0].name == "codex-openpe-hotkey" and
  .plugins[0].source.source == "local" and
  .plugins[0].source.path == "./"
' .agents/plugins/marketplace.json >/dev/null

for windows_file in \
  windows/OpenPEHotkey.Windows.cs \
  windows/CodexOpenPEHotkey.Windows.csproj \
  windows/SetupWizard.cs \
  windows/CodexOpenPEHotkey.Setup.csproj \
  windows/Directory.Build.props \
  installer/windows/CodexOpenPEHotkey.iss \
  scripts/windows/install.ps1 \
  scripts/windows/configure.ps1 \
  scripts/windows/start.ps1 \
  scripts/windows/status.ps1 \
  scripts/windows/uninstall.ps1 \
  scripts/windows/validate.ps1 \
  scripts/windows/installer-uninstall.ps1 \
  scripts/release/build-openpe.ps1 \
  scripts/release/package-windows.ps1 \
  scripts/release/smoke-windows.ps1; do
  if [ ! -f "$windows_file" ]; then
    echo "Missing Windows component: $windows_file" >&2
    exit 1
  fi
done

release_version="$(tr -d '[:space:]' < release/version.txt)"
plugin_version="$(/usr/bin/jq -r '.version' .codex-plugin/plugin.json)"
plist_version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw config/Info.plist)"
if [ "$release_version" != "$plugin_version" ] || [ "$release_version" != "$plist_version" ]; then
  echo "Release version mismatch: release=$release_version plugin=$plugin_version plist=$plist_version" >&2
  exit 1
fi
for versioned_file in \
  Sources/CodexOpenPEHotkey/ReleaseInstaller.swift \
  windows/CodexOpenPEHotkey.Windows.csproj \
  windows/CodexOpenPEHotkey.Setup.csproj \
  windows/OpenPEHotkey.Windows.cs \
  installer/windows/CodexOpenPEHotkey.iss; do
  if ! /usr/bin/grep -Fq "$release_version" "$versioned_file"; then
    echo "Release version $release_version is missing from $versioned_file" >&2
    exit 1
  fi
done

openai_key_pattern='s''k-[A-Za-z0-9_-]{20,}'
hardcoded_api_key_pattern="OPENPE_API_KEY[[:space:]]*=[[:space:]]*['\"]?[A-Za-z0-9_-]{20,}"

if grep -rEIl --exclude-dir=.build --exclude-dir=.git --exclude-dir=dist --exclude-dir=.readme-architect --exclude=validate-project.sh \
  "($openai_key_pattern|$hardcoded_api_key_pattern)" .; then
  echo "Potential secret found" >&2
  exit 1
fi

if grep -rEIl --exclude-dir=.build --exclude-dir=.git --exclude-dir=dist --exclude-dir=.readme-architect --exclude=validate-project.sh '\[TODO:' .; then
  echo "Placeholder TODO markers remain" >&2
  exit 1
fi

if grep -Eq '/usr/bin/security find-generic-password' scripts/openpe-server-launcher.sh ||
   grep -Eq 'bootstrapServerAgent' Sources/CodexOpenPEHotkey/ReleaseInstaller.swift; then
  echo "The model server must run as an app child process without a server LaunchAgent or security CLI." >&2
  exit 1
fi

if grep -Eq 'server_token_service|com\.openpe\.promptenhancer\.server-token' \
     scripts/install.sh scripts/configure.sh; then
  echo "Source installation must keep the local server token out of Keychain." >&2
  exit 1
fi

if grep -Eq 'onChange\(of: model\.baseURL\)' Sources/CodexOpenPEHotkey/Dashboard.swift ||
   sed -n '/func baseURLDidChange/,/^    }/p' Sources/CodexOpenPEHotkey/Dashboard.swift |
     grep -Eq 'storedAPIKey'; then
  echo "Editing the API base URL must not synchronously query Keychain." >&2
  exit 1
fi

if sed -n '/private func ensureServerRunning/,/^    }/p' Sources/CodexOpenPEHotkey/AppDelegate.swift |
     grep -Eq 'requiresSetup|storedAPIKey|KeychainStore' ||
   sed -n '/private func refreshServerHealth/,/^    }/p' Sources/CodexOpenPEHotkey/AppDelegate.swift |
     grep -Eq 'requiresSetup|storedAPIKey|KeychainStore'; then
  echo "Periodic model-service health checks must not access Keychain." >&2
  exit 1
fi

if ! sed -n '/func applicationDidFinishLaunching/,/^    }/p' Sources/CodexOpenPEHotkey/AppDelegate.swift |
     grep -Eq 'activateExistingInstanceIfNeeded' ||
   grep -Eq 'arguments = \["-n", installedBundleURL\.path' Sources/CodexOpenPEHotkey/ReleaseInstaller.swift; then
  echo "The macOS app must reuse an existing instance instead of spawning duplicate credential readers." >&2
  exit 1
fi

if sed -n '/static var currentConfiguration/,/^    }/p' Sources/CodexOpenPEHotkey/ReleaseInstaller.swift |
     grep -Eq 'KeychainStore\.string'; then
  echo "Opening Settings must inspect credential availability without reading Keychain secret data." >&2
  exit 1
fi

if grep -Eq 'serverTokenService|KeychainStore' \
     Sources/CodexOpenPEHotkey/HotKeyController.swift \
     Sources/CodexOpenPEHotkey/OpenPEServerController.swift; then
  echo "The local server token must not use the login Keychain." >&2
  exit 1
fi

if sed -n '/init()/,/^    }/p' Sources/CodexOpenPEHotkey/Dashboard.swift |
     grep -Eq 'fetchModels|storedAPIKey\(' ||
   sed -n '/private func startProcess/,/^    }/p' Sources/CodexOpenPEHotkey/OpenPEServerController.swift |
     grep -Eq 'storedAPIKey\(';
then
  echo "App startup must not trigger an interactive Keychain read." >&2
  exit 1
fi

if ! grep -Eq 'noninteractiveFailures\.contains' Sources/CodexOpenPEHotkey/KeychainStore.swift ||
   ! grep -Eq '/usr/bin/open "\$bundle" --args --setup' scripts/install.sh ||
   grep -Eq 'bootstrap_agent com\.openpe\.promptenhancer\.hotkey' scripts/install.sh; then
  echo "Source installs and denied noninteractive credential reads must not restart prompt loops." >&2
  exit 1
fi

if ! grep -Eq 'app-v2.*provider\.rawValue' Sources/CodexOpenPEHotkey/ReleaseInstaller.swift; then
  echo "New API keys must use an app-owned service instead of updating legacy CLI items." >&2
  exit 1
fi

if sed -n '/static func storedAPIKeyWithoutUserInteraction/,/^    }/p' \
     Sources/CodexOpenPEHotkey/ReleaseInstaller.swift |
     grep -Eq 'legacy|apiKeyService, account'; then
  echo "Automatic startup must never read legacy Keychain credentials." >&2
  exit 1
fi

if ! grep -Eq 'resetAccessibilityPermission' Sources/CodexOpenPEHotkey/ReleaseInstaller.swift ||
   ! grep -Eq 'openpe-hotkey-diagnostics\.log' Sources/CodexOpenPEHotkey/Diagnostics.swift; then
  echo "The app must repair stale Accessibility grants and persist foreground diagnostics." >&2
  exit 1
fi

if ! grep -Eq 'CODESIGN_IDENTITY' scripts/release/package-macos.sh; then
  echo "The macOS packager must support an explicit stable signing identity." >&2
  exit 1
fi

if ! grep -Eq 'scripts/setup-local-signing\.sh' scripts/install.sh ||
   ! grep -Eq 'process_start_epoch' scripts/status.sh; then
  echo "Source installs must create a stable identity and status must reject stale diagnostics." >&2
  exit 1
fi

if ! grep -Eq 'verifyPromptEnhancement' Sources/CodexOpenPEHotkey/ReleaseInstaller.swift; then
  echo "Saving configuration must verify a real optimized prompt through the local endpoint." >&2
  exit 1
fi

if ! grep -Eq 'maximumLogSize' Sources/CodexOpenPEHotkey/Diagnostics.swift ||
   ! grep -Eq 'posixPermissions: 0o600' Sources/CodexOpenPEHotkey/Diagnostics.swift; then
  echo "Persistent diagnostics must be size-limited and private." >&2
  exit 1
fi

echo "Project validation passed"
