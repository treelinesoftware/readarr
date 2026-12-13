#!/usr/bin/env bash
# Readarr in-app updater (custom build). Readarr runs this after it has downloaded
# and verified a new release package:
#
#   update.sh <readarr pid> <update sandbox folder> <path to Readarr binary> [args]
#
# It unpacks the new version next to the current one, swaps the folders, then restarts
# the systemd service. The previous version is kept in <install>/bin.old.
# Runs as the service user, so <install> must be writable by it (install.sh sets that up).
set -euo pipefail

PID=$1
SANDBOX=$2
EXE=$3

BIN=$(dirname "$(realpath "$EXE")")
INSTALL=$(dirname "$BIN")
LOG="$INSTALL/update.log"

exec >>"$LOG" 2>&1
echo "=== $(date '+%F %T') updating Readarr (pid $PID) from $SANDBOX"

PACKAGE=$(find "$SANDBOX" -maxdepth 1 -name 'Readarr.*.tar.gz' | head -1)
[[ -n "$PACKAGE" ]] || { echo "No package in $SANDBOX"; exit 1; }

# Unpack with tar so file permissions are kept
rm -rf "$INSTALL/bin.new" "$INSTALL/bin.unpack"
mkdir "$INSTALL/bin.unpack"
tar -xzf "$PACKAGE" -C "$INSTALL/bin.unpack"
[[ -x "$INSTALL/bin.unpack/Readarr/Readarr" ]] || { echo "Package has no Readarr/Readarr"; rm -rf "$INSTALL/bin.unpack"; exit 1; }
mv "$INSTALL/bin.unpack/Readarr" "$INSTALL/bin.new"
rmdir "$INSTALL/bin.unpack"

# Swap folders. The running Readarr keeps its already-open files, so this is safe.
rm -rf "$INSTALL/bin.old"
mv "$BIN" "$INSTALL/bin.old"
mv "$INSTALL/bin.new" "$BIN"
command -v restorecon >/dev/null && restorecon -R "$BIN" >/dev/null 2>&1 || true
echo "Installed new version into $BIN"

rm -rf "$SANDBOX" || true

# Restart. install.sh allows the service user to run exactly this command through sudo.
if sudo -n systemctl restart readarr; then
    echo "Restarted readarr service"
else
    # No sudo rule: kill Readarr so systemd (Restart=on-failure) starts the new version
    echo "sudo restart not allowed, killing pid $PID so systemd restarts it"
    kill -KILL "$PID"
fi
