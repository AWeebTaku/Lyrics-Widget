#!/usr/bin/env bash
# Builds the Arch package of the checked-out source: packaging/release/build-arch.sh <out dir>
# CI runs it in an archlinux container (see .github/workflows/release.yml); on Arch it works anywhere (needs base-devel,
# cmake, ninja and the widget's build dependencies). The version comes from plasmoid/metadata.json.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
out="$(mkdir -p "${1:?usage: build-arch.sh <out dir>}" && cd "$1" && pwd)"
version="$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['KPlugin']['Version'])" "$root/plasmoid/metadata.json")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# the source as it is checked in (or the working tree when this is not a git checkout), as lyric-widget-<version>/
if git -C "$root" rev-parse --git-dir >/dev/null 2>&1; then
    git -C "$root" archive --prefix="lyric-widget-$version/" -o "$work/lyric-widget-$version.tar.gz" HEAD
else
    tar -C "$root" --exclude=./build --transform "s,^\./,lyric-widget-$version/," -czf "$work/lyric-widget-$version.tar.gz" .
fi
cp "$root/packaging/release/PKGBUILD" "$work/"
cd "$work"
LW_VERSION="$version" makepkg --force --syncdeps --noconfirm --cleanbuild
cp ./*.pkg.tar.zst "$out/"
echo "built: $(ls "$out"/*.pkg.tar.zst)"
