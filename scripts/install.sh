#!/bin/bash
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
app_parent="${OPENPE_APP_DIR:-$HOME/Applications}"
config_dir="${OPENPE_CONFIG_DIR:-$HOME/.config/openpe}"
config_file="$config_dir/.env"
openpe_server_bin="${OPENPE_SERVER_BIN:-}"
codesign_identity="${CODESIGN_IDENTITY:--}"
codesign_keychain="${CODESIGN_KEYCHAIN:-}"
local_signing_environment="${OPENPE_LOCAL_SIGNING_ENV:-$HOME/Library/Application Support/CodexOpenPEHotkey/signing/local-signing.env}"
hotkey=""

usage() {
  echo "Usage: $0 [--openpe-server PATH] [--app-dir PATH] [--hotkey SHORTCUT]"
}

require_value() {
  if [ "$#" -lt 2 ] || [ -z "$2" ]; then
    echo "Missing value for $1" >&2
    exit 2
  fi
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --openpe-server)
      require_value "$@"
      openpe_server_bin="$2"
      shift 2
      ;;
    --app-dir)
      require_value "$@"
      app_parent="$2"
      shift 2
      ;;
    --hotkey)
      require_value "$@"
      hotkey="$2"
      shift 2
      ;;
    --no-open-settings)
      # Retained as a no-op for compatibility with earlier releases.
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

validate_hotkey() {
  local shortcut="$1"
  local normalized
  local modifier_count=0
  local key_count=0
  local part
  local canonical_part
  local seen=","
  local -a parts
  normalized="$(printf '%s' "$shortcut" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"
  IFS='+' read -r -a parts <<< "$normalized"
  if [ "${#parts[@]}" -lt 2 ]; then
    return 1
  fi
  for part in "${parts[@]}"; do
    case "$part" in
      cmd|command) canonical_part="command" ;;
      ctrl|control) canonical_part="control" ;;
      alt|opt|option) canonical_part="option" ;;
      shift) canonical_part="shift" ;;
      [a-z]|[0-9]|f[1-9]|f1[0-2]) canonical_part="$part" ;;
      *) return 1 ;;
    esac
    case "$seen" in
      *",$canonical_part,"*) return 1 ;;
    esac
    seen="${seen}${canonical_part},"
    case "$canonical_part" in
      command|control|option|shift)
        modifier_count=$((modifier_count + 1))
        ;;
      [a-z]|[0-9]|f[1-9]|f1[0-2])
        key_count=$((key_count + 1))
        ;;
    esac
  done
  [ "$modifier_count" -ge 1 ] && [ "$key_count" -eq 1 ]
}

if [ "$(uname -s)" != "Darwin" ]; then
  echo "This hotkey helper requires macOS" >&2
  exit 1
fi

for command_name in swift codesign launchctl plutil security curl openssl open; do
  if ! command -v "$command_name" >/dev/null 2>&1; then
    echo "Missing required command: $command_name" >&2
    exit 1
  fi
done

if [ -z "$hotkey" ]; then
  existing_hotkey_plist="$HOME/Library/LaunchAgents/com.openpe.promptenhancer.hotkey.plist"
  hotkey="$(/usr/bin/plutil -extract EnvironmentVariables.OPENPE_HOTKEY raw "$existing_hotkey_plist" 2>/dev/null || true)"
  hotkey="${hotkey:-option+q}"
fi
if ! validate_hotkey "$hotkey"; then
  echo "Invalid hotkey: $hotkey" >&2
  echo "Use at least one of Command/Control/Option/Shift plus A-Z, 0-9, or F1-F12." >&2
  exit 2
fi

if [ -z "$openpe_server_bin" ]; then
  openpe_server_bin="$(command -v openpe-server 2>/dev/null || true)"
fi
if [ -z "$openpe_server_bin" ] && [ -x "$HOME/go/bin/openpe-server" ]; then
  openpe_server_bin="$HOME/go/bin/openpe-server"
fi
if [ -z "$openpe_server_bin" ] || [ ! -x "$openpe_server_bin" ]; then
  echo "openpe-server was not found. Install it from https://github.com/AoManoh/openpe" >&2
  echo "Then rerun with --openpe-server /absolute/path/to/openpe-server" >&2
  exit 1
fi
openpe_server_bin="$(cd "$(dirname "$openpe_server_bin")" && pwd)/$(basename "$openpe_server_bin")"

if [ "$codesign_identity" = "-" ] && [ ! -f "$local_signing_environment" ]; then
  "$project_root/scripts/setup-local-signing.sh"
fi

if [ "$codesign_identity" = "-" ] && [ -f "$local_signing_environment" ]; then
  # This file contains paths and an identity name only; the password stays in a 0600 file.
  # shellcheck disable=SC1090
  source "$local_signing_environment"
  codesign_identity="${OPENPE_CODESIGN_IDENTITY:?Missing OPENPE_CODESIGN_IDENTITY}"
  codesign_keychain="${OPENPE_CODESIGN_KEYCHAIN:?Missing OPENPE_CODESIGN_KEYCHAIN}"
  codesign_password_file="${OPENPE_CODESIGN_PASSWORD_FILE:?Missing OPENPE_CODESIGN_PASSWORD_FILE}"
  if [ ! -f "$codesign_keychain" ] || [ ! -f "$codesign_password_file" ]; then
    echo "Local signing configuration is incomplete: $local_signing_environment" >&2
    exit 1
  fi
  IFS= read -r codesign_password < "$codesign_password_file"
  /usr/bin/security unlock-keychain -p "$codesign_password" "$codesign_keychain"
  unset codesign_password
  if ! /usr/bin/security find-identity -p codesigning -v "$codesign_keychain" 2>/dev/null |
       /usr/bin/grep -Fq "\"$codesign_identity\""; then
    echo "Stable signing identity is unavailable: $codesign_identity" >&2
    exit 1
  fi
