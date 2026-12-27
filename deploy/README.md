# Installing this Readarr build

Prebuilt packages (linux-x64 and linux-arm64) are attached to this repo's
GitHub Releases. `install.sh` downloads the right one and installs Readarr as a
systemd service.

## Install on a new machine

```bash
curl -fLO https://github.com/treelinesoftware/readarr/releases/latest/download/install.sh
sudo bash install.sh
```

Readarr will be at `http://<machine-ip>:8787`.

### Tell Readarr where your books are

Readarr has a Books section and an Audiobooks section. Give each its folder: it is
where Readarr keeps that type and scans for what you already have. The folders are
added as root folders (Settings → Media Management) and created if missing:

```bash
sudo bash install.sh --library /media/ebooks --audiobook-library /media/audiobooks
```

Both options can be repeated, and re-running with folders already set up is fine.
The two sections' folders can't be inside each other.

### Match your other apps' permissions

If Sonarr/Radarr/your download client run as a particular user or group, install
Readarr with the same ones so it can read and move downloaded files:

```bash
sudo bash install.sh --user readarr --group media
```

To check what your other apps use, run `systemctl cat sonarr | grep -E 'User|Group'`
(or look at the `PUID`/`PGID` of their Docker containers).

### Offline install

Download `install.sh` and `Readarr.linux-x64.tar.gz` (or `linux-arm64`) from the
Releases page, copy them to the machine, then:

```bash
sudo bash install.sh --tarball Readarr.linux-x64.tar.gz
```

## Where things go

| Path | What |
|---|---|
| `/opt/readarr/bin` | Program files (previous version kept in `bin.old`) |
| `/opt/readarr/update.log` | Log of in-app updates |
| `/var/lib/readarr` | Data: config, database, logs, backups |
| `/etc/systemd/system/readarr.service` | Service |
| `/etc/sudoers.d/readarr` | Lets Readarr restart its own service after an update |

## Updating

Readarr checks this repo's GitHub releases. When a new one is out, **System**
shows a "New update is available" notice; go to **System → Updates** and click
**Install Latest**. Readarr downloads the release, checks it, takes a backup,
swaps in the new version and restarts itself. Your data is kept.

Re-running `install.sh` also updates, and repairs the install if anything is off.

## Managing it

```bash
systemctl status readarr
sudo systemctl restart readarr
journalctl -u readarr -f
sudo bash install.sh --uninstall    # keeps /var/lib/readarr
```

## Building a new release

Builds directly on your machine. Needs the .NET 6 SDK, Node.js (16 or newer) and
yarn 1.x (`npm install -g yarn`).

Each release needs a higher version number than the last; it is what the
in-app updater compares.

```bash
./deploy/build-release.sh 1.0.3
gh release create v1.0.3-custom dist/*.tar.gz deploy/install.sh -R treelinesoftware/readarr \
    --target develop --title "Readarr custom build v1.0.3" --notes "- Fixed ..."
```

Each line of the release notes shows up in System → Updates; lines starting
with "Fix" are listed as fixes.
