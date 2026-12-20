#!/system/bin/sh
# rootrun7 (2026-12-18 04:45 UTC): /product/etc/init CONFIRMED PARSED AT BOOT (zlock.rc with minimal
# on boot ran: insmod ghost_grant.ko loaded -> /proc/ghost_grant exists; setprop adb tcp 5555 +
# restart adbd -> adb 5555 live every boot). The `write enforce/perf_event_paranoid 0` writes are
# DENIED by SELinux policy (avc setenforce denied for init) and are dropped.
# rootrun7 writes an updated /product/etc/init/zlock.rc adding two services:
#   ghost_root  - /data/local/tmp/ghost_root.sh as user root, seclabel u:r:shell:s0: waits for
#                 boot_completed, runs `pm enable me.jxl.kiosk_satellite/.HomeAlias` as uid 0
#                 (shell can't - SecurityException; uid 0 shell passes), then loops executing
#                 /data/local/tmp/rootcmd.sh as uid 0 -> /data/local/tmp/ghost_root.log (0666).
#   home_redirect - /data/local/tmp/echo-dashboard-home-redirect.sh as shell user/domain; tails
#                 ActivityManager logcat and starts me.jxl.kiosk_satellite/.MainActivity when
#                 FireOS HOME resolves to com.amazon.ambienthome (measured gen2 HOME holder) or
#                 paladin/neo.minerva/FallbackHome.
# Also copies ghost_grant.ko + helper scripts, chmod/chcon system_file, chmod 755 /product dirs,
# sync, remounts /product ro, keeps adb key. Reads/writes rroot.id 0644 for the payload poll/probe.
PATH=/system/bin:/system/xbin:/vendor/bin:/sbin
export PATH
OUT=/data/user/0/com.rungle.kiosksatellite/files
LOG=$OUT/rroot.id
if [ -f "$LOG" ]; then
  cp "$LOG" "$OUT/rroot.first" 2>/dev/null
  chmod 644 "$OUT/rroot.first" 2>/dev/null
fi
: > "$LOG"
chmod 644 "$LOG" 2>/dev/null
exec >> "$LOG" 2>&1
echo "=== rootrun7 start $(date 2>&1) ==="

# ---- CRITICAL: /product/etc/init/zlock.rc + services ----
mount -o remount,rw /product 2>&1
echo "remount_product=$?"
mkdir -p /product/etc/init 2>&1
chmod 755 /product /product/etc /product/etc/init 2>&1
cat > /product/etc/init/zlock.rc <<'RCEOF'
on boot
    insmod /product/etc/init/ghost_grant.ko
    setprop service.adb.tcp.port 5555
on property:service.adb.tcp.port=5555
    restart adbd
service ghost_root /system/bin/sh /data/local/tmp/ghost_root.sh
    class main
    user root
    group root
    seclabel u:r:shell:s0
service home_redirect /system/bin/sh /data/local/tmp/echo-dashboard-home-redirect.sh
    class late_start
    user shell
    group shell log
    seclabel u:r:shell:s0
RCEOF
echo "write_product_rc=$?"
cp "$OUT/ghost_grant.ko" /product/etc/init/ghost_grant.ko 2>&1
echo "cp_ko_product=$?"
cp "$OUT/home-redirect.sh" /data/local/tmp/echo-dashboard-home-redirect.sh 2>&1
echo "cp_home_redirect=$?"
cp "$OUT/ghost_root.sh" /data/local/tmp/ghost_root.sh 2>&1
echo "cp_ghost_root=$?"
chmod 644 /product/etc/init/zlock.rc /product/etc/init/ghost_grant.ko 2>&1
chown shell:shell /data/local/tmp/echo-dashboard-home-redirect.sh /data/local/tmp/ghost_root.sh 2>&1
chmod 755 /data/local/tmp/echo-dashboard-home-redirect.sh /data/local/tmp/ghost_root.sh 2>&1
chcon u:object_r:system_file:s0 /product /product/etc /product/etc/init /product/etc/init/zlock.rc /product/etc/init/ghost_grant.ko 2>&1
echo "chcon_product=$?"
cp /product/etc/init/zlock.rc "$OUT/zlock.product.readback" 2>/dev/null
chmod 644 "$OUT/zlock.product.readback" 2>/dev/null
sync
echo "sync_product=$? PRODUCT_RC_BYTES=$(wc -c < /product/etc/init/zlock.rc 2>/dev/null)"
ls -laZ /product/etc/init /data/local/tmp/ghost_root.sh /data/local/tmp/echo-dashboard-home-redirect.sh 2>&1
mount -o remount,ro /product 2>&1
echo "remount_product_ro=$?"

# ---- ADB KEY ENSURE ----
mkdir -p /data/misc/adb 2>&1
cat "$OUT/adbkey.pub" >> /data/misc/adb/adb_keys 2>&1
chmod 640 /data/misc/adb/adb_keys 2>&1
chown system:shell /data/misc/adb/adb_keys 2>&1
chcon u:object_r:adb_keys_file:s0 /data/misc/adb/adb_keys 2>&1
restorecon /data/misc/adb/adb_keys 2>&1
sync
echo "sync_key=$?"

# ---- DIAGNOSTICS (last) ----
insmod "$OUT/ghost_grant.ko" 2>&1
echo "insmod_appdir=$?"
ls -laZ /proc/ghost_grant 2>&1
id
echo "context: $(cat /proc/self/attr/current 2>&1)"
grep -E '^(CapEff|CapPrm|CapBnd):' /proc/self/status 2>&1
grep -E ' /product | /data ' /proc/mounts 2>&1
dmesg 2>&1 | tail -5
runcon u:r:shell:s0 id 2>&1
echo "runcon_shell_id=$?"
sync
echo "=== rootrun7 done $(date 2>&1) ==="
chmod 644 "$LOG" 2>/dev/null
