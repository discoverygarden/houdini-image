# houdini-image

Houdini (ImageMagick as a microservice) on [scyllaridae](https://github.com/Islandora/scyllaridae), built on the
[isle-buildkit](https://github.com/Islandora-Devops/isle-buildkit/tree/main/images/houdini) `islandora/houdini` image.

Adds one thing to upstream: an optional `HOUDINI_DENSITY` env var (e.g. `300`) that `cmd.sh` applies as `-density`
**before** reading the input, so PDFs rasterize at that resolution. Args passed after the read (`X-Islandora-Args`)
cannot change a PDF's resolution (FJM2-25).

- No JWT verification here: access is limited by the chart's NetworkPolicies, and Drupal checks its own token when the service fetches the source and when alpaca writes back.

Port 8080, health at `/healthcheck`.
- `X-Islandora-Args` is validated against `^[a-zA-Z0-9._\-:/@ =]+$`; set `SCYLLARIDAE_ALLOW_INSECURE_ARGS=true` to disable.
- The build log lists every installed package as `DGI-PKG <arch> apk <name> <version> <origin>` (origin = the source package, which CVE databases index), and the same manifest is baked into the image at `/etc/dgi-pkg-manifest` (root-only, mode 600; the build fails if it is empty).
- The manifest also has `DGI-PKG <arch> src scyllaridae <version>`: the binary reports only `(devel)`, so CI reads the version isle-buildkit pins for the base tag and passes it as the `SCYLLARIDAE_VERSION` build arg (required; a local `docker build` needs `--build-arg SCYLLARIDAE_VERSION=<x.y.z>`).
- Deployed via the `crayfish` helm chart (`houdini.enabled`), see SEC-3109.

Versions follow repo tags (auto-semver on merge); `rebuild-image` rebuilds weekly. `test/smoke.sh` (density and healthcheck) runs in CI before push; CI smoke covers linux/amd64 only.
