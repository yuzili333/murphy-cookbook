#!/bin/sh
set -eu
label=app.murphycookbook.debug-api
domain="gui/$(id -u)"
service="$domain/$label"
file="$HOME/Library/LaunchAgents/$label.plist"
root=$(cd "$(dirname "$0")/.." && pwd)
health() {
  curl --noproxy '*' -fs --max-time 2 http://127.0.0.1:3001/api/v1/health |
    grep -q '"service":"murphy"'
}
case "${1:-status}" in
  install)
    test -f "$root/apps/server/dist/app.js" || { echo "Run pnpm build:server first"; exit 1; }
    if ! launchctl print "$service" >/dev/null 2>&1 && nc -z 127.0.0.1 3001 2>/dev/null; then
      echo "Port 3001 is already in use"; exit 1
    fi
    umask 077
    mkdir -p "$HOME/Library/LaunchAgents"
    temp=$(mktemp "$file.XXXXXX")
    trap 'unlink "$temp" 2>/dev/null || true' EXIT
    plutil -create xml1 "$temp"
    plutil -insert Label -string "$label" "$temp"
    plutil -insert WorkingDirectory -string "$root" "$temp"
    plutil -insert ProgramArguments -array "$temp"
    plutil -insert ProgramArguments.0 -string "$(command -v node)" "$temp"
    plutil -insert ProgramArguments.1 -string "$root/scripts/ios-api-agent.mjs" "$temp"
    plutil -insert KeepAlive -bool true "$temp"
    plutil -insert ThrottleInterval -integer 10 "$temp"
    plutil -lint "$temp"
    if launchctl print "$service" >/dev/null 2>&1; then launchctl bootout "$service"; fi
    mv "$temp" "$file"
    launchctl bootstrap "$domain" "$file"
    ;;
  restart) launchctl kickstart -k "$service" ;;
  status) launchctl print "$service" >/dev/null && health && echo "Murphy API healthy" || exit 1
    exit 0 ;;
  uninstall)
    if launchctl print "$service" >/dev/null 2>&1; then launchctl bootout "$service"; fi
    if test -f "$file"; then unlink "$file"; fi
    exit 0 ;;
  *) echo "Usage: $0 install|restart|status|uninstall"; exit 2 ;;
esac
for attempt in $(seq 1 30); do
  if health; then echo "Murphy API healthy"; exit 0; fi
  sleep 1
done
echo "Murphy API did not become healthy" >&2
exit 1
