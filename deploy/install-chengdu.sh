#!/usr/bin/env bash
# First installation on the shared Chengdu host. Run as root from the verified bundle.
set -euo pipefail
umask 077
test "$(id -u)" = 0
src=$(cd "$(dirname "$0")" && pwd)
images=${1:?Directory containing the verified Docker archives}
root=/opt/murphy
release="$root/releases/mastra1"
conf=/etc/nginx/conf.d/app.conf
host=lilicoconut.me
version=murphy-api:mastra1
export MURPHY_IMAGE=$version MURPHY_STATE_DIR=$root
test -s "$src/server.env"
bash "$src/release.sh" --preflight
(cd "$images" && sha256sum -c "$src/SHA256SUMS")
test ! -e "$root"
test ! -L "$conf"
test -z "$(docker ps -aq --filter label=com.docker.compose.project=murphy)"
test -z "$(ss -H -lnt 'sport = :18081')"
if docker volume inspect murphy_video-config >/dev/null 2>&1; then
  # A failed first launch may leave this Compose volume before seeding.
  test "$(docker volume inspect -f '{{ index .Labels "com.docker.compose.project" }}' murphy_video-config)" = murphy
  mount=$(docker volume inspect -f '{{.Mountpoint}}' murphy_video-config)
  test -d "$mount"
  if [[ -e "$mount/recipe-videos.json" || -L "$mount/recipe-videos.json" ]]; then
    echo "Murphy catalog already exists. Use the upgrade procedure."
    exit 1
  fi
fi
nginx -t
health() {
  curl --noproxy '*' -fsS --max-time 8 --resolve "$host:443:127.0.0.1" "https://$host/$1"
}
health api/v1/health | grep -q '"status":"ok"'
# The script never changes the memory, swap, firewall, or existing containers.
install -d -m 700 "$root" "$root/releases" "$release"
archive_failed_install() {
  if [[ -f "$release/server.env" ]]; then unlink "$release/server.env"; fi
  mv "$root" "$root.failed-$(date +%s)"
}
trap archive_failed_install ERR
install -m 600 "$src/server.env" "$release/server.env"
install -m 600 "$src/compose.yaml" "$src/nginx.inc" "$release/"
install -m 644 "$src/Caddyfile" "$release/"
cp -R "$src/web" "$release/web"
chmod -R u=rwX,go=rX "$release/web"
install -m 700 "$src/release.sh" "$release/"
cd "$release"
cp -p "$conf" "$root/nginx.before"
python3 - "$conf" "$root/nginx.next" "$release/nginx.inc" <<'PY'
from pathlib import Path
import re,sys
conf,out,extra=map(Path,sys.argv[1:])
s=conf.read_text()
matches=list(re.finditer(r'(?m)^[ \t]*listen\s+443\s+ssl[^;]*;\s*server_name\s+lilicoconut\.me\s*;',s))
if len(matches)!=1 or '/murphy/' in s:
    raise SystemExit("Unexpected existing HTTPS configuration")
i=matches[0].end()
out.write_text(s[:i]+'\n'+extra.read_text()+s[i:])
PY
activated=no
rollback() {
  echo 'Murphy first release failed, restoring the previous route'
  if [[ "$activated" == yes ]] && cmp -s "$conf" "$root/nginx.next"; then
    cp -p "$root/nginx.before" "$conf"
    nginx -t && nginx -s reload
  fi
  docker compose down || true
  archive_failed_install
}
trap rollback ERR
docker load -i "$images/api.tgz" >/dev/null
if ! docker image inspect caddy:2-alpine >/dev/null 2>&1; then
  docker load -i "$images/gateway.tgz" >/dev/null
fi
docker compose config --quiet
bash release.sh "$version"
# Seed only an empty Murphy volume. Never replace an existing catalog.
docker compose exec -T api node --input-type=module -e '
import fs from "node:fs";
const rows=JSON.parse(fs.readFileSync(0,"utf8"));
if (!rows.length || rows.some(r=>r.status!=="approved" || new URL(r.videoUrl).origin!=="https://lilicoconut.me")) throw Error("Unexpected video index");
fs.writeFileSync(process.env.RECIPE_VIDEO_LOCAL_FILE,JSON.stringify(rows),{flag:"wx",mode:0o600})' < "$src/approved.json"
cmp -s "$root/nginx.before" "$conf"
activated=yes
cat "$root/nginx.next" >"$conf"
nginx -t
nginx -s reload
sleep 2
health murphy/health | grep -q '"service":"murphy"'
health api/v1/health | grep -q '"status":"ok"'
trap - ERR
docker compose ps --format '{{.Service}} {{.State}} {{.Health}}'
free -m
echo 'MURPHY_DEPLOYED'
