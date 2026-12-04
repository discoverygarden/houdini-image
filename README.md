# houdini-image

Houdini (ImageMagick as a microservice) on [scyllaridae](https://github.com/Islandora/scyllaridae), built on the
[isle-buildkit](https://github.com/Islandora-Devops/isle-buildkit/tree/main/images/houdini) `islandora/houdini` image.

Adds one thing to upstream: an optional `HOUDINI_DENSITY` env var (e.g. `300`) that `cmd.sh` applies as `-density`
**before** reading the input, so PDFs rasterize at that resolution. Args passed after the read (`X-Islandora-Args`)
cannot change a PDF's resolution (FJM2-25).

- Port 8080, health at `/healthcheck`.
- `X-Islandora-Args` is validated against `^[a-zA-Z0-9._\-:/@ =]+$`; set `SCYLLARIDAE_ALLOW_INSECURE_ARGS=true` to disable.
- JWT verification is off unless `SCYLLARIDAE_JWKS_URI` is set (the image's `/app/scyllaridae.yml` has `jwksUri: "${SCYLLARIDAE_JWKS_URI}"`; an empty value skips verification). Point it at a JWKS URL, e.g. a localhost sidecar serving one generated from the site's public key.
- The build log lists every installed package as `DGI-PKG <arch> apk <name> <version>`, and the same manifest is baked into the image at `/etc/dgi-pkg-manifest` (root-only, mode 600; the build fails if it is empty).
- `/app/scyllaridae.yml` is the upstream file with the `jwksUri` line injected at build time; the build fails if upstream starts defining `jwksUri` itself.
- Deployed via the `crayfish` helm chart (`houdini.enabled`), see SEC-3109.

Versions follow repo tags (auto-semver on merge); `rebuild-image` rebuilds weekly. `test/smoke.sh` (density, healthcheck and the JWT cases) runs in CI before push; CI smoke covers linux/amd64 only.
