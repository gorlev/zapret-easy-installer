<div align="center">

# Zapret Easy Installer

**One-command installer for [zapret](https://github.com/bol-van/zapret) and [zapret2](https://github.com/bol-van/zapret2), the open-source DPI bypass tools by bol-van.**

[![Linux and macOS](https://github.com/gorlev/zapret-easy-installer/actions/workflows/unix.yml/badge.svg)](https://github.com/gorlev/zapret-easy-installer/actions/workflows/unix.yml)
[![Windows](https://github.com/gorlev/zapret-easy-installer/actions/workflows/windows.yml/badge.svg)](https://github.com/gorlev/zapret-easy-installer/actions/workflows/windows.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Platforms](https://img.shields.io/badge/platforms-Linux%20%7C%20OpenWrt%20%7C%20macOS%20%7C%20Windows-informational)

</div>

zapret bypasses ISP blocking and throttling based on Deep Packet Inspection (DPI) by changing how your traffic looks on the wire. It is not a VPN: it does not hide your IP address or encrypt your traffic.

This unofficial installer downloads the official, unmodified files, checks them and guides you through the setup.

## Quick start

### Linux, macOS and OpenWrt

```bash
sh -c "$(curl -fsSL https://raw.githubusercontent.com/gorlev/zapret-easy-installer/main/install_zapret.sh 2>/dev/null || wget -qO- https://raw.githubusercontent.com/gorlev/zapret-easy-installer/main/install_zapret.sh)"
```

On Linux and macOS, the script asks for root privileges through `sudo`. On OpenWrt, log in as `root` first.

### Windows

Run in PowerShell:

```powershell
irm https://raw.githubusercontent.com/gorlev/zapret-easy-installer/main/install_zapret.ps1 | iex
```

Alternatively, download and double-click [`install_zapret.bat`](https://github.com/gorlev/zapret-easy-installer/raw/main/install_zapret.bat). Accept the administrator prompt to open the menu.

## Choosing a version

| | **zapret** (default) | **zapret2** |
|---|---|---|
| Best for | Most users | Advanced users |
| Status | Mature and stable | Under active development |
| Strategies | Built-in options | Customizable Lua scripts |
| Platforms | Linux, OpenWrt, Windows, macOS (`tpws` only) | Linux, OpenWrt, Windows |
| Location (Unix) | `/opt/zapret` | `/opt/zapret2` |

> [!NOTE]
> Do not run both at the same time: their firewall rules conflict. To switch, uninstall one before installing the other.

## Supported platforms

| Platform | Notes |
|---|---|
| Linux | systemd and OpenRC. On other init systems, autostart must be set up manually. |
| OpenWrt | Uses the `openwrt-embedded` package and the built-in firewall |
| macOS | Intel and Apple Silicon, zapret only |
| Windows 8, 10, 11 (x64) | Uses [zapret-win-bundle](https://github.com/bol-van/zapret-win-bundle) |
| Windows 11 (ARM64) | Requires test-signing mode, see [Troubleshooting](#troubleshooting) |
| Windows 7 (x64) | May need extra steps, see [Troubleshooting](#troubleshooting) |

## After installation

No single strategy works with every ISP, and the example strategy may not work with yours. To find and apply one:

| Step | Linux, OpenWrt, macOS | Windows menu |
|---|---|---|
| 1. Find a strategy | `/opt/zapret/blockcheck.sh` | **1** |
| 2. Apply it | Edit `NFQWS_OPT` or `TPWS_OPT` in `/opt/zapret/config` | **4** |
| 3. Test it | `systemctl restart zapret` or `/etc/init.d/zapret restart`<br>macOS: `/opt/zapret/init.d/macos/zapret restart` | **2** |
| 4. Start it automatically | Already set up by the installer | **3** |

Run the Unix commands as root. For zapret2, use `/opt/zapret2/blockcheck2.sh`, `NFQWS2_OPT` in `/opt/zapret2/config` and the `zapret2` service.

Strategy documentation: [zapret](https://github.com/bol-van/zapret/blob/master/docs/readme.en.md) · [zapret2](https://github.com/bol-van/zapret2/blob/master/docs/manual.en.md)

## Updating and uninstalling

**Update:** run the installer again.
- On Linux, OpenWrt and macOS, it offers to keep your configuration.
- On Windows, it keeps your strategy files, the host lists in `zapret-winws\files` and any files you added, then restarts the service if it was running.

**Uninstall:**
- Linux, OpenWrt and macOS: run `/opt/zapret/uninstall_easy.sh` as root, then delete `/opt/zapret`. For zapret2, use `/opt/zapret2`.
- Windows: run the installer and choose **7**. This removes the services, the WinDivert driver and the whole install folder.

## Options

### `install_zapret.sh`

| Flag | Environment variable | Description |
|---|---|---|
| `--flavor 1\|2` | `ZAPRET_FLAVOR` | `1` = zapret, `2` = zapret2 |
| `--version TAG` | `ZAPRET_VERSION` | Install a specific release, e.g. `v72.13`. It must include `sha256sum.txt`. |
| `--blockcheck`, `--no-blockcheck` | `ZAPRET_BLOCKCHECK=1\|0` | Run or skip blockcheck before installing |
| `--keep-files` | `ZAPRET_KEEP_FILES=1` | Keep the downloaded files |
| `-h`, `--help` | | Show help |

These options skip this installer's questions. zapret's own setup remains interactive.

### `install_zapret.ps1`

| Parameter | Environment variable | Description |
|---|---|---|
| `-Flavor 1\|2` | `ZAPRET_FLAVOR` | `1` = zapret, `2` = zapret2 |
| `-InstallDir <path>` | `ZAPRET_DIR` | Install folder, default `C:\zapret`. Must be new, empty or an existing zapret folder. Avoid spaces in the path. |
| `-SkipDownload` | | Open the menu without updating |

## Troubleshooting

| Problem | Solution |
|---|---|
| Sites still do not open | Run blockcheck and apply the strategy it finds. Stop other VPN, proxy or DPI bypass tools. If your ISP also blocks through DNS, enable encrypted DNS. |
| Windows: antivirus blocks `winws.exe` or `WinDivert64.sys` | WinDivert is a packet capture driver that some antivirus products flag. Compare it with the [official release](https://reqrypt.org/windivert.html), then add an exclusion for `C:\zapret`. |
| Windows: WinDivert does not load | ARM64: run `C:\zapret\arm64\install_arm64.cmd` and reboot.<br>Windows 7: install the ESU updates or run `C:\zapret\win7\install_win7.cmd`.<br>Windows 8 and later: Secure Boot may block the driver on some systems. |
| Windows: the service does not run | Use menu option **2** to see the error, correct the strategy file, then install the service again. |
| Checksum error | The files could not be verified or do not match. Try again later or from another network. |
| The latest release cannot be determined | Check your connection to GitHub, or pass a release with `--version`. |
| OpenWrt: `wget` reports an SSL error | Run `opkg update && opkg install ca-bundle libustream-mbedtls`. |

## Security

- All zapret files come from the official `bol-van` repositories on GitHub.
- **Linux, OpenWrt and macOS:** every binary is checked against the release's `sha256sum.txt` before anything from the package runs. If verification is not possible, the installation stops.
- **Windows:** the bundle has no checksums of its own. The installer compares `winws.exe` or `winws2.exe` with the latest official release and only warns if they differ, which is normal when the bundle is newer. When the GitHub API is available, the exact bundle commit is saved in `BUNDLE_COMMIT.txt`.

To review the script before running it:

```bash
curl -fsSLO https://raw.githubusercontent.com/gorlev/zapret-easy-installer/main/install_zapret.sh
less install_zapret.sh
sh install_zapret.sh
```

## Support and credits

Report installer problems [here](https://github.com/gorlev/zapret-easy-installer/issues) and zapret problems in the official repositories.

zapret, zapret2 and zapret-win-bundle are developed by [bol-van](https://github.com/bol-van). [WinDivert](https://reqrypt.org/windivert.html) is developed by basil00.

## Disclaimer and license

You are responsible for complying with your local laws and your ISP's terms. The software is provided without warranty.

The installer scripts are released under the [MIT License](LICENSE). zapret, zapret2 and their components keep their own licenses.
