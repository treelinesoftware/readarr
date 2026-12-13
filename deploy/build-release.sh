#!/usr/bin/env bash
# Build self-contained Readarr release tarballs using podman (or docker).
# No local .NET or Node install needed.
#
#   ./deploy/build-release.sh 1.0.2               # builds linux-x64 and linux-arm64
#   ./deploy/build-release.sh 1.0.2 linux-x64     # just one runtime
#
# The version is shown in System > Status and is what the in-app updater compares,
# so it must match the release tag (v1.0.2-custom) and go up with every release.
#
# Output: dist/Readarr.<rid>.tar.gz
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT=$PWD

[[ $# -ge 1 && $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Usage: $0 <version, e.g. 1.0.2> [rid...]" >&2; exit 1; }
VERSION=$1; shift
if [[ $# -gt 0 ]]; then RIDS=("$@"); else RIDS=(linux-x64 linux-arm64); fi

CTR=$(command -v podman || command -v docker || true)
[[ -n "$CTR" ]] || { echo "podman or docker is required" >&2; exit 1; }

NODE_IMG=docker.io/library/node:16-bullseye
SDK_IMG=mcr.microsoft.com/dotnet/sdk:6.0

# build.sh writes the version into these files; put them back afterwards
STAMPED=(src/Directory.Build.props macOS/Readarr.app/Contents/Info.plist)
SAVE=$(mktemp -d)
for f in "${STAMPED[@]}"; do mkdir -p "$SAVE/$(dirname "$f")"; cp -p "$f" "$SAVE/$f"; done
trap 'for f in "${STAMPED[@]}"; do cp -p "$SAVE/$f" "$f"; done; rm -rf "$SAVE"' EXIT

run() {
    local img=$1; shift
    "$CTR" run --rm -v "$ROOT":/src:Z -w /src \
        -e READARRVERSION="$VERSION.0" -e BUILD_SOURCEBRANCHNAME=develop \
        "$img" "$@"
}

mkdir -p dist
for rid in "${RIDS[@]}"; do
    echo "=== Building $rid ($VERSION)"
    # Backend first: it wipes _output, which is where the UI lands.
    run "$SDK_IMG" ./build.sh --backend -f net6.0 -r "$rid"
    run "$NODE_IMG" ./build.sh --frontend
    run "$SDK_IMG" ./build.sh --packages -f net6.0 -r "$rid"
    install -m 0755 deploy/update.sh "_artifacts/$rid/net6.0/Readarr/update.sh"
    tar -C "_artifacts/$rid/net6.0" -czf "dist/Readarr.$rid.tar.gz" Readarr
    echo "=== dist/Readarr.$rid.tar.gz"
done

# Remove intermediate build output; keep dist/
rm -rf _output _artifacts _tests _temp node_modules
ls -lh dist/
