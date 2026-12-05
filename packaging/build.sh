#!/usr/bin/env bash
#
# Build Debian packages of Electric Sheep IO inside Docker.
#
#   packaging/build.sh [all | debian-12 debian-13 ubuntu-22.04 ubuntu-24.04 ...]
#
# Packages are written to packaging/dist/. Only Docker (with BuildKit) is
# required on the host. Set PLATFORM=linux/arm64 to cross-build for arm64
# (requires QEMU/binfmt).
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
# shellcheck source=dists.sh
source "$here/dists.sh"

mapfile -t targets < <(resolve_dists "$@")

# The packages must embed the Ruby used for development and CI
ruby_version="$(sed -n 's/^ARG RUBY_VERSION=//p' "$here/Dockerfile")"
if [ "$ruby_version" != "$(cat "$root/.ruby-version")" ]; then
  echo "Ruby $ruby_version in packaging/Dockerfile differs from .ruby-version" \
       "($(cat "$root/.ruby-version")): update RUBY_VERSION and RUBY_SHA256" >&2
  exit 1
fi
revision="$(git -C "$root" rev-parse --short=7 HEAD 2>/dev/null || echo unknown)"
if [ -n "$(git -C "$root" status --porcelain 2>/dev/null)" ]; then
  revision="${revision}-dirty"
fi
platform_args=()
[ -n "${PLATFORM:-}" ] && platform_args=(--platform "$PLATFORM")

mkdir -p "$here/dist"
for dist in "${targets[@]}"; do
  IFS='|' read -r image codename <<<"${DISTS[$dist]}"
  echo "==> Building electric-sheep for $dist ($image)"
  DOCKER_BUILDKIT=1 docker build "${platform_args[@]}" \
    --file "$here/Dockerfile" \
    --build-arg "BASE_IMAGE=$image" \
    --build-arg "DIST_CODENAME=$codename" \
    --build-arg "GIT_REVISION=$revision" \
    --target dist \
    --output "type=local,dest=$here/dist" \
    "$root"
done

echo "==> Packages:"
ls -1 "$here"/dist/*.deb
