#!/usr/bin/env bash
# Build self-contained Readarr release tarballs directly on this machine.
# Needs the .NET 6 SDK, Node.js (16 or newer) and yarn 1.x.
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

[[ $# -ge 1 && $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Usage: $0 <version, e.g. 1.0.2> [rid...]" >&2; exit 1; }
VERSION=$1; shift
if [[ $# -gt 0 ]]; then RIDS=("$@"); else RIDS=(linux-x64 linux-arm64); fi

for tool in dotnet node yarn; do
    command -v "$tool" >/dev/null || { echo "$tool is required but not on PATH" >&2; exit 1; }
done
dotnet --list-sdks | grep -q '^6\.0\.' || { echo ".NET 6 SDK is required" >&2; exit 1; }

# webpack 5.46 uses MD4 hashes, which the OpenSSL 3 in Node 17+ only allows in legacy mode
if [[ $(node -p 'process.versions.node.split(".")[0]') -ge 17 ]]; then
    export NODE_OPTIONS="${NODE_OPTIONS:-} --openssl-legacy-provider"
fi

export READARRVERSION="$VERSION.0" BUILD_SOURCEBRANCHNAME=develop
export DOTNET_CLI_TELEMETRY_OPTOUT=1

# build.sh writes the version into these files; put them back afterwards
STAMPED=(src/Directory.Build.props macOS/Readarr.app/Contents/Info.plist)
SAVE=$(mktemp -d)
for f in "${STAMPED[@]}"; do mkdir -p "$SAVE/$(dirname "$f")"; cp -p "$f" "$SAVE/$f"; done
trap 'for f in "${STAMPED[@]}"; do cp -p "$SAVE/$f" "$f"; done; rm -rf "$SAVE"' EXIT

mkdir -p dist
for rid in "${RIDS[@]}"; do
    echo "=== Building $rid ($VERSION)"
    # Backend first: it wipes _output, which is where the UI lands.
    ./build.sh --backend -f net6.0 -r "$rid"
    ./build.sh --frontend
    ./build.sh --packages -f net6.0 -r "$rid"
    install -m 0755 deploy/update.sh "_artifacts/$rid/net6.0/Readarr/update.sh"
    # root as owner, so the local login name does not end up in a public download
    tar --owner=root:0 --group=root:0 -C "_artifacts/$rid/net6.0" -czf "dist/Readarr.$rid.tar.gz" Readarr
    echo "=== dist/Readarr.$rid.tar.gz"
done

# Remove intermediate build output; keep dist/ and node_modules/
rm -rf _output _artifacts _tests _temp
ls -lh dist/
