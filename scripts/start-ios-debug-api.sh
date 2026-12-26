#!/bin/sh

set -eu

if [ "${CONFIGURATION:-Debug}" != "Debug" ]; then
  exit 0
fi

# Avoid a second server racing launchd during automatic recovery.
if launchctl print "gui/$(id -u)/app.murphycookbook.debug-api" >/dev/null 2>&1; then
  for attempt in $(seq 1 20); do
    if /bin/sh "$SRCROOT/../../scripts/ios-api-agent.sh" status >/dev/null 2>&1; then exit 0; fi
    sleep 1
  done
  echo "warning: Murphy API is managed by launchd but failed its health check"
  exit 0
fi

if /usr/bin/nc -z 127.0.0.1 3001 >/dev/null 2>&1; then
  exit 0
fi

REPOSITORY_ROOT="${SRCROOT}/../.."
PNPM_BIN="/usr/local/bin/pnpm"
LOG_FILE="${TMPDIR:-/tmp}/murphy-cookbook-api.log"

if [ ! -x "$PNPM_BIN" ]; then
  echo "warning: pnpm not found at $PNPM_BIN; run 'pnpm dev:server' from $REPOSITORY_ROOT"
  exit 0
fi

cd "$REPOSITORY_ROOT"
PATH="/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin" nohup "$PNPM_BIN" dev:server >"$LOG_FILE" 2>&1 &

attempt=0
while [ "$attempt" -lt 20 ]; do
  if /usr/bin/nc -z 127.0.0.1 3001 >/dev/null 2>&1; then
    exit 0
  fi
  attempt=$((attempt + 1))
  sleep 0.25
done

echo "warning: Murphy API did not start on port 3001; see $LOG_FILE"
