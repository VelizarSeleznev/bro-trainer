#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MACOS_DIR="$ROOT_DIR/macos"
BIN_PATH="$MACOS_DIR/.build/arm64-apple-macosx/debug/BroTrainerApp"

usage() {
  cat <<USAGE
Usage: $(basename "$0") [--build-only] [--background] [--test-seconds N] [--image PATH]

Options:
  --build-only   Build app target and exit.
  --background   Launch app detached and return shell.
  --test-seconds Force popup delay in seconds (default: 5).
  --image        Full path to fullscreen image (default: /Users/velizard/Downloads/maxresdefault-1.jpg).
USAGE
}

BUILD_ONLY=0
BACKGROUND=0
TEST_SECONDS=5
IMAGE_PATH="/Users/velizard/Downloads/maxresdefault-1.jpg"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --build-only) BUILD_ONLY=1 ;;
    --background) BACKGROUND=1 ;;
    --test-seconds)
      shift
      TEST_SECONDS="${1:-5}"
      ;;
    --image)
      shift
      IMAGE_PATH="${1:-/Users/velizard/Downloads/maxresdefault-1.jpg}"
      ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1"; usage; exit 1 ;;
  esac
  shift
done

cd "$MACOS_DIR"
swift build -c debug >/dev/null

if [[ ! -x "$BIN_PATH" ]]; then
  echo "error: built binary not found at $BIN_PATH" >&2
  exit 1
fi

if [[ "$BUILD_ONLY" -eq 1 ]]; then
  echo "ok: build ready at $BIN_PATH"
  exit 0
fi

if [[ "$BACKGROUND" -eq 1 ]]; then
  BRO_TRAINER_TEST_TRIGGER_SECONDS="$TEST_SECONDS" \
  BRO_TRAINER_INTERVENTION_IMAGE="$IMAGE_PATH" \
    nohup "$BIN_PATH" >/tmp/brotrainer-macos.log 2>&1 &
  echo "started: $BIN_PATH"
  echo "log: /tmp/brotrainer-macos.log"
  exit 0
fi

BRO_TRAINER_TEST_TRIGGER_SECONDS="$TEST_SECONDS" \
BRO_TRAINER_INTERVENTION_IMAGE="$IMAGE_PATH" \
  exec "$BIN_PATH"
