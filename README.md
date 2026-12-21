# Echo Show 15 (2nd gen, "cypress") — GhostLock root

Root the Echo Show 15 gen2 (Fire OS build **PS75751.7809N**, Amlogic T7,
kernel 5.4.125-ab7) using **GhostLock, CVE-2026-43499**, then install a
durable root and a launcher that survives reboots.

## How it works

1. **GhostLock primitive** — a futex-PI `remove_waiter()` use-after-free in
   `kernel/locking/rt_mutex.c`. The payload sprays and reclaims the waiter
   record to get an arbitrary read/write. (See `exploit/src/targets/
   cypress-PS75751.7809N/`.)
2. **Copy Fail page-cache patch** — an executable libc function entry
   (`android_gethostbynamefornetcontext`) is patched in the page cache with a
   `getuid()`-gated root stub. A root `netd` command handler calls the
   patched function, and the stub `execve`s `/system/bin/sh rootrun.sh`
   as root.
3. **One flip plants the boot hook** — `rootrun.sh` (rootrun7) writes
   `/product/etc/init/zlock.rc`, which init parses at every boot. It loads
   `ghost_grant.ko`, enables persistent adb on TCP 5555, and starts two
   services:
   - `ghost_root` (uid 0, shell domain) — enables the Kiosk Satellite
     HomeAlias, disables Amazon's home app, and loops executing any
     `rootcmd.sh` dropped in `/data/local/tmp/ghost/` (output to
     `ghost_root.log`).
   - `home_redirect` (shell) — watches logcat for HOME resolutions and
     launches the kiosk app if Amazon's home wins.
4. **Result** — real Kiosk Satellite (`me.jxl.kiosk_satellite`) installed via
   plain `adb install`, HomeAlias enabled, Kiosk auto-launches at boot and on
   HOME, persistent adb 5555, OTA packages frozen.

`ghost_grant.ko` also loads each boot, and as of 2026-12-20 it relaxes
SELinux to **Permissive** at load: `relax_selinux()` writes 0 to
`selinux_state.enforcing` (the byte at +1 in `struct selinux_state`,
file offset `0x01955028` in this Image) and touches nothing else. That
is what lets the uid-0 shell-domain services open block devices and
remount `/product` on every boot, not just during the ~1 s flip window.
See `notes/selinux-relax.md` for the two bugs it took to get right
(`selinux_state` is not in kallsyms, and clang's UBSan handle symbol is
not in the kernel). The durable root itself is still the uid-0
shell-domain service, not permissive.

## Effort and time

On the same firmware (PS75751.7809N), once the latest build is executed
it only took a few hours: build the payload, stage the persistence
scripts, run the flip loop until a flip lands, then reboot and verify.
A flip attempt takes seconds; a successful flip plants the hook
immediately, and one ordinary reboot (a few minutes) activates it. No
disassembly or soldering is required for the software route.

## Layout

- `exploit/src/` — payload source: `main.c`, `pipe.c`, `root.c`, `common.h`,
  `kernelsnitch/`, and the cypress target
  (`targets/cypress-PS75751.7809N/`).
- `exploit/build-cypress64.ps1` — builds the 64-bit payload for cypress.
- `exploit/mod/ghost_grant.c` — the boot kernel module.
- `persistence/rootrun7.sh` — the first-flip script that plants the hook.
- `persistence/ghost_root.sh` — the uid-0 root service script.
- `persistence/home-redirect.sh` — HOME watcher.
- `persistence/zlock.rc` — the init file installed at
  `/product/etc/init/zlock.rc`.

## Notes

- Offsets are for build **PS75751.7809N only** — re-derive them from the
  kernel image / disassembly for other firmwares.
- Entry point used here was a Live App Testing app running as an ordinary
  uid; any code-execution surface (adb shell, a browser bug, hardware)
  can drive the same binary.
- One flip suffices: stage the complete payload before flipping, the flip
  plants `/product/etc/init/zlock.rc`, and the next ordinary reboot
  activates it.
- Disable the OTA packages via the root loop so an update can't wipe the
  hook: `pm disable-user com.amazon.device.software.ota` and
  `com.amazon.device.software.ota.override`.

## Credits

Derived from **hoya-runtime-root** (BookCatKid, GPL-3.0) and the GhostLock
upstream by **NebuSec / IonStack** (`CVE-2026-43499`). See `CREDITS.md` and
`LICENSE`.

## License

GPL-3.0 (see `LICENSE`).
