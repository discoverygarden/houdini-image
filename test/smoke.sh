#!/usr/bin/env bash
# Smoke test: ./test/smoke.sh <image>
# 1. /healthcheck and a PDF -> JPG conversion; HOUDINI_DENSITY=300 must turn an A4 PDF into 2479x3508.
# 2. JWT: with SCYLLARIDAE_JWKS_URI set, no token must be 400, a valid token 200, a token from another key 401.
set -euo pipefail
IMAGE="${1:?usage: $0 <image>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=test/lib-auth.sh
. "$HERE/lib-auth.sh"
WORK="$(mktemp -d)"
NAME="houdini-smoke-$$"
JPID=""
cleanup() {
  docker rm -f "$NAME" "$NAME-auth" >/dev/null 2>&1 || true
  [ -z "$JPID" ] || kill "$JPID" 2>/dev/null || true
  rm -rf "$WORK"
}
trap cleanup EXIT

wait_healthy() { # <port> <container>
  for _ in $(seq 1 30); do
    [ "$(curl -s -o /dev/null -w '%{http_code}' "localhost:$1/healthcheck" || true)" = 200 ] && return 0
    sleep 1
  done
  echo "container on port $1 never became healthy"; docker logs "$2" 2>&1 | tail -20; return 1
}

printf '%%!PS\n<</PageSize [595 842]>> setpagedevice\n/Helvetica findfont 40 scalefont setfont 100 700 moveto (smoke) show showpage\n' > "$WORK/a4.ps"
docker run --rm -v "$WORK:/w" --entrypoint gs "$IMAGE" -q -sDEVICE=pdfwrite -o /w/test.pdf /w/a4.ps

echo "1. density and healthcheck"
docker run -d --name "$NAME" -p 18080:8080 -e HOUDINI_DENSITY=300 "$IMAGE" >/dev/null
wait_healthy 18080 "$NAME"
curl -sf -X POST -H 'Content-Type: application/pdf' -H 'Accept: image/jpeg' -H 'X-Islandora-Args: -flatten' \
  --data-binary @"$WORK/test.pdf" localhost:18080/ -o "$WORK/out.jpg"
SIZE="$(docker run --rm -v "$WORK:/w" --entrypoint identify "$IMAGE" -format '%wx%h' /w/out.jpg)"
[ "$SIZE" = "2479x3508" ] || { echo "expected 2479x3508, got $SIZE"; exit 1; }
echo "  $SIZE"

echo "2. JWT verification via SCYLLARIDAE_JWKS_URI"
auth_make_key "$WORK/site.pem"; auth_make_key "$WORK/other.pem"; auth_make_jwks "$WORK/site.pem" "$WORK/jwks.json"
# serve ONLY the public JWKS (the private keys stay out of the served directory)
mkdir -p "$WORK/jwks-public"; cp "$WORK/jwks.json" "$WORK/jwks-public/jwks.json"
python3 -m http.server 18900 --bind 0.0.0.0 --directory "$WORK/jwks-public" >/dev/null 2>&1 &
JPID=$!
for _ in $(seq 1 20); do curl -sf localhost:18900/jwks.json >/dev/null && break; sleep 0.5; done
curl -sf localhost:18900/jwks.json >/dev/null || { echo "JWKS server did not start on port 18900"; exit 1; }
docker run -d --name "$NAME-auth" -p 18081:8080 --add-host host.docker.internal:host-gateway \
  -e SCYLLARIDAE_JWKS_URI=http://host.docker.internal:18900/jwks.json "$IMAGE" >/dev/null
wait_healthy 18081 "$NAME-auth"
post() { # <token-or-empty>
  local args=(-s -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/pdf' -H 'Accept: image/jpeg' -H 'X-Islandora-Args: -flatten' --data-binary @"$WORK/test.pdf")
  [ -z "$1" ] || args+=(-H "Authorization: Bearer $1")
  curl "${args[@]}" localhost:18081/
}
auth_expect "no token" 400 "$(post '')"
auth_expect "valid token" 200 "$(post "$(auth_make_jwt "$WORK/site.pem" 3600)")"
auth_expect "token signed by another key" 401 "$(post "$(auth_make_jwt "$WORK/other.pem" 3600)")"
auth_expect "expired token" 401 "$(post "$(auth_make_jwt "$WORK/site.pem" -3600)")"
echo "smoke ok"
