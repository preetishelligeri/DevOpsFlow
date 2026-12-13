#!/usr/bin/env bash
# Usage: healthcheck.sh <url> [retries=15] [interval_seconds=2] [expected_git_sha_prefix]
# Exit 0 only if the endpoint answers HTTP 200 with {"status":"ok"} (and, optionally, the expected build).
set -uo pipefail

URL="${1:?usage: healthcheck.sh <url> [retries] [interval] [expected_sha]}"
RETRIES="${2:-15}"
INTERVAL="${3:-2}"
EXPECT_SHA="${4:-}"

for i in $(seq 1 "$RETRIES"); do
  if body=$(curl -fsS --max-time 3 "$URL" 2>/dev/null) \
     && echo "$body" | grep -Eq '"status"[[:space:]]*:[[:space:]]*"ok"'; then
    if [[ -n "$EXPECT_SHA" ]] && ! echo "$body" | grep -q "\"git_sha\"[[:space:]]*:[[:space:]]*\"${EXPECT_SHA}"; then
      echo "healthcheck: healthy but wrong build (wanted sha ${EXPECT_SHA}), attempt $i/$RETRIES"
    else
      echo "healthcheck: OK on attempt $i/$RETRIES -> $body"
      exit 0
    fi
  else
    echo "healthcheck: not healthy yet, attempt $i/$RETRIES"
  fi
  sleep "$INTERVAL"
done
echo "healthcheck: FAILED after $RETRIES attempts" >&2
exit 1
