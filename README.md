# wine-hqplayer

Run Signalyst **HQPlayer 4 Pro** on Linux under Wine/Proton.

Fixes the startup failure:

> Windows version is too old! Windows 10 or newer required!

## Root cause

HQPlayer does not use `GetVersionEx` for its version gate. It reads the LAN
Manager workstation version:

```c
/* HQPlayer4Pro.exe, GetWin32Version() (sub_140C12B40) */
if ( NetWkstaGetInfo(NULL, 0x66 /* WKSTA_INFO_102 */, &bufptr) != 0 )
    return 0xFFFFFFFF;
*major = *((DWORD *)bufptr + 6);   /* wki102_ver_major, offset 24 */
*minor = *((DWORD *)bufptr + 7);   /* wki102_ver_minor, offset 28 */
NetApiBufferFree(bufptr);
```

```c
/* startup check (sub_14003E5A0) */
if (GetWin32Version(&major, &minor) != 0)
    error("Failed to retrieve Windows version info!");
if (major < 10)
    error("Windows version is too old! Windows 10 or newer required!");
```

Wine implements `NetWkstaGetInfo` levels 100/101/102 in
`dlls/netapi32/netapi32.c` and fills those fields from `GetVersionExW()`.
`GetVersionExW()` is subject to the Windows 8+ manifest version lie, so an
unmanifested process gets **6.2** even when the prefix is configured as
Windows 10/11 (measured below). Native Windows reports the real NT version
(**10.x**) from this API, which is why HQPlayer works there.

Measured on this machine (prefix configured as Windows 11, build 22000):

| netapi32 implementation | `NetWkstaGetInfo(NULL, 102)` |
|---|---|
| stock Wine builtin | `ver_major=6 ver_minor=2` |
| this repository's patch / shim | `ver_major=10 ver_minor=0` |

## Fix 1 — source patch (durable)

`patches/0001-netapi32-report-real-nt-version.patch` replaces
`GetVersionExW()` with `RtlGetVersion()` in `NetWkstaGetInfo`. The prefix's
real NT version (`10.0.22000` here) is returned, matching native Windows.
The patch applies cleanly to the `wine-11.22` release tag.

```bash
scripts/build-wine.sh      # clones wine-11.22, applies the patch, builds
scripts/run-hqplayer.sh    # launches HQPlayer with that tree
```

The build tree defaults to `~/work/wine-build/wine-hqplayer` and can be
overridden with `WINE_SRC`, `WINE_TAG` and `JOBS`. `run-hqplayer.sh` accepts
`HQPLAYER_WINE` (Wine tree) and `HQPLAYER_PREFIX` (default
`~/Faugus/default`), and `--stop` to kill the app and its wineserver.

`ccache` is used automatically when available.

## Fix 2 — native shim (keeps the stock Proton/Faugus runner)

If you launch through Faugus with Proton-CachyOS, the stock Wine builtin still
reports 6.2. `shim/` builds a minimal native `netapi32.dll` that reports 10.0
and implements only the functions the HQPlayer process imports. It is loaded
**for `HQPlayer4Pro.exe` only** through a per-application DLL override, so the
rest of the prefix keeps Wine's stock netapi32.

```bash
shim/build-shim.sh
HQPLAYER_WINE_BIN="$HOME/.local/share/Steam/compatibilitytools.d/Proton-CachyOS Latest/files/bin/wine" \
    shim/install-shim.sh
```

`install-shim.sh` copies `netapi32.dll` next to the executable and sets:

```
HKCU\Software\Wine\AppDefaults\HQPlayer4Pro.exe\DllOverrides\netapi32 = native
```

`shim/uninstall-shim.sh` removes both.

The override is per application, not per Wine build: while it is installed it
also applies when HQPlayer is started from the patched Wine tree. Both
netapi32 implementations report 10.0, so either path works; the source patch
is what makes the launcher independent of the shim.

The exports cover every netapi32 function imported by any module that can end
up in the HQPlayer process, verified with `pefile` over the Proton wine
`x86_64-windows` directory and the application directory:

| module | imports |
|---|---|
| `HQPlayer4Pro.exe` | `NetWkstaGetInfo`, `NetApiBufferFree` |
| `Qt5Core.dll` | `NetApiBufferFree`, `NetShareEnum` |
| `msv1_0.dll` | `NetApiBufferFree`, `NetWkstaUserGetInfo` |

## KDE menu entry

```bash
scripts/install-desktop-entry.sh
```

This writes `~/.local/share/applications/hqplayer4pro.desktop` pointing at
`scripts/run-hqplayer.sh` and refreshes KDE's service cache, so the entry
appears in the Kickoff menu (Super key).

## Verified

- Stock Proton-CachyOS 11.0: `ver_major=6 ver_minor=2`; HQPlayer shows the
  error dialog.
- Shim installed: `ver_major=10 ver_minor=0`; HQPlayer 4 Pro starts and its
  main window opens under the stock Proton-CachyOS runner.
- Patched Wine 11.22 (`scripts/build-wine.sh`, fresh prefix):
  `ver_major=10 ver_minor=0`.
- HQPlayer 4 Pro launches under the patched Wine 11.22 tree with the real
  Faugus prefix.

Raw outputs and the IDA decompilation are in `evidence/`.

## Layout

```
patches/    Wine source patch (netapi32 / NetWkstaGetInfo)
scripts/    build-wine.sh, run-hqplayer.sh, install-desktop-entry.sh
shim/       native netapi32.dll shim for stock Proton/Faugus + install scripts
probe/      qver.c — prints NetWkstaGetInfo(102).ver_major/ver_minor
evidence/   measured probe outputs and disassembly
```

## License

Original scripts, shim and probe: MIT (see `LICENSE`).
`patches/` modifies Wine source and is distributed under the GNU LGPL 2.1 or
later, like Wine itself.
