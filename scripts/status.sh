#!/bin/bash
set -u

failed=0
user_domain="gui/$(id -u)"
hotkey_job_loaded=false

check_job() {
  local label="$1"
  if output="$(/bin/launchctl print "$user_domain/$label" 2>/dev/null)"; then
    hotkey_job_loaded=true
    state="$(printf '%s\n' "$output" | awk -F'= ' '/^[[:space:]]*state =/{print $2; exit}')"
    pid="$(printf '%s\n' "$output" | awk -F'= ' '/^[[:space:]]*pid =/{print $2; exit}')"
    echo "$label: state=${state:-unknown} pid=${pid:-none}"
  else
    echo "$label: not loaded"
  fi
}

check_job com.openpe.promptenhancer.hotkey

if health="$(/usr/bin/curl --fail --silent --show-error --max-time 5 http://127.0.0.1:18980/healthz 2>/dev/null)"; then
  echo "openpe-server health: $health"
else
  echo "openpe-server health: unavailable"
  failed=1
fi

hotkey_plist="$HOME/Library/LaunchAgents/com.openpe.promptenhancer.hotkey.plist"
hotkey_executable="$(/usr/bin/plutil -extract ProgramArguments.0 raw "$hotkey_plist" 2>/dev/null || true)"
case "$hotkey_executable" in
  "$HOME/Applications/OpenPE Hotkey.app/Contents/MacOS/OpenPEHotkey"|\
  "/Applications/OpenPE Hotkey.app/Contents/MacOS/OpenPEHotkey")
    echo "LaunchAgent target: current installed app"
    ;;
  "")
    echo "LaunchAgent target: unavailable"
    failed=1
    ;;
  *)
    echo "LaunchAgent target: stale or unsupported path: $hotkey_executable"
    failed=1
    ;;
esac
if [ -n "$hotkey_executable" ]; then
  app="$(/usr/bin/dirname "$(/usr/bin/dirname "$(/usr/bin/dirname "$hotkey_executable")")")"
else
  app="${OPENPE_APP_DIR:-$HOME/Applications}/OpenPE Hotkey.app"
fi
if [ -d "$app" ]; then
  if /usr/bin/codesign --verify --deep --strict "$app" 2>/dev/null; then
    echo "app signature: valid"
  else
    echo "app signature: invalid"
    failed=1
  fi
  ui_element="$(/usr/bin/plutil -extract LSUIElement raw "$app/Contents/Info.plist" 2>/dev/null || true)"
  echo "hidden UI agent: ${ui_element:-unknown}"
else
  echo "app bundle: missing at $app"
  failed=1
fi

helper_pid="$(/usr/bin/pgrep -x OpenPEHotkey | /usr/bin/head -n 1 || true)"
if [ -n "$helper_pid" ]; then
  echo "hotkey app process: running pid=$helper_pid"
elif [ "$hotkey_job_loaded" != true ]; then
  echo "hotkey app process: not running"
  failed=1
fi

configured_hotkey="$(/usr/bin/plutil -extract EnvironmentVariables.OPENPE_HOTKEY raw "$hotkey_plist" 2>/dev/null || true)"
echo "configured hotkey: ${configured_hotkey:-Option+Q (legacy default)}"

log_file="$HOME/Library/Logs/openpe-hotkey-diagnostics.log"
if [ ! -f "$log_file" ]; then
  log_file="$HOME/Library/Logs/openpe-hotkey-error.log"
fi
if [ -f "$log_file" ]; then
  log_is_current=true
  if [ -n "$helper_pid" ]; then
    process_start_text="$(/bin/ps -p "$helper_pid" -o lstart= 2>/dev/null || true)"
    process_start_epoch="$(LC_ALL=C /bin/date -j -f '%a %b %e %T %Y' "$process_start_text" +%s 2>/dev/null || true)"
    log_modified_epoch="$(/usr/bin/stat -f %m "$log_file" 2>/dev/null || true)"
    if [ -n "$process_start_epoch" ] && [ -n "$log_modified_epoch" ] &&
       [ "$log_modified_epoch" -lt "$process_start_epoch" ]; then
      log_is_current=false
    fi
  fi
  latest_state="$(/usr/bin/awk '
    /permission changed; accessibility=|started with .*accessibility=|accessibility permission unavailable|startup failed:/ { line=$0 }
    END { print line }
  ' "$log_file")"
  if [ "$log_is_current" != true ]; then
    echo "accessibility: not reported by the current app process"
    failed=1
  else case "$latest_state" in
    *"accessibility=available"*)
      echo "accessibility: available"
      ;;
    *"accessibility=unavailable"*|*"accessibility permission unavailable"*)
      echo "accessibility: unavailable"
      failed=1
      ;;
    *"startup failed:"*)
      echo "accessibility: helper startup failed"
      failed=1
      ;;
    *)
      echo "accessibility: not reported by the current helper"
      failed=1
      ;;
  esac
  fi
  echo "recent hotkey diagnostics:"
  tail -n 5 "$log_file"
else
  echo "accessibility: no helper diagnostics found"
  failed=1
fi

exit "$failed"
