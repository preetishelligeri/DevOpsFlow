#!/usr/bin/env bash
# Deploys a container image and restores the previous version on health-check failure.
set -euo pipefail

IMAGE=""
ENVIRONMENT=""
LOGIN_USER=""
EXTRA_ENV=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --image|--env|--login-user|--extra-env)
      [[ $# -ge 2 ]] || { echo "missing value for $1" >&2; exit 2; }
      case "$1" in
        --image) IMAGE="$2" ;;
        --env) ENVIRONMENT="$2" ;;
        --login-user) LOGIN_USER="$2" ;;
        --extra-env)
          [[ "$2" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] || {
            echo "invalid extra environment variable" >&2
            exit 2
          }
          [[ "$2" != *$'\n'* && "$2" != *$'\r'* ]] || exit 2
          EXTRA_ENV+=("-e" "$2")
          ;;
      esac
      shift 2
      ;;
    *)
      echo "unknown argument: $1" >&2
      exit 2
      ;;
  esac
done

[[ -n "$IMAGE" && -n "$ENVIRONMENT" ]] || {
  echo "usage: deploy.sh --image IMG --env dev|prod" >&2
  exit 2
}
[[ "$ENVIRONMENT" =~ ^(dev|prod)$ ]] || {
  echo "env must be dev or prod" >&2
  exit 2
}
[[ "$IMAGE" =~ ^[a-zA-Z0-9._/:@-]+$ ]] || {
  echo "invalid image reference" >&2
  exit 2
}

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE="${DEVOPSFLOW_HOME:-$HOME/devopsflow}/$ENVIRONMENT"
NAME="devopsflow-$ENVIRONMENT"
PORT="${PORT:-$([[ "$ENVIRONMENT" == prod ]] && echo 8080 || echo 8081)}"

mkdir -p "$BASE"

log() {
  echo "$(date -u +%FT%TZ) | $ENVIRONMENT | $*" | tee -a "$BASE/deployments.log"
}

# Verify commit SHA only for SHA-tagged images. Release tags are health-checked
# without comparing their version string to the application's Git SHA.
IMAGE_TAG="${IMAGE##*:}"
EXPECTED_SHA=""
if [[ "$IMAGE_TAG" =~ ^sha-([0-9a-fA-F]{7,40})$ ]]; then
  EXPECTED_SHA="${BASH_REMATCH[1]}"
fi

run_container() {
  docker run -d --name "$NAME" --restart unless-stopped \
    -p "${PORT}:8000" \
    -e "APP_ENV=${ENVIRONMENT}" \
    "${EXTRA_ENV[@]}" "$1" >/dev/null
}

if [[ -n "$LOGIN_USER" ]]; then
  docker login ghcr.io -u "$LOGIN_USER" --password-stdin >/dev/null
fi

log "START deploy $IMAGE"
docker pull "$IMAGE"

PREV_IMAGE="$(cat "$BASE/current_image" 2>/dev/null || true)"

docker rm -f "${NAME}-previous" >/dev/null 2>&1 || true
HAD_PREVIOUS=0

if docker container inspect "$NAME" >/dev/null 2>&1; then
  docker stop "$NAME" >/dev/null
  docker rename "$NAME" "${NAME}-previous"
  HAD_PREVIOUS=1
fi

run_container "$IMAGE"

if "$HERE/healthcheck.sh" \
  "http://127.0.0.1:${PORT}/health" 15 2 "$EXPECTED_SHA"; then
  echo "$IMAGE" > "$BASE/current_image"
  [[ -n "$PREV_IMAGE" ]] && echo "$PREV_IMAGE" > "$BASE/previous_image"
  docker rm -f "${NAME}-previous" >/dev/null 2>&1 || true
  log "SUCCESS now running $IMAGE (previous: ${PREV_IMAGE:-none})"
  exit 0
fi

log "FAILED health check for $IMAGE - starting automatic rollback"
docker logs --tail 30 "$NAME" 2>&1 || true
docker rm -f "$NAME" >/dev/null 2>&1 || true

if [[ "$HAD_PREVIOUS" == 1 ]]; then
  docker rename "${NAME}-previous" "$NAME"
  docker start "$NAME" >/dev/null

  if "$HERE/healthcheck.sh" "http://127.0.0.1:${PORT}/health" 15 2; then
    log "ROLLED_BACK to ${PREV_IMAGE:-previous container}; failed image was $IMAGE"
  else
    log "ROLLBACK_UNHEALTHY previous version also failed health check - manual action needed"
  fi
else
  log "FAILED no previous version exists to roll back to"
fi

exit 1