fi

swift build -c release --package-path "$project_root"
binary_dir="$(swift build -c release --show-bin-path --package-path "$project_root")"
source_binary="$binary_dir/OpenPEHotkey"
if [ ! -x "$source_binary" ]; then
  echo "Build succeeded but OpenPEHotkey was not found at $source_binary" >&2
  exit 1
fi

bundle="$app_parent/OpenPE Hotkey.app"
staging_root="$(mktemp -d)"
trap 'rm -rf "$staging_root"' EXIT
staged_bundle="$staging_root/OpenPE Hotkey.app"
resources="$staged_bundle/Contents/Resources"
mkdir -p "$staged_bundle/Contents/MacOS" "$resources/CodexPlugin"
cp "$source_binary" "$staged_bundle/Contents/MacOS/OpenPEHotkey"
cp "$project_root/config/Info.plist" "$staged_bundle/Contents/Info.plist"
cp "$project_root/assets/AppIcon.icns" "$resources/AppIcon.icns"
cp "$openpe_server_bin" "$resources/openpe-server"
cp -R "$project_root/.codex-plugin" "$resources/CodexPlugin/.codex-plugin"
cp -R "$project_root/.agents" "$resources/CodexPlugin/.agents"
cp -R "$project_root/skills" "$resources/CodexPlugin/skills"
chmod 755 "$staged_bundle/Contents/MacOS/OpenPEHotkey"
chmod 755 "$resources/openpe-server"
if [ -n "$codesign_keychain" ]; then
  /usr/bin/codesign --force --deep --sign "$codesign_identity" --keychain "$codesign_keychain" "$staged_bundle"
else
  /usr/bin/codesign --force --deep --sign "$codesign_identity" "$staged_bundle"
fi
/usr/bin/codesign --verify --deep --strict "$staged_bundle"

# Build an upgrade candidate without touching the running app or login settings.
if [ "${OPENPE_STAGE_ONLY:-0}" = 1 ]; then
  mkdir -p "$app_parent"
  [ ! -e "$bundle" ] || exit 1
  mv "$staged_bundle" "$bundle"
  exit 0
fi

user_domain="gui/$(id -u)"
/bin/launchctl bootout "$user_domain/com.openpe.promptenhancer.hotkey" >/dev/null 2>&1 || true
/bin/launchctl bootout "$user_domain/com.openpe.promptenhancer.server" >/dev/null 2>&1 || true

mkdir -p "$app_parent"
if [ -e "$bundle" ]; then
  backup="$HOME/.Trash/OpenPE-Hotkey-before-update-$(date +%Y%m%d-%H%M%S).app"
  mv "$bundle" "$backup"
  echo "Previous app moved to $backup"
fi
mv "$staged_bundle" "$bundle"
trap - EXIT
rm -rf "$staging_root"

support_dir="$HOME/Library/Application Support/CodexOpenPEHotkey"
logs_dir="$HOME/Library/Logs"
launch_agents_dir="$HOME/Library/LaunchAgents"
mkdir -p "$support_dir" "$logs_dir" "$launch_agents_dir"
chmod 700 "$support_dir"
server_token_file="$support_dir/server-token"
if [ ! -s "$server_token_file" ]; then
  temporary_token_file="$(mktemp "$support_dir/server-token.XXXXXX")"
  /usr/bin/openssl rand -hex 32 > "$temporary_token_file"
  chmod 600 "$temporary_token_file"
  mv "$temporary_token_file" "$server_token_file"
fi
hotkey_plist="$launch_agents_dir/com.openpe.promptenhancer.hotkey.plist"
cp "$project_root/launchd/com.openpe.promptenhancer.hotkey.plist" "$hotkey_plist"

/usr/libexec/PlistBuddy -c "Set :ProgramArguments:0 $bundle/Contents/MacOS/OpenPEHotkey" "$hotkey_plist"
/usr/libexec/PlistBuddy -c "Add :ProgramArguments:1 string --background" "$hotkey_plist" 2>/dev/null || \
  /usr/libexec/PlistBuddy -c "Set :ProgramArguments:1 --background" "$hotkey_plist"
/usr/bin/plutil -replace EnvironmentVariables.OPENPE_HOTKEY -string "$hotkey" "$hotkey_plist"
/usr/bin/plutil -replace StandardOutPath -string "$logs_dir/openpe-hotkey.log" "$hotkey_plist"
/usr/bin/plutil -replace StandardErrorPath -string "$logs_dir/openpe-hotkey-error.log" "$hotkey_plist"
/usr/bin/plutil -lint "$hotkey_plist" >/dev/null
if [ "$(/usr/bin/plutil -extract ProgramArguments raw "$hotkey_plist")" != 2 ] ||
   [ "$(/usr/bin/plutil -extract ProgramArguments.0 raw "$hotkey_plist")" != "$bundle/Contents/MacOS/OpenPEHotkey" ]; then
  echo "Invalid ProgramArguments in $hotkey_plist" >&2
  exit 1
fi

/usr/bin/open "$bundle" --args --setup

if [ "$codesign_identity" = "-" ]; then
  echo "The app uses an explicitly requested ad-hoc signature."
else
  echo "Signing identity: $codesign_identity"
fi

echo "Installed $bundle"
echo "Configured hotkey: $hotkey"
echo "OpenPE Hotkey was opened so credentials and settings can be confirmed by the installed app."
echo "Click Save once, then run scripts/status.sh to verify the helper and Accessibility state."
