#!/usr/bin/env bash
# Smoke test: ./test/smoke.sh <image>
# Checks /healthcheck and that HOUDINI_DENSITY=300 turns an A4 PDF into a 2479x3508 JPG.
set -euo pipefail
IMAGE="${1:?usage: $0 <image>}"
WORK="$(mktemp -d)"
NAME="houdini-smoke-$$"
trap 'docker rm -f "$NAME" >/dev/null 2>&1 || true; rm -rf "$WORK"' EXIT

printf '%%!PS\n<</PageSize [595 842]>> setpagedevice\n/Helvetica findfont 40 scalefont setfont 100 700 moveto (smoke) show showpage\n' > "$WORK/a4.ps"
docker run --rm -v "$WORK:/w" --entrypoint gs "$IMAGE" -q -sDEVICE=pdfwrite -o /w/test.pdf /w/a4.ps

docker run -d --name "$NAME" -p 18080:8080 -e HOUDINI_DENSITY=300 "$IMAGE" >/dev/null
for _ in $(seq 1 30); do
  [ "$(curl -s -o /dev/null -w '%{http_code}' localhost:18080/healthcheck || true)" = 200 ] && break
  sleep 1
done
[ "$(curl -s -o /dev/null -w '%{http_code}' localhost:18080/healthcheck)" = 200 ] || { echo "healthcheck failed"; docker logs "$NAME"; exit 1; }

curl -sf -X POST -H 'Content-Type: application/pdf' -H 'Accept: image/jpeg' -H 'X-Islandora-Args: -flatten' \
  --data-binary @"$WORK/test.pdf" localhost:18080/ -o "$WORK/out.jpg"
SIZE="$(docker run --rm -v "$WORK:/w" --entrypoint identify "$IMAGE" -format '%wx%h' /w/out.jpg)"
[ "$SIZE" = "2479x3508" ] || { echo "expected 2479x3508, got $SIZE"; exit 1; }
echo "smoke ok: $SIZE"
