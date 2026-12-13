#!/usr/bin/env bash
# Behavioural test of deploy.sh / rollback.sh using stub docker+curl (no daemon, no network).
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export STUB_STATE="$(mktemp -d)" DEVOPSFLOW_HOME="$(mktemp -d)"
export PATH="$ROOT/tests/deployment/stubs:$PATH"
DEPLOY="$ROOT/deployment/deploy.sh"; ROLLBACK="$ROOT/deployment/rollback.sh"
STATE="$DEVOPSFLOW_HOME/prod"; fail=0

ok()   { echo "PASS: $1"; }
bad()  { echo "FAIL: $1"; fail=1; }
check(){ [[ "$2" == "$3" ]] && ok "$1" || bad "$1 (expected '$3', got '$2')"; }
running() { head -1 "$STUB_STATE/running" 2>/dev/null; }

# make healthcheck instant for the failing case
FAST="$(mktemp -d)"; cp -r "$ROOT/deployment" "$FAST/"; sed -i 's/sleep "\$INTERVAL"/:/' "$FAST/deployment/healthcheck.sh"
DEPLOY="$FAST/deployment/deploy.sh"; ROLLBACK="$FAST/deployment/rollback.sh"

"$DEPLOY" --image ghcr.io/o/app:sha-aaa1111 --env prod >/dev/null; rc=$?
check "first deploy succeeds" "$rc" 0
check "first deploy is running" "$(running)" "ghcr.io/o/app:sha-aaa1111"

"$DEPLOY" --image ghcr.io/o/app:sha-bbb2222 --env prod >/dev/null; rc=$?
check "second deploy succeeds" "$rc" 0
check "current image recorded" "$(cat "$STATE/current_image")" "ghcr.io/o/app:sha-bbb2222"
check "previous image preserved" "$(cat "$STATE/previous_image")" "ghcr.io/o/app:sha-aaa1111"

"$DEPLOY" --image ghcr.io/o/app:sha-bad3333 --env prod >/dev/null 2>&1; rc=$?
check "bad deploy returns failure" "$rc" 1
check "bad deploy auto-rolled back to last good version" "$(running)" "ghcr.io/o/app:sha-bbb2222"
check "current_image untouched by failed deploy" "$(cat "$STATE/current_image")" "ghcr.io/o/app:sha-bbb2222"
grep -q ROLLED_BACK "$STATE/deployments.log" && ok "history log records ROLLED_BACK" || bad "history log missing ROLLED_BACK"

"$DEPLOY" --image ghcr.io/o/app:sha-ccc4444 --env prod --extra-env FORCE_UNHEALTHY=1 >/dev/null 2>&1; rc=$?
check "FORCE_UNHEALTHY deploy fails" "$rc" 1
check "...and rolls back" "$(running)" "ghcr.io/o/app:sha-bbb2222"

"$ROLLBACK" --env prod >/dev/null; rc=$?
check "manual rollback succeeds" "$rc" 0
check "manual rollback restores previous image" "$(running)" "ghcr.io/o/app:sha-aaa1111"
check "rollback swaps current/previous" "$(cat "$STATE/previous_image")" "ghcr.io/o/app:sha-bbb2222"

"$DEPLOY" --image x --env staging >/dev/null 2>&1; check "invalid env rejected" "$?" 2
[[ $fail == 0 ]] && echo "ALL DEPLOYMENT TESTS PASSED" || { echo "SOME TESTS FAILED"; exit 1; }
