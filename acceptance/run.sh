#!/usr/bin/env bash
# Builds and starts the acceptance target container, runs the Cucumber
# features against it, then tears everything down (unless KEEP=1).
#
#   acceptance/run.sh                                  # all features
#   acceptance/run.sh features/mysql_dump.feature      # one feature
#   KEEP=1 acceptance/run.sh                           # keep the container
#   WIP=1 acceptance/run.sh                            # also run @wip scenarios
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"
compose=(docker compose -f "$here/docker-compose.yml" -p electric-sheep-acceptance)

# git does not preserve file modes and ssh refuses permissive private keys
chmod 600 "$here"/ssh/id_ed25519 "$here"/ssh/id_rsa

cleanup() {
  if [[ "${KEEP:-0}" == "1" ]]; then
    echo "KEEP=1: leaving the target container running (127.0.0.1:2222)." >&2
    echo "Stop it with: ${compose[*]} down -v" >&2
  else
    "${compose[@]}" down -v --remove-orphans > /dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

"${compose[@]}" up -d --build --wait --wait-timeout 180

cd "$root"
tags=(--tags "not @wip")
[[ "${WIP:-0}" == "1" ]] && tags=()

CUCUMBER_PUBLISH_QUIET=true bundle exec cucumber "${tags[@]}" "$@"
