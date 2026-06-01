#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

python -m venv "$ROOT/APP/local_web_admin_server/.venv"
"$ROOT/APP/local_web_admin_server/.venv/bin/python" -m pip install --upgrade pip
"$ROOT/APP/local_web_admin_server/.venv/bin/python" -m pip install -r "$ROOT/APP/local_web_admin_server/backend/requirements.txt"

if command -v npm >/dev/null 2>&1; then
  (cd "$ROOT/APP/local_web_admin_server/frontend" && npm install)
else
  echo "npm not found; skipping frontend dependency install."
fi

if command -v flutter >/dev/null 2>&1; then
  (cd "$ROOT/APP/mobile_app" && flutter pub get)
else
  echo "flutter not found; skipping mobile dependency install."
fi

python "$ROOT/scripts/check_template.py"
python "$ROOT/scripts/check_app_clean.py" "$ROOT/APP"
