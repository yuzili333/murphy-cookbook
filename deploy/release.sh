#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
umask 077
# Leave room for the 320 MiB API, 32 MiB gateway and Docker startup work.
if [[ -r /proc/meminfo ]]; then
  if ! awk '$1=="MemAvailable:" {ok=$2>=524288} END {exit !ok}' /proc/meminfo; then
    echo "Less than 512 MiB available. Skipping Murphy deployment." >&2
    exit 1
  fi
  if [[ -r /proc/pressure/memory ]] && ! awk -F '[ =]' '
    $1=="full" {ok=$3+0<1 && $5+0<1} END {exit !ok}
  ' /proc/pressure/memory; then
    echo "Memory stalls on host. Skipping Murphy deployment." >&2
    exit 1
  fi
fi
if [[ ${1:-} == --preflight ]]; then exit 0; fi
test -s web/index.html && test -s web/sw.js && test -d web/assets && test -s web/brand/mascot.png || {
  echo "Missing Web production build." >&2
  exit 1
}
test -s server.env
for name in SILICONFLOW_API_KEY SILICONFLOW_QWEN_MODEL; do
  if ! grep -Eq "^${name}=[a-zA-Z0-9._:+/=~-]+$" server.env; then
    echo "Missing or invalid $name in server.env" >&2
    exit 1
  fi
done
version=${1:?Image required}
[[ "$version" =~ ^murphy-api:[a-zA-Z0-9._-]+$ ]]
docker image inspect "$version" >/dev/null

# All release directories use the same Compose project. Keep the previous
# gateway configuration with its image so a failed rollout can restore both.
state="${MURPHY_STATE_DIR:-$PWD}"
test -d "$state"
exec 9>"$state/.release-lock"
if command -v flock >/dev/null; then flock -n 9; fi
previous=$(sed -n '1p' "$state/.release" 2>/dev/null || true)
directory=$(sed -n '2p' "$state/.release" 2>/dev/null || true)
services=(api gateway)
if [[ ${2:-} == --gateway-only ]]; then
  test "$previous" = "$version"
  test -f "$directory/compose.yaml"
  api=$(MURPHY_IMAGE="$version" docker compose ps -q api)
  test "$(docker inspect -f '{{.State.Health.Status}}' "$api")" = healthy
  test "$(docker inspect -f '{{.Config.Image}}' "$api")" = "$version"
  services=(--no-deps gateway)
fi
probe() {
  curl --noproxy '*' --fail --silent --show-error --max-time 5 "http://127.0.0.1:18081/murphy/$1"
}
start_release() {
  MURPHY_IMAGE="$1" docker compose up --wait --wait-timeout 90 --pull never "${services[@]}" || return 1
  for _ in {1..30}; do
    if probe health | grep -q '"service":"murphy"' &&
       { [[ ! -d web ]] || { probe '' | cmp -s - web/index.html && probe sw.js | cmp -s - web/sw.js; }; }; then
      return 0
    fi
    sleep 1
  done
  MURPHY_IMAGE="$1" docker compose ps --all --format '{{.Service}} {{.State}} {{.Health}} {{.ExitCode}}'
  return 1
}
if start_release "$version"; then
  printf '%s\n%s\n' "$version" "$PWD" >"$state/.release.new"
  mv "$state/.release.new" "$state/.release"
  echo "Healthy $version"
else
  if [[ -n "$previous" ]]; then
    echo "Restoring previous image"
    cd "${directory:-$PWD}"
    start_release "$previous"
  else
    MURPHY_IMAGE="$version" docker compose down
  fi
  exit 1
fi
