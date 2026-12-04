# SEC-3109 POC: Houdini on scyllaridae (isle-buildkit) with DGI additions.
# Tag is the isle-buildkit release; Renovate bumps it.
FROM islandora/houdini:7.1.5

# Adds HOUDINI_DENSITY (pre-read -density) on top of upstream cmd.sh.
COPY --chmod=0755 cmd.sh /app/cmd.sh

# Upstream scyllaridae.yml plus `jwksUri: "${SCYLLARIDAE_JWKS_URI}"`. scyllaridae expands
# env vars in its config; an empty value skips JWT verification (the upstream default).
COPY rootfs/app/scyllaridae.yml /app/scyllaridae.yml
ENV SCYLLARIDAE_JWKS_URI=""

# --------------------------------------
# Package manifest: prints every installed package to the build log as
#   DGI-PKG <arch> <type> <name> <version>
# so security checks can read versions from the image build's job log.
# Keep this as the last step of the final stage.
# --------------------------------------
RUN a=$(uname -m); \
  awk -v a="$a" '/^P:/{p=substr($0,3)} /^V:/{print "DGI-PKG", a, "apk", p, substr($0,3)}' /lib/apk/db/installed; \
  true
