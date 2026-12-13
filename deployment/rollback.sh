#!/usr/bin/env bash
# Manual / workflow-triggered rollback.
# Usage: rollback.sh --env dev|prod [--image IMAGE]   (default: the recorded previous_image)
set -euo pipefail

ENVIRONMENT=""; TARGET=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --env) ENVIRONMENT="$2"; shift 2 ;;
    --image) TARGET="$2"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
[[ "$ENVIRONMENT" =~ ^(dev|prod)$ ]] || { echo "usage: rollback.sh --env dev|prod [--image IMG]" >&2; exit 2; }

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE="${DEVOPSFLOW_HOME:-$HOME/devopsflow}/$ENVIRONMENT"
NAME="devopsflow-$ENVIRONMENT"
PORT="${PORT:-$([[ $ENVIRONMENT == prod ]] && echo 8080 || echo 8081)}"
mkdir -p "$BASE"
log() { echo "$(date -u +%FT%TZ) | $ENVIRONMENT | $*" | tee -a "$BASE/deployments.log"; }

CURRENT="$(cat "$BASE/current_image" 2>/dev/null || true)"
TARGET="${TARGET:-$(cat "$BASE/previous_image" 2>/dev/null || true)}"
[[ -n "$TARGET" ]] || { log "ROLLBACK_ABORTED no previous image recorded"; exit 1; }

log "START rollback ${CURRENT:-unknown} -> $TARGET"
docker image inspect "$TARGET" >/dev/null 2>&1 || docker pull "$TARGET"
docker rm -f "$NAME" >/dev/null 2>&1 || true
docker run -d --name "$NAME" --restart unless-stopped -p "${PORT}:8000" -e "APP_ENV=${ENVIRONMENT}" "$TARGET" >/dev/null

if "$HERE/healthcheck.sh" "http://127.0.0.1:${PORT}/health" 15 2; then
  echo "$TARGET" > "$BASE/current_image"
  [[ -n "$CURRENT" ]] && echo "$CURRENT" > "$BASE/previous_image"
  log "ROLLBACK_SUCCESS now running $TARGET"
else
  log "ROLLBACK_FAILED $TARGET is not healthy - manual action needed"
  exit 1
fi
