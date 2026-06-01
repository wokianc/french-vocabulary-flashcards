#!/usr/bin/env bash
set -u

# Codex ECC Menu - one-file launcher for macOS / Linux
# Keep this file in the project root. It embeds the ECC runtime scripts.

resolve_self() {
  local source="${BASH_SOURCE[0]}"
  while [ -h "$source" ]; do
    local dir
    dir="$(cd -P "$(dirname "$source")" >/dev/null 2>&1 && pwd)"
    source="$(readlink "$source")"
    [[ "$source" != /* ]] && source="$dir/$source"
  done
  local dir
  dir="$(cd -P "$(dirname "$source")" >/dev/null 2>&1 && pwd)"
  printf '%s/%s\n' "$dir" "$(basename "$source")"
}

SCRIPT_PATH="$(resolve_self)"
ROOT="$(cd -P "$(dirname "$SCRIPT_PATH")" >/dev/null 2>&1 && pwd)"
RUNTIME="${TMPDIR:-/tmp}/codex-ecc-menu-runtime"
PSH="${POWERSHELL_EXE:-}"

prepend_path_if_dir() {
  local dir="$1"
  if [ ! -d "$dir" ]; then
    return 0
  fi
  case ":${PATH:-}:" in
    *":$dir:"*) ;;
    *) PATH="$dir:${PATH:-}" ;;
  esac
}

ensure_tool_path() {
  prepend_path_if_dir "$HOME/.local/bin"
  prepend_path_if_dir "$HOME/.codex/ecc-tools/powershell"
  prepend_path_if_dir "/opt/homebrew/bin"
  prepend_path_if_dir "/usr/local/bin"
  prepend_path_if_dir "/usr/bin"
  export PATH
}

is_powershell_7() {
  local candidate="$1"
  local major=""
  if [ -z "$candidate" ]; then
    return 1
  fi
  major="$("$candidate" -NoLogo -NoProfile -Command '$PSVersionTable.PSVersion.Major' 2>/dev/null | tr -d '\r' | sed -n '1p')" || return 1
  case "$major" in
    ''|*[!0-9]*) return 1 ;;
    *) [ "$major" -ge 7 ] ;;
  esac
}

print_powershell_help() {
  echo "[ERROR] PowerShell 7+ (pwsh) was not found."
  case "$(uname -s 2>/dev/null || printf unknown)" in
    Darwin)
      echo "[FIX] The Windows BAT can use built-in Windows PowerShell; macOS does not ship pwsh."
      echo "      Install PowerShell 7 for macOS, then rerun this menu."
      if command -v brew >/dev/null 2>&1; then
        echo "      brew install powershell"
      else
        echo "      Homebrew was not found on this Mac."
        echo "      Install Homebrew, then run: brew install powershell"
        echo "      Or install the macOS .pkg from:"
        echo "      https://learn.microsoft.com/powershell/scripting/install/install-powershell-on-macos"
      fi
      ;;
    Linux)
      echo "[FIX] Install PowerShell 7 for your Linux distribution, then rerun this menu."
      echo "      https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-linux"
      ;;
    *)
      echo "[FIX] Install PowerShell 7, then rerun this menu."
      ;;
  esac
  echo "[INFO] If pwsh is already installed in a custom location, run:"
  echo "       POWERSHELL_EXE=/path/to/pwsh ./ECC_MENU.sh"
}

find_powershell() {
  ensure_tool_path
  if [ -n "${PSH}" ] && command -v "${PSH}" >/dev/null 2>&1 && is_powershell_7 "${PSH}"; then
    return 0
  fi
  local candidate
  for candidate in \
    "$(command -v pwsh 2>/dev/null || true)" \
    "$HOME/.local/bin/pwsh" \
    "$HOME/.codex/ecc-tools/powershell/pwsh" \
    "/opt/homebrew/bin/pwsh" \
    "/usr/local/bin/pwsh" \
    "/usr/local/microsoft/powershell/7/pwsh" \
    "$(command -v powershell 2>/dev/null || true)"; do
    if [ -n "$candidate" ] && [ -x "$candidate" ] && is_powershell_7 "$candidate"; then
      PSH="$candidate"
      return 0
    fi
  done
  print_powershell_help
  return 1
}

extract_payload() {
  find_powershell || return 1
  export ECC_MENU_SCRIPT="$SCRIPT_PATH"
  export ECC_RUNTIME="$RUNTIME"
  "${PSH}" -NoLogo -NoProfile -Command '
$ErrorActionPreference = "Stop"
$self = $env:ECC_MENU_SCRIPT
$dest = $env:ECC_RUNTIME
$text = [IO.File]::ReadAllText($self, [Text.Encoding]::UTF8)
$begin = "-----BEGIN ECC_PAYLOAD_ZIP_BASE64-----"
$end = "-----END ECC_PAYLOAD_ZIP_BASE64-----"
$s = $text.LastIndexOf($begin)
$e = $text.LastIndexOf($end)
if ($s -lt 0 -or $e -lt 0 -or $e -le $s) { throw "Embedded ECC payload was not found." }
$b64 = $text.Substring($s + $begin.Length, $e - $s - $begin.Length) -replace "\s", ""
$zip = Join-Path ([IO.Path]::GetTempPath()) ("ecc-menu-payload-" + [guid]::NewGuid().ToString() + ".zip")
[IO.File]::WriteAllBytes($zip, [Convert]::FromBase64String($b64))
if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Recurse -Force }
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Expand-Archive -LiteralPath $zip -DestinationPath $dest -Force
Remove-Item -LiteralPath $zip -Force
'
}

ensure_runtime() {
  if [ -f "$RUNTIME/scripts/common.ps1" ]; then
    find_powershell || return 1
    return 0
  fi
  echo "[INFO] Preparing embedded ECC runtime..."
  extract_payload
}

run_project_script() {
  local script="$1"
  if [ -f "$ROOT/scripts/$script" ]; then
    find_powershell || return 1
    (cd "$ROOT" && "${PSH}" -NoLogo -NoProfile -File "$ROOT/scripts/$script" -ProjectRoot "$ROOT")
    return $?
  fi
  ensure_runtime || return 1
  if [ ! -f "$RUNTIME/scripts/$script" ]; then
    echo "[ERROR] Missing runtime script: $RUNTIME/scripts/$script"
    return 1
  fi
  (cd "$ROOT" && "${PSH}" -NoLogo -NoProfile -File "$RUNTIME/scripts/$script" -ProjectRoot "$ROOT")
}

run_global_script() {
  local script="$1"
  if [ -f "$ROOT/scripts/$script" ]; then
    find_powershell || return 1
    (cd "$ROOT" && "${PSH}" -NoLogo -NoProfile -File "$ROOT/scripts/$script")
    return $?
  fi
  ensure_runtime || return 1
  if [ ! -f "$RUNTIME/scripts/$script" ]; then
    echo "[ERROR] Missing runtime script: $RUNTIME/scripts/$script"
    return 1
  fi
  (cd "$ROOT" && "${PSH}" -NoLogo -NoProfile -File "$RUNTIME/scripts/$script")
}

print_result() {
  local code="$1"
  if [ "$code" = "0" ]; then
    echo "[OK] Completed successfully."
  elif [ "$code" = "2" ]; then
    echo "[WARN] Completed with warnings or action recommended. Check the messages above."
  else
    echo "[ERROR] Exit code: $code"
  fi
}

pause_menu() {
  printf '\nPress Enter to return to menu... '
  IFS= read -r _unused || true
}

dispatch() {
  local cmd="${1:-}"
  case "$cmd" in
    install) run_global_script "install_global_ecc_for_codex.ps1" ;;
    link) run_project_script "link_project_to_ecc.ps1" ;;
    resolve) run_project_script "resolve_ecc_for_current_machine.ps1" ;;
    check) run_project_script "check_project_and_ecc.ps1" ;;
    daily) run_daily ;;
    setup) run_first_time_setup ;;
    check-update) run_global_script "check_ecc_update.ps1" ;;
    update) run_global_script "update_global_ecc.ps1" ;;
    move-old) move_old_root_launchers ;;
    *) echo "[ERROR] Unknown command: $cmd"; return 1 ;;
  esac
}

run_daily() {
  echo
  echo "[STEP] Resolve ECC path for this computer"
  dispatch resolve
  local code=$?
  if [ "$code" != "0" ] && [ "$code" != "2" ]; then return "$code"; fi
  echo
  echo "[STEP] Check project and ECC status"
  dispatch check
}

run_first_time_setup() {
  echo
  echo "[STEP] Install / update shared Codex skills / ECC"
  dispatch install
  local code=$?
  if [ "$code" != "0" ] && [ "$code" != "2" ]; then return "$code"; fi
  echo
  echo "[STEP] Link this project for this computer"
  dispatch link
  code=$?
  if [ "$code" != "0" ] && [ "$code" != "2" ]; then return "$code"; fi
  echo
  echo "[STEP] Resolve ECC path for this computer"
  dispatch resolve
  code=$?
  if [ "$code" != "0" ] && [ "$code" != "2" ]; then return "$code"; fi
  echo
  echo "[STEP] Check project and ECC status"
  dispatch check
}

move_old_root_launchers() {
  local archive="$ROOT/.ecc_old_launchers"
  mkdir -p "$archive"
  local files=(
    "CHECK_THIS_PROJECT_AND_ECC.bat"
    "INSTALL_GLOBAL_ECC_FOR_CODEX_ADMIN.bat"
    "LINK_THIS_PROJECT_TO_ECC.bat"
    "RESOLVE_THIS_MACHINE_ECC.bat"
    "UPDATE_GLOBAL_ECC_FOR_CODEX_ADMIN.bat"
    "CHECK_THIS_PROJECT_AND_ECC.sh"
    "INSTALL_GLOBAL_ECC_FOR_CODEX.sh"
    "LINK_THIS_PROJECT_TO_ECC.sh"
    "RESOLVE_THIS_MACHINE_ECC.sh"
  )
  local f
  for f in "${files[@]}"; do
    if [ -f "$ROOT/$f" ]; then
      echo "[MOVE] $f -> .ecc_old_launchers/$f"
      mv -f "$ROOT/$f" "$archive/$f"
    fi
  done
  echo "[OK] Old ECC launcher BAT/SH files were moved aside if they existed."
  echo "[INFO] ECC_MENU.bat, ECC_MENU.sh, APP launchers, and APP files were not touched."
}

show_menu() {
  clear 2>/dev/null || true
  echo "============================================================"
  echo " Codex ECC Menu - one-file launcher"
  echo "============================================================"
  echo "Project root:"
  echo "  $ROOT"
  echo
  echo " 1. Install / update shared Codex skills"
  echo " 2. Link this project to ECC for this computer"
  echo " 3. Resolve ECC path for this computer"
  echo " 4. Check project and ECC status"
  echo " 5. Daily preflight: resolve then check"
  echo " 6. First-time setup: install, link, resolve, check"
  echo " 7. Check whether global ECC has updates"
  echo " 8. Update / resync global ECC"
  echo " 9. Move old root ECC BAT/SH launchers aside"
  echo " 0. Exit"
  echo
}

if [ "$#" -gt 0 ]; then
  dispatch "$1"
  exit $?
fi

while true; do
  show_menu
  printf 'Choose an option: '
  IFS= read -r sel || exit 0
  case "$sel" in
    1) dispatch install; code=$? ;;
    2) dispatch link; code=$? ;;
    3) dispatch resolve; code=$? ;;
    4) dispatch check; code=$? ;;
    5) dispatch daily; code=$? ;;
    6) dispatch setup; code=$? ;;
    7) dispatch check-update; code=$? ;;
    8) dispatch update; code=$? ;;
    9) dispatch move-old; code=$? ;;
    0) exit 0 ;;
    *) continue ;;
  esac
  echo
  print_result "$code"
  pause_menu
done

-----BEGIN ECC_PAYLOAD_ZIP_BASE64-----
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
r09P46pcdoCmWovzDA8YagPmEOWaigvmmu2I9rr4iHlAvC5qXN9McYW23sZ6oyqT9vB2Okt+DGb9
8ZfkcEF2ZQxE+Lep4o778o8s5q3mX60dKBlUwdH5lZ0/l/Y8TjYKy3qG8QiJZI5wVOwrHx1VNyh+
JpPJePKrWcUruu6pc6+1a70AUEsBAhQDFAAAAAgAslasXFxFmwJQAgAA3wQAABwAAAAAAAAAAAAA
AKSBAAAAAHNjcmlwdHMvY2hlY2tfZWNjX3VwZGF0ZS5wczFQSwECFAMUAAAACACyVqxcpQBnjEYG
AAAzEQAAIQAAAAAAAAAAAAAApIGKAgAAc2NyaXB0cy9jaGVja19wcm9qZWN0X2FuZF9lY2MucHMx
UEsBAhQDFAAAAAgAslasXP0ui6J1FgAAj2AAABIAAAAAAAAAAAAAAKSBDwkAAHNjcmlwdHMvY29t
bW9uLnBzMVBLAQIUAxQAAAAIALJWrFz5RsUBuhAAAKkyAAAoAAAAAAAAAAAAAACkgbQfAABzY3Jp
cHRzL2luc3RhbGxfZ2xvYmFsX2VjY19mb3JfY29kZXgucHMxUEsBAhQDFAAAAAgAslasXIZ9uuag
CgAAHh8AAB8AAAAAAAAAAAAAAKSBtDAAAHNjcmlwdHMvbGlua19wcm9qZWN0X3RvX2VjYy5wczFQ
SwECFAMUAAAACACyVqxc3pJuTK4CAAB0BwAAKwAAAAAAAAAAAAAApIGROwAAc2NyaXB0cy9yZXNv
bHZlX2VjY19mb3JfY3VycmVudF9tYWNoaW5lLnBzMVBLAQIUAxQAAAAIALJWrFz9Aow74QEAAPsD
AAAdAAAAAAAAAAAAAACkgYg+AABzY3JpcHRzL3VwZGF0ZV9nbG9iYWxfZWNjLnBzMVBLBQYAAAAA
BwAHACACAACkQAAAAAA=
-----END ECC_PAYLOAD_ZIP_BASE64-----
