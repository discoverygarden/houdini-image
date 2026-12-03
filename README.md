# houdini-image

Houdini (ImageMagick as a microservice) on [scyllaridae](https://github.com/Islandora/scyllaridae), built on the
[isle-buildkit](https://github.com/Islandora-Devops/isle-buildkit/tree/main/images/houdini) `islandora/houdini` image.

Adds one thing to upstream: an optional `HOUDINI_DENSITY` env var (e.g. `300`) that `cmd.sh` applies as `-density`
**before** reading the input, so PDFs rasterize at that resolution. Args passed after the read (`X-Islandora-Args`)
cannot change a PDF's resolution (FJM2-25).

- Port 8080, health at `/healthcheck`.
- `X-Islandora-Args` is validated against `^[a-zA-Z0-9._\-:/@ =]+$`; set `SCYLLARIDAE_ALLOW_INSECURE_ARGS=true` to disable.
- No JWT verification unless `jwksUri` is set in `/app/scyllaridae.yml`.
- Deployed via the `crayfish` helm chart (`houdini.enabled`), see SEC-3109.

Versions follow repo tags (auto-semver on merge); `rebuild-image` rebuilds weekly. `test/smoke.sh` runs in CI before push.
