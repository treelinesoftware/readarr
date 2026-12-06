# Installing this Readarr build

Prebuilt packages (linux-x64 and linux-arm64) are attached to this repo's
GitHub Releases. `install.sh` downloads the right one and installs Readarr as a
systemd service.

## Install on a new machine

The repo is private, so the machine needs GitHub access. The easiest way is the
GitHub CLI:

```bash
gh auth login
gh release download -R treelinesoftware/readarr -p install.sh
sudo bash install.sh
```

Readarr will be at `http://<machine-ip>:8787`.

### Match your other apps' permissions

If Sonarr/Radarr/your download client run as a particular user or group, install
Readarr with the same ones so it can read and move downloaded files:

```bash
sudo bash install.sh --user readarr --group media
```

To check what your other apps use, run `systemctl cat sonarr | grep -E 'User|Group'`
(or look at the `PUID`/`PGID` of their Docker containers).

### Without the GitHub CLI

Download `install.sh` and `Readarr.linux-x64.tar.gz` (or `linux-arm64`) from the
Releases page, copy them to the machine, then:

```bash
sudo bash install.sh --tarball Readarr.linux-x64.tar.gz
```

## Where things go

| Path | What |
|---|---|
| `/opt/readarr/bin` | Program files |
| `/var/lib/readarr` | Data: config, database, logs, backups |
| `/etc/systemd/system/readarr.service` | Service |

Readarr's built-in updater is turned off (it would replace this build with
the official one). To update, run `install.sh` again. Your data is kept.

## Managing it

```bash
systemctl status readarr
sudo systemctl restart readarr
journalctl -u readarr -f
sudo bash install.sh --uninstall    # keeps /var/lib/readarr
```

## Building a new release

Needs podman or docker. No local .NET or Node needed.

```bash
./deploy/build-release.sh
gh release create v<version> dist/*.tar.gz deploy/install.sh -R treelinesoftware/readarr
```
