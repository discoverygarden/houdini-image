#!/usr/bin/env bash
# Smoke test: ./test/smoke.sh <image>
# 1. /healthcheck and a PDF -> JPG conversion; HOUDINI_DENSITY=300 must turn an A4 PDF into 2479x3508.
set -euo pipefail
IMAGE="${1:?usage: $0 <image>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$(mktemp -d)"
NAME="houdini-smoke-$$"
cleanup() {
  docker rm -f "$NAME" >/dev/null 2>&1 || true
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

echo "smoke ok"
