#!/usr/bin/env bash
# Readarr installer (custom build) — installs as a systemd service.
#
# Usage (as root / with sudo):
#   sudo ./install.sh [options]
#
# Options:
#   --user NAME        Service user (default: readarr; created if missing).
#                      Use the same user/group as your other *arr apps or
#                      download client so file permissions line up.
#   --group NAME       Service group (default: media; created if missing)
#   --port N           Port to open in firewalld (default: 8787)
#   --tarball FILE     Install from a local Readarr.<rid>.tar.gz instead of
#                      downloading the GitHub release
#   --version TAG      Release tag to download (default: latest)
#   --repo OWNER/NAME  GitHub repo holding the releases
#                      (default: treelinesoftware/readarr)
#   --uninstall        Stop and remove the service and program files
#                      (keeps the data folder)
#
# Layout:
#   /opt/readarr/bin        program files (owned by the service user so
#                           Readarr can update itself from System > Updates)
#   /opt/readarr/package_info   tells Readarr to update with bin/update.sh
#   /etc/sudoers.d/readarr  lets the service user restart the service
#   /var/lib/readarr        data (config.xml, database, logs, backups)
#   /etc/systemd/system/readarr.service
set -euo pipefail

APP=readarr
APP_USER=readarr
APP_GROUP=media
PORT=8787
TARBALL=""
VERSION=latest
REPO=treelinesoftware/readarr
UNINSTALL=0

INSTALL_DIR=/opt/readarr
DATA_DIR=/var/lib/readarr
UNIT=/etc/systemd/system/readarr.service
SUDOERS=/etc/sudoers.d/readarr

die() { echo "ERROR: $*" >&2; exit 1; }
info() { echo ">>> $*"; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user) APP_USER=$2; shift 2 ;;
        --group) APP_GROUP=$2; shift 2 ;;
        --port) PORT=$2; shift 2 ;;
        --tarball) TARBALL=$(realpath "$2"); shift 2 ;;
        --version) VERSION=$2; shift 2 ;;
        --repo) REPO=$2; shift 2 ;;
        --uninstall) UNINSTALL=1; shift ;;
        -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
        *) die "Unknown option: $1" ;;
    esac
done

[[ $EUID -eq 0 ]] || die "Run as root (sudo $0 $*)"
command -v systemctl >/dev/null || die "systemd is required"

if [[ $UNINSTALL -eq 1 ]]; then
    info "Uninstalling Readarr (data in $DATA_DIR is kept)"
    systemctl disable --now readarr 2>/dev/null || true
    rm -f "$UNIT" "$SUDOERS"
    systemctl daemon-reload
    rm -rf "$INSTALL_DIR"
    info "Done. Remove $DATA_DIR yourself if you no longer need it."
    exit 0
fi

# --- Architecture -----------------------------------------------------------
case "$(uname -m)" in
    x86_64|amd64) RID=linux-x64 ;;
    aarch64|arm64) RID=linux-arm64 ;;
    *) die "Unsupported architecture: $(uname -m)" ;;
esac
ASSET="Readarr.$RID.tar.gz"
info "Architecture: $RID"

# --- Dependencies -----------------------------------------------------------
info "Installing dependencies (sqlite, icu, curl)"
if command -v apt-get >/dev/null; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    ICU_PKG=$(apt-cache search --names-only '^libicu[0-9]+$' | awk '{print $1}' | sort -V | tail -1)
    apt-get install -y -qq curl sqlite3 ca-certificates ${ICU_PKG} >/dev/null
