#!/usr/bin/env bash
#
# Install the packages built by build.sh in clean containers and smoke-test
# them: dependency resolution by apt, embedded Ruby sanity, CLI commands, a
# local backup job (tar_gz + GPG encryption), a remote backup job over SSH
# against the acceptance target container (mysql_dump + tar_gz + SCP), and
# package removal.
#
#   packaging/test.sh [all | debian-12 ...]
#   NO_TARGET=1 packaging/test.sh ...   # skip the remote SSH job
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
# shellcheck source=dists.sh
source "$here/dists.sh"

mapfile -t targets < <(resolve_dists "$@")
failed=()

project=electric-sheep-pkgtest
export TARGET_PORT="" HOOK_PORT="" MINIO_PORT=""  # random host ports: reached through the Docker network
compose=(docker compose -f "$root/acceptance/docker-compose.yml" -p "$project")
net_args=()
if [ "${NO_TARGET:-0}" != "1" ]; then
  echo "==> Starting the SSH target container"
  cleanup() { "${compose[@]}" down -v --remove-orphans >/dev/null 2>&1 || true; }
  trap cleanup EXIT
  "${compose[@]}" up -d --build --wait --wait-timeout 300 >/dev/null
  net_args=(--network "${project}_default" -e TARGET_HOST=target
            -v "$root/acceptance/ssh/id_ed25519:/tmp/target_key:ro")
fi

for dist in "${targets[@]}"; do
  IFS='|' read -r image codename <<<"${DISTS[$dist]}"
  deb="$(ls -1t "$here"/dist/electric-sheep_*~"${codename}"_*.deb 2>/dev/null | head -n1 || true)"
  if [ -z "$deb" ]; then
    echo "!! No package found for $dist in $here/dist, run build.sh first" >&2
    failed+=("$dist")
    continue
  fi
  echo "==> Testing $(basename "$deb") on $image"
  if docker run --rm "${net_args[@]}" \
      -v "$deb:/tmp/$(basename "$deb"):ro" \
      -v "$here/smoke-test.sh:/smoke-test.sh:ro" \
      -e DEB="/tmp/$(basename "$deb")" \
      "$image" bash /smoke-test.sh; then
    echo "==> $dist: OK"
  else
    echo "!! $dist: FAILED" >&2
    failed+=("$dist")
  fi
done

if [ "${#failed[@]}" -gt 0 ]; then
  echo "Failed: ${failed[*]}" >&2
  exit 1
fi
echo "All package tests passed: ${targets[*]}"
