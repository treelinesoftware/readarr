#!/usr/bin/env bash
# Build self-contained Readarr release tarballs using podman (or docker).
# No local .NET or Node install needed.
#
#   ./deploy/build-release.sh                 # builds linux-x64 and linux-arm64
#   ./deploy/build-release.sh linux-x64       # just one runtime
#
# Output: dist/Readarr.<rid>.tar.gz
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT=$PWD
if [[ $# -gt 0 ]]; then RIDS=("$@"); else RIDS=(linux-x64 linux-arm64); fi

CTR=$(command -v podman || command -v docker || true)
[[ -n "$CTR" ]] || { echo "podman or docker is required" >&2; exit 1; }

NODE_IMG=docker.io/library/node:16-bullseye
SDK_IMG=mcr.microsoft.com/dotnet/sdk:6.0

run() { local img=$1; shift; "$CTR" run --rm -v "$ROOT":/src:Z -w /src "$img" "$@"; }

mkdir -p dist
for rid in "${RIDS[@]}"; do
    echo "=== Building $rid"
    # Backend first: it wipes _output, which is where the UI lands.
    run "$SDK_IMG" ./build.sh --backend -f net6.0 -r "$rid"
    run "$NODE_IMG" ./build.sh --frontend
    run "$SDK_IMG" ./build.sh --packages -f net6.0 -r "$rid"
    tar -C "_artifacts/$rid/net6.0" -czf "dist/Readarr.$rid.tar.gz" Readarr
    echo "=== dist/Readarr.$rid.tar.gz"
done

# Remove intermediate build output; keep dist/
rm -rf _output _artifacts _tests _temp node_modules
ls -lh dist/
