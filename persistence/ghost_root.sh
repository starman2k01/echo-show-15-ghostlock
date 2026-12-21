#!/system/bin/sh
# ghost_root.sh - persistent uid-0 command runner started at boot by /product/etc/init/zlock.rc
# service ghost_root (user root, seclabel u:r:shell:s0). It waits for boot_completed, runs
# `pm enable me.jxl.kiosk_satellite/me.jxl.kiosk_satellite.HomeAlias` (uid-0 shell domain passes
# the platform's Shell-can't-change-component-state check), then loops forever executing any
# rootcmd.sh dropped there over adb, appending output to world-readable ghost_root.log (0666).
# NOTE: /data/local/tmp itself is 0771 shell:shell and uid 0 in shell domain lacks DAC override
# on it, so log/command files live in /data/local/tmp/ghost (created 0777 by adb shell; persists).
# Commands run as uid 0 in shell domain.
PATH=/system/bin:/system/xbin:/vendor/bin:/sbin
export PATH
D=/data/local/tmp/ghost
LOG=$D/ghost_root.log
RUN=$D/rootcmd.run
CMD=$D/rootcmd.sh
umask 022
echo "=== ghost_root start $(date) uid=$(id -u) ===" > "$LOG"
chmod 666 "$LOG" 2>/dev/null
# wait for boot completed (max 120 s)
i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ $i -lt 120 ]; do
  sleep 1
  i=$((i + 1))
done
echo "boot_completed after ${i}s" >> "$LOG"
# enable the kiosk HomeAlias as uid 0 (shell domain)
pm enable me.jxl.kiosk_satellite/me.jxl.kiosk_satellite.HomeAlias >> "$LOG" 2>&1
echo "pm_enable_rc=$?" >> "$LOG"
# make Kiosk the true default home: Amazon's ambienthome has a higher-priority HOME
# filter (priority 40) and wins resolution even with a preferred-activity record, so
# disable it for user 0 and record Kiosk as home activity. Verified 2026-12-20: HOME
# then launches me.jxl.kiosk_satellite/.HomeAlias directly (no ambienthome flash).
cmd package set-home-activity me.jxl.kiosk_satellite/.HomeAlias >> "$LOG" 2>&1
echo "set_home_rc=$?" >> "$LOG"
pm disable-user com.amazon.ambienthome >> "$LOG" 2>&1
echo "ambient_disable_rc=$?" >> "$LOG"
# Kiosk permissions, re-applied every boot (2026-12-20): Fire OS revokes
# these at boot / Wi-Fi reconnect for sideloaded installs.
pm grant me.jxl.kiosk_satellite android.permission.RECORD_AUDIO >> "$LOG" 2>&1
pm grant me.jxl.kiosk_satellite android.permission.CAMERA >> "$LOG" 2>&1
pm grant me.jxl.kiosk_satellite android.permission.ACCESS_FINE_LOCATION >> "$LOG" 2>&1
pm grant me.jxl.kiosk_satellite android.permission.ACCESS_COARSE_LOCATION >> "$LOG" 2>&1
pm grant me.jxl.kiosk_satellite android.permission.READ_EXTERNAL_STORAGE >> "$LOG" 2>&1
pm grant me.jxl.kiosk_satellite android.permission.WRITE_EXTERNAL_STORAGE >> "$LOG" 2>&1
appops set me.jxl.kiosk_satellite SYSTEM_ALERT_WINDOW allow >> "$LOG" 2>&1
appops set me.jxl.kiosk_satellite GET_USAGE_STATS allow >> "$LOG" 2>&1
appops set me.jxl.kiosk_satellite RECORD_AUDIO allow >> "$LOG" 2>&1
appops set me.jxl.kiosk_satellite CAMERA allow >> "$LOG" 2>&1
settings put secure enabled_accessibility_services me.jxl.kiosk_satellite/.KioskAccessibilityService:me.jxl.kiosk_satellite/.HeadlessKeyService >> "$LOG" 2>&1
settings put secure accessibility_enabled 1 >> "$LOG" 2>&1
settings put secure enabled_notification_listeners com.amazon.knight.blink/com.amazon.knight.blink.BlinkNotificationListenerService:com.android.launcher3/com.android.launcher3.notification.NotificationListener:me.jxl.kiosk_satellite/.MediaSessionListener >> "$LOG" 2>&1
dpm set-active-admin me.jxl.kiosk_satellite/me.jxl.kiosk_satellite.KioskAdminReceiver >> "$LOG" 2>&1
dumpsys deviceidle whitelist +me.jxl.kiosk_satellite >> "$LOG" 2>&1
settings put global external_storage_enforced 0 >> "$LOG" 2>&1
appops set me.jxl.kiosk_satellite WRITE_SETTINGS allow >> "$LOG" 2>&1
# Second pass after the kiosk app is up (notification listener / mic
# grants sometimes get reset by the app's own startup).
sleep 15
pm grant me.jxl.kiosk_satellite android.permission.RECORD_AUDIO >> "$LOG" 2>&1
settings put secure enabled_notification_listeners com.amazon.knight.blink/com.amazon.knight.blink.BlinkNotificationListenerService:com.android.launcher3/com.android.launcher3.notification.NotificationListener:me.jxl.kiosk_satellite/.MediaSessionListener >> "$LOG" 2>&1
chmod 666 "$LOG" 2>/dev/null
while true; do
  if [ -f "$CMD" ]; then
    mv "$CMD" "$RUN" 2>/dev/null
    chmod 755 "$RUN" 2>/dev/null
    echo "=== run $(date) ===" >> "$LOG"
    /system/bin/sh "$RUN" >> "$LOG" 2>&1
    echo "=== rc=$? ===" >> "$LOG"
    chmod 666 "$LOG" 2>/dev/null
  fi
  sleep 1
done
