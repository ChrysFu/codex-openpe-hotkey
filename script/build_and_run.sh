#!/usr/bin/env bash
set -euo pipefail

mode="${1:-run}"
project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app_name="OpenPE Hotkey Preview"
executable_name="OpenPEHotkeyPreview"
bundle_id="com.openpe.promptenhancer.hotkey.preview"
bundle="$project_root/dist/dev-preview/$app_name.app"
contents="$bundle/Contents"
resources="$contents/Resources"

pkill -x "$executable_name" >/dev/null 2>&1 || true

swift build --package-path "$project_root"
binary_dir="$(swift build --show-bin-path --package-path "$project_root")"

rm -rf "$bundle"
mkdir -p "$contents/MacOS" "$resources/CodexPlugin"
cp "$binary_dir/OpenPEHotkey" "$contents/MacOS/$executable_name"
cp "$project_root/config/Info.plist" "$contents/Info.plist"
cp "$project_root/assets/AppIcon.icns" "$resources/AppIcon.icns"
cp "$project_root/dist/openpe-server" "$resources/openpe-server"
cp -R "$project_root/.codex-plugin" "$resources/CodexPlugin/.codex-plugin"
cp -R "$project_root/.agents" "$resources/CodexPlugin/.agents"
cp -R "$project_root/skills" "$resources/CodexPlugin/skills"
chmod 755 "$contents/MacOS/$executable_name" "$resources/openpe-server"
/usr/bin/plutil -replace CFBundleExecutable -string "$executable_name" "$contents/Info.plist"
/usr/bin/plutil -replace CFBundleIdentifier -string "$bundle_id" "$contents/Info.plist"
/usr/bin/plutil -replace CFBundleDisplayName -string "$app_name" "$contents/Info.plist"
/usr/bin/codesign --force --deep --sign - "$bundle" >/dev/null

open_app() {
  /usr/bin/open -n "$bundle" --env OPENPE_PRESERVE_LEGACY_SERVER_AGENT=1
}

case "$mode" in
  run)
    open_app
    ;;
  --debug|debug)
    lldb -- "$contents/MacOS/$executable_name"
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$executable_name\""
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$bundle_id\""
    ;;
  --verify|verify)
    open_app
    sleep 1
    pgrep -x "$executable_name" >/dev/null
    ;;
  *)
    echo "usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2
    exit 2
    ;;
esac
