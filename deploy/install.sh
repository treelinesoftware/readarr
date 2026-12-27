#!/usr/bin/env bash
# Readarr installer (custom build) — installs as a systemd service.
#
# Usage (as root / with sudo):
#   sudo ./install.sh [options]
#
# Examples:
#   sudo ./install.sh --library /media/ebooks --audiobook-library /media/audiobooks
#
# Options:
#   --library DIR      Folder for the Books section: where Readarr keeps ebooks
#                      and looks for the ones you already have. Added as a root
#                      folder (eBook profile); created if missing. Repeatable.
#   --audiobook-library DIR
#                      Same for the Audiobooks section (Spoken profile).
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
LIBRARIES=()

INSTALL_DIR=/opt/readarr
DATA_DIR=/var/lib/readarr
UNIT=/etc/systemd/system/readarr.service
SUDOERS=/etc/sudoers.d/readarr

die() { echo "ERROR: $*" >&2; exit 1; }
info() { echo ">>> $*"; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --library) LIBRARIES+=("Books:$2"); shift 2 ;;
        --audiobook-library) LIBRARIES+=("Audiobooks:$2"); shift 2 ;;
        --user) APP_USER=$2; shift 2 ;;
        --group) APP_GROUP=$2; shift 2 ;;
        --port) PORT=$2; shift 2 ;;
        --tarball) TARBALL=$(realpath "$2"); shift 2 ;;
        --version) VERSION=$2; shift 2 ;;
        --repo) REPO=$2; shift 2 ;;
        --uninstall) UNINSTALL=1; shift ;;
        -h|--help) sed -n '2,40p' "$0"; exit 0 ;;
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
info "Installing dependencies (sqlite, icu, curl, python3)"
if command -v apt-get >/dev/null; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    ICU_PKG=$(apt-cache search --names-only '^libicu[0-9]+$' | awk '{print $1}' | sort -V | tail -1)
    apt-get install -y -qq curl sqlite3 ca-certificates python3 ${ICU_PKG} >/dev/null
