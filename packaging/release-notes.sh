#!/usr/bin/env bash
#
# Check that a release tag is consistent with the code, then print the
# release notes taken from CHANGELOG.md.
#
#   packaging/release-notes.sh v0.7.0.rc1
#
# Checks:
# - the tag is "v" followed by ElectricSheep::VERSION;
# - CHANGELOG.md has a section for the version, without its pre-release
#   suffix ("## 0.7.0 ..." for 0.7.0.rc1);
# - a final release (no rc/beta/alpha/pre suffix) has a dated section, not
#   an "Unreleased" one.
#
# With --prerelease, prints only "true" or "false" (whether the version has
# a pre-release suffix) instead of the notes.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "release: $*" >&2; exit 1; }

[ "$#" -ge 1 ] || fail "usage: $0 <tag> [--prerelease]"
tag="$1"
mode="${2:-notes}"

version="$(sed -n "s/^ *VERSION = '\([^']*\)'.*/\1/p" "$root/lib/electric_sheep/version.rb")"
[ -n "$version" ] || fail "unable to read the version from lib/electric_sheep/version.rb"
[ "$tag" = "v$version" ] || fail "tag $tag does not match version $version (expected v$version)"

base="$(echo "$version" | sed -E 's/\.(rc|beta|alpha|pre)[0-9]*$//')"
prerelease=false
[ "$base" != "$version" ] && prerelease=true

if [ "$mode" = "--prerelease" ]; then
  echo "$prerelease"
  exit 0
fi

header="$(grep -E "^## ${base//./\\.}( |$)" "$root/CHANGELOG.md" | head -n1 || true)"
[ -n "$header" ] || fail "CHANGELOG.md has no \"## $base\" section"
if [ "$prerelease" = false ] && echo "$header" | grep -qi unreleased; then
  fail "CHANGELOG.md section \"$header\" is still marked Unreleased: date it before releasing $version"
fi

notes="$(awk -v header="$header" '
  $0 == header { found = 1; next }
  found && /^## / { exit }
  found { print }
' "$root/CHANGELOG.md" | sed -e '/./,$!d')"
[ -n "$notes" ] || fail "CHANGELOG.md section \"$header\" is empty"

echo "$notes"
