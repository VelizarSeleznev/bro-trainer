#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

required=(
  "AGENTS.md"
  "docs/PROJECT_MAP.md"
  "docs/RUNBOOK.md"
  "docs/ARCHITECTURE.md"
  "docs/contracts/api-v1.md"
  "status/server.md"
  "status/android.md"
  "status/macos.md"
  "status/board.md"
)

for f in "${required[@]}"; do
  [[ -f "$f" ]] || { echo "missing required file: $f"; exit 1; }
done

echo "ci: required files present"
