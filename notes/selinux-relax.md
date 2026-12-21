# Durable Permissive SELinux (2026-12-20)

## Goal

`getenforce` = Permissive on every boot, not just in the ~1 s flip
window, so uid-0 shell-domain services can open block devices and
remount `/product` / partitions.

## Mechanism

- `ghost_grant.ko` is loaded at boot by `/product/etc/init/zlock.rc`
  (`on boot: insmod /product/etc/init/ghost_grant.ko`).
- In `grant_init()`, `relax_selinux()` writes 0 to
  `selinux_state.enforcing` (byte +1 in `struct selinux_state`,
  file offset `0x01955028` in the vendor Image).
- Only that byte is touched; disabled/checkreqprot/initialized
  keep their boot values.

## Two bugs found along the way

1. First build: clang emitted `__ubsan_handle_type_mismatch_v1` for
   the direct byte store, and that symbol is not in the kernel at
   all, so `insmod` failed. Fixed with `memcpy` + `-fno-sanitize=all`.
2. Second build: `selinux_state` is a BSS symbol, not in kallsyms
   (KALLSYMS_ALL off), so `kallsyms_lookup_name("selinux_state")`
   returned 0. Fixed by anchoring on `sel_netif_sid`
   (file offset `0x00460fd8`, a T symbol) and adding the fixed Image
   delta `0x014f4050` to get `selinux_state` (`0x01955028`).

## Result

- Flip launch 3 installed the 117,456-byte module in `/product`.
- Reboot: `getenforce` = Permissive, `/sys/fs/selinux/enforce` = 0,
  `ghost_grant` in `/proc/modules`. Plain reboot again: still
  Permissive.
- A later settings trace (16:01–16:12 EST) showed only notification
  access flipping after boot; mic and accessibility were stable in
  both Enforcing and Permissive, so the permission flips were not a
  SELinux effect. `persistence/ghost_root.sh` now re-applies the
  kiosk grants every boot (plus a delayed second pass) instead.