elif command -v dnf >/dev/null || command -v yum >/dev/null; then
    # Only request what's missing (RHEL ships curl-minimal, which conflicts with curl)
    PKGS=()
    command -v curl >/dev/null || PKGS+=(curl)
    command -v python3 >/dev/null || PKGS+=(python3)
    rpm -q sqlite-libs >/dev/null 2>&1 || PKGS+=(sqlite-libs)
    rpm -q libicu >/dev/null 2>&1 || PKGS+=(libicu)
    if [[ ${#PKGS[@]} -gt 0 ]]; then
        "$(command -v dnf || command -v yum)" install -y -q "${PKGS[@]}" >/dev/null
    fi
elif command -v pacman >/dev/null; then
    pacman -Sy --noconfirm --needed curl sqlite icu python >/dev/null
else
    echo "WARNING: unknown package manager; make sure sqlite, libicu and python3 are installed" >&2
fi

# This build runs on .NET 6, which needs OpenSSL 3 or 1.1. Newer systems (such as
# Fedora 45) ship OpenSSL 4 by default, with OpenSSL 3 as a compatibility package.
has_libssl() { ldconfig -p 2>/dev/null | grep -qE 'libssl\.so\.(3|1\.1)[[:space:]]'; }
if ! has_libssl; then
    info "Installing OpenSSL 3 compatibility libraries"
    if command -v apt-get >/dev/null; then
        for pkg in libssl3t64 libssl3 libssl1.1; do
            apt-get install -y -qq "$pkg" >/dev/null 2>&1 && break
        done
    elif command -v dnf >/dev/null || command -v yum >/dev/null; then
        "$(command -v dnf || command -v yum)" install -y -q openssl3-libs >/dev/null 2>&1 || true
    elif command -v pacman >/dev/null; then
        pacman -S --noconfirm --needed openssl-3.0 >/dev/null 2>&1 || true
    fi
    has_libssl || die "Readarr needs OpenSSL 3 (libssl.so.3); install your distribution's OpenSSL 3 compatibility package and run this again"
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
STARTED=0
for _ in $(seq 1 30); do
    if curl -fs -o /dev/null "http://127.0.0.1:$PORT/"; then STARTED=1; break; fi
    sleep 2
done
if [[ $STARTED -eq 0 ]]; then
    echo "WARNING: Readarr did not answer on port $PORT within 60s." >&2
    echo "Check: systemctl status readarr ; journalctl -u readarr -n 50" >&2
    exit 1
fi

# --- Library folders --------------------------------------------------------
# Added through Readarr's API as root folders in the Books or Audiobooks section.
CONFIG="$DATA_DIR/config.xml"

add_library() {
    local section=$1 dir=$2
    if [[ ! -d "$dir" ]]; then
        info "Creating library folder $dir"
        mkdir -p "$dir"
        chown "$APP_USER:$APP_GROUP" "$dir"
        chmod 2775 "$dir"
    fi
    if ! runuser -u "$APP_USER" -- test -r "$dir" -a -w "$dir" -a -x "$dir"; then
        echo "WARNING: $APP_USER cannot read and write $dir, so Readarr can't use it." >&2
        echo "         Fix with e.g.: chgrp -R $APP_GROUP '$dir' && chmod -R g+rwX '$dir'" >&2
        return 1
    fi
    command -v python3 >/dev/null || { echo "WARNING: python3 not found" >&2; return 1; }
    local key
    key=$(grep -o '<ApiKey>[^<]*' "$CONFIG" | cut -d'>' -f2)
    python3 -I - "http://127.0.0.1:$PORT/api/v1" "$key" "$dir" "$section" <<'PY'
import json, os, sys, urllib.error, urllib.request

api, key, path, section = sys.argv[1:5]
profile = {"Books": "eBook", "Audiobooks": "Spoken"}[section]

def call(route, body=None):
    req = urllib.request.Request(api + route, method="POST" if body else "GET",
                                 data=json.dumps(body).encode() if body else None,
                                 headers={"X-Api-Key": key, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")
        try:
            detail = "; ".join(x.get("errorMessage", "") for x in json.loads(detail))
        except Exception:
            pass
        sys.exit(f"WARNING: Readarr refused {path}: {detail}")

path = os.path.realpath(path)
for f in call("/rootfolder"):
    if os.path.realpath(f["path"]) == path:
        print(f">>> Library folder {path} is already set up ({f.get('section', 'books')})")
        sys.exit(0)

quality = {p["name"]: p["id"] for p in call("/qualityprofile")}
metadata = {p["name"]: p["id"] for p in call("/metadataprofile")}
if profile not in quality:
    sys.exit(f"WARNING: no '{profile}' quality profile")

call("/rootfolder", {
    "name": os.path.basename(path) or path,
    "path": path,
    "section": section.lower(),
    "defaultQualityProfileId": quality[profile],
    "defaultMetadataProfileId": metadata.get("Standard", next(iter(metadata.values()))),
    "defaultMonitorOption": "all",
    "defaultNewItemMonitorOption": "all",
    "defaultTags": [],
    "isCalibreLibrary": False,
})
print(f">>> Added library folder {path} to {section} ({profile} profile)")
PY
}

if [[ ${#LIBRARIES[@]} -gt 0 ]]; then
    # Readarr sets up its profiles a few seconds after it starts answering
    for _ in $(seq 1 15); do grep -q '<ApiKey>' "$CONFIG" 2>/dev/null && break; sleep 2; done
    sleep 5
    for entry in "${LIBRARIES[@]}"; do
        add_library "${entry%%:*}" "${entry#*:}" \
            || echo "WARNING: add ${entry#*:} yourself in Settings > Media Management > Root Folders" >&2
    done
fi

IP=$( (hostname -I 2>/dev/null || ip -4 -o route get 1.1.1.1 2>/dev/null | grep -o 'src [0-9.]*' | cut -d' ' -f2) | awk '{print $1}' || true)
info "Readarr is running: http://${IP:-localhost}:$PORT"
info "Service: systemctl status readarr   Logs: journalctl -u readarr -f"
