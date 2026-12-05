# Supported distributions: name -> "base image|codename"
# Sourced by build.sh and test.sh.
declare -A DISTS=(
  [debian-12]="debian:bookworm|bookworm"
  [debian-13]="debian:trixie|trixie"
  [ubuntu-22.04]="ubuntu:jammy|jammy"
  [ubuntu-24.04]="ubuntu:noble|noble"
)
DIST_ORDER=(debian-12 debian-13 ubuntu-22.04 ubuntu-24.04)

resolve_dists() {
  if [ "$#" -eq 0 ] || [ "$1" = "all" ]; then
    printf '%s\n' "${DIST_ORDER[@]}"
    return
  fi
  local d
  for d in "$@"; do
    if [ -z "${DISTS[$d]:-}" ]; then
      echo "Unknown distribution: $d (supported: ${DIST_ORDER[*]})" >&2
      return 1
    fi
    echo "$d"
  done
}