elif command -v dnf >/dev/null || command -v yum >/dev/null; then
    # Only request what's missing (RHEL ships curl-minimal, which conflicts with curl)
    PKGS=()
    command -v curl >/dev/null || PKGS+=(curl)
    rpm -q sqlite-libs >/dev/null 2>&1 || PKGS+=(sqlite-libs)
    rpm -q libicu >/dev/null 2>&1 || PKGS+=(libicu)
    if [[ ${#PKGS[@]} -gt 0 ]]; then
        "$(command -v dnf || command -v yum)" install -y -q "${PKGS[@]}" >/dev/null
    fi
elif command -v pacman >/dev/null; then
    pacman -Sy --noconfirm --needed curl sqlite icu >/dev/null
else
    echo "WARNING: unknown package manager; make sure sqlite and libicu are installed" >&2
fi

# --- Get the package --------------------------------------------------------
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

if [[ -n "$TARBALL" ]]; then
    [[ -f "$TARBALL" ]] || die "Tarball not found: $TARBALL"
    cp "$TARBALL" "$WORK/$ASSET"
else
    info "Downloading $ASSET ($VERSION) from github.com/$REPO"
    if [[ "$VERSION" == latest ]]; then
        URL="https://github.com/$REPO/releases/latest/download/$ASSET"
    else
        URL="https://github.com/$REPO/releases/download/$VERSION/$ASSET"
    fi
    curl -fL --progress-bar -o "$WORK/$ASSET" "$URL" || die "Could not download $URL"
fi

tar -xzf "$WORK/$ASSET" -C "$WORK"
[[ -x "$WORK/Readarr/Readarr" ]] || die "Package does not contain Readarr/Readarr"

# --- User / group -----------------------------------------------------------
getent group "$APP_GROUP" >/dev/null || { info "Creating group $APP_GROUP"; groupadd --system "$APP_GROUP"; }
if ! id "$APP_USER" >/dev/null 2>&1; then
    info "Creating user $APP_USER"
    useradd --system --gid "$APP_GROUP" --home-dir "$DATA_DIR" --no-create-home --shell /usr/sbin/nologin "$APP_USER"
else
    # Existing user: make sure it's in the group
    id -nG "$APP_USER" | tr ' ' '\n' | grep -qx "$APP_GROUP" || usermod -aG "$APP_GROUP" "$APP_USER"
fi

# --- Install ----------------------------------------------------------------
if systemctl is-active --quiet readarr; then
    info "Stopping running Readarr"
    systemctl stop readarr
fi

info "Installing to $INSTALL_DIR"
rm -rf "$INSTALL_DIR/bin" "$INSTALL_DIR/bin.old" "$INSTALL_DIR/bin.new" "$INSTALL_DIR/bin.unpack"
mkdir -p "$INSTALL_DIR" "$DATA_DIR"
mv "$WORK/Readarr" "$INSTALL_DIR/bin"
[[ -f "$INSTALL_DIR/bin/update.sh" ]] || die "Package does not contain update.sh"
cat > "$INSTALL_DIR/package_info" <<EOF
PackageVersion=custom
PackageAuthor=treelinesoftware
UpdateMethod=Script
Branch=develop
EOF
# The service user owns the program files so the in-app updater can replace them
chown -R "$APP_USER:$APP_GROUP" "$INSTALL_DIR"
chown root:root "$INSTALL_DIR/package_info"
chmod -R u=rwX,go=rX "$INSTALL_DIR"
chmod 0755 "$INSTALL_DIR/bin/Readarr" "$INSTALL_DIR/bin/update.sh"

# Let the service user restart Readarr after an in-app update (that command only)
if [[ -d /etc/sudoers.d ]] && command -v visudo >/dev/null; then
    SYSTEMCTL=$(command -v systemctl)
    echo "$APP_USER ALL=(root) NOPASSWD: $SYSTEMCTL restart readarr" > "$SUDOERS.tmp"
    chmod 0440 "$SUDOERS.tmp"
    if visudo -cf "$SUDOERS.tmp" >/dev/null; then
        mv "$SUDOERS.tmp" "$SUDOERS"
    else
        rm -f "$SUDOERS.tmp"
        echo "WARNING: could not add sudoers rule; in-app updates will restart Readarr by killing it" >&2
    fi
fi
chown -R "$APP_USER:$APP_GROUP" "$DATA_DIR"
chmod 0775 "$DATA_DIR"

# SELinux: make the binary executable by systemd
if command -v restorecon >/dev/null; then restorecon -R "$INSTALL_DIR" "$DATA_DIR" 2>/dev/null || true; fi

cat > "$UNIT" <<EOF
[Unit]
Description=Readarr (ebook/audiobook manager)
After=network-online.target
Wants=network-online.target

[Service]
User=$APP_USER
Group=$APP_GROUP
UMask=0002
Type=simple
ExecStart=$INSTALL_DIR/bin/Readarr -nobrowser -data=$DATA_DIR
TimeoutStopSec=20
KillMode=process
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now readarr

# --- Firewall ---------------------------------------------------------------
if command -v firewall-cmd >/dev/null && firewall-cmd --state >/dev/null 2>&1; then
    info "Opening port $PORT/tcp in firewalld"
    firewall-cmd --permanent --add-port="$PORT/tcp" >/dev/null
    firewall-cmd --reload >/dev/null
elif command -v ufw >/dev/null && ufw status 2>/dev/null | grep -q "Status: active"; then
    info "Opening port $PORT/tcp in ufw"
    ufw allow "$PORT/tcp" >/dev/null
fi

# --- Verify -----------------------------------------------------------------
info "Waiting for Readarr to start..."
for _ in $(seq 1 30); do
    if curl -fs -o /dev/null "http://127.0.0.1:$PORT/"; then
        IP=$( (hostname -I 2>/dev/null || ip -4 -o route get 1.1.1.1 2>/dev/null | grep -o 'src [0-9.]*' | cut -d' ' -f2) | awk '{print $1}' || true)
        info "Readarr is running: http://${IP:-localhost}:$PORT"
        info "Service: systemctl status readarr   Logs: journalctl -u readarr -f"
        exit 0
    fi
    sleep 2
done
echo "WARNING: Readarr did not answer on port $PORT within 60s." >&2
echo "Check: systemctl status readarr ; journalctl -u readarr -n 50" >&2
exit 1
