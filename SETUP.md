# Installing DionOS on the iPhone (WSL + xtool)

## One-time setup (already done)
- **xtool** 1.24.0 AppImage at `~/.local/bin/xtool`; `xtool setup` done with `Xcode_27.1.xip`
  (iOS SDK shows as `darwin` in `swift sdk list`).
- **Windows:** usbipd-win installed (`C:\Program Files\usbipd-win\`).
- **WSL packages:** `usbmuxd libimobiledevice-utils usbutils zip ideviceinstaller`
  (`zip` is required — xtool fails at "Packaging" without it).
- **Patched usbmuxd** (see "Why the patched usbmuxd" below):
  - source: `~/src/usbmuxd-zlp` (branch `fix-usbipd-zlp`, commit `4afca63`)
  - binary: `/usr/local/sbin/usbmuxd`
  - enabled by `/etc/systemd/system/usbmuxd.service.d/override.conf`:
    ```ini
    [Service]
    ExecStart=
    ExecStart=/usr/local/sbin/usbmuxd --user usbmux --systemd
    ```

## Every install
1. Plug in the iPhone, unlock it.
2. **Admin PowerShell** (not WSL!):
   ```powershell
   usbipd attach --wsl --busid 2-2 --auto-attach
   ```
   Leave it open. Check the busid with `usbipd list` if it changed.
3. **WSL:**
   ```bash
   cd ~/DionOS && xtool dev run --usb
   ```
- `usbmuxd` is started by systemd automatically — don't run `sudo usbmuxd` by hand.
- With a free Apple ID the app expires after 7 days; just run the install again.

## If the install doesn't work

**Check the connection:**
```bash
pgrep -a usbmuxd          # must show /usr/local/sbin/usbmuxd (the patched one)
lsusb | grep -i apple     # phone visible in WSL?
idevice_id -l             # usbmuxd sees it?
idevicepair validate      # pairing OK? if not: idevicepair pair + tap Trust
ideviceinfo -k ProductVersion
```

**Stuck at `[Connecting] 100%`, `AFC Write error`, or `Mux error (-8)`:**
usbmuxd is wedged. Ctrl+C won't stop xtool — use `pkill -9 xtool` from another terminal. Then reset, in this order:
1. PowerShell: close the attach window, `usbipd detach --busid 2-2`
2. WSL: `sudo systemctl stop usbmuxd && sudo pkill -9 usbmuxd`
3. Unplug the phone, wait 5 s, plug in, unlock.
4. PowerShell: `usbipd attach --wsl --busid 2-2 --auto-attach`
5. WSL: `sudo systemctl start usbmuxd`, then check `pgrep -a usbmuxd`.

If `pgrep` shows `/usr/sbin/usbmuxd` instead of `/usr/local/sbin/...`, the override is gone
(e.g. after an upgrade) — recreate the `override.conf` above, then `sudo systemctl daemon-reload`.

**See why it failed:**
```bash
sudo journalctl -u usbmuxd -n 40 --no-pager
```

**Widget / app group:** the app has a widget extension (`DionWidget`) and an app group
(`DionApp.entitlements`, `DionWidget.entitlements`). xtool registers them on your Apple ID as
`XTL-<id>.com.dion.DionOS.DionWidget` and `group.XTL-<id>.com.dion.DionOS`. A free Apple ID allows
10 new App IDs per 7 days, so an error about App IDs means waiting. If the widget shows
"Open the app once", open DionOS so it writes `widget.json` to the group folder.
If an extension ever ends up empty (no code), check the `-u _main` linker flag in Package.swift.

**Phone side:** Developer Mode on (Settings → Privacy & Security), developer trusted
(Settings → General → VPN & Device Management), screen unlocked during install.

## Why the patched usbmuxd
usbipd-win drops zero-length USB packets ([usbipd-win#924](https://github.com/dorssel/usbipd-win/issues/924), unfixed as of Nov 2026).
Stock usbmuxd 1.1.1 relies on them, so the first file upload stalls with
`message was too large (65536 bytes, max = 65535)` in the log.
The patch from [usbmuxd PR #292](https://github.com/libimobiledevice/usbmuxd/pull/292) avoids sending them.

Rebuild (e.g. after an update):
```bash
cd ~/src/usbmuxd-zlp && ./autogen.sh --prefix=/usr/local && make -j"$(nproc)"
sudo install -m 755 src/usbmuxd /usr/local/sbin/usbmuxd && sudo systemctl restart usbmuxd
```

Undo (back to Ubuntu's usbmuxd):
```bash
sudo rm -r /etc/systemd/system/usbmuxd.service.d && sudo systemctl daemon-reload && sudo systemctl restart usbmuxd
```
