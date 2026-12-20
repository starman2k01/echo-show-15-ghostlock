#!/system/bin/sh
# home-redirect.sh - adapted 2026-12-18 from BookCatKid/echo-show-15-dashboard/tools/home-redirect.sh
# WHAT: tails ActivityManager system log and, when Fire OS resolves the stock HOME intent to the
# built-in launcher (or ambient UI relaunches it bare), starts Kiosk Satellite's MainActivity.
# WHY: Fire OS clamps HOME routes; on this gen2 device the HOME resolver lands on
# com.amazon.ambienthome/.MainActivity (measured 04:43 UTC via logcat/dumpsys). Also matches the
# gen1 paladin and neo.minerva candidates and the boot-time settings FallbackHome.
# HOW: runs as shell via /product/etc/init zlock.rc service home_redirect (or adb nohup).
# Installed package = me.jxl.kiosk_satellite; activity = me.jxl.kiosk_satellite.MainActivity.
set -u

redirect_home() {
    printf '%s: HOME redirected to kiosk\n' "$(date)"
    /system/bin/am start --user 0 -n me.jxl.kiosk_satellite/.MainActivity -f 0x14000000
}

/system/bin/logcat -b system -v brief -T 1 -s ActivityManager:I | while IFS= read -r line; do
    case "$line" in
        *"START u0 {"*"act=android.intent.action.MAIN "*"cat=["*"android.intent.category.HOME"*"]"*"cmp=com.amazon.paladin/"*"from uid "*)
            redirect_home
            ;;
        *"START u0 {"*"act=android.intent.action.MAIN "*"cat=["*"android.intent.category.HOME"*"]"*"cmp=com.amazon.neo.minerva/"*"from uid "*)
            redirect_home
            ;;
        *"START u0 {"*"act=android.intent.action.MAIN "*"cat=["*"android.intent.category.HOME"*"]"*"cmp=com.amazon.ambienthome/"*"from uid "*)
            redirect_home
            ;;
        *"START u0 {"*"act=android.intent.action.MAIN "*"cat=["*"android.intent.category.HOME"*"]"*"cmp=com.android.settings/.FallbackHome}"*"from uid "*)
            redirect_home
            ;;
        *"START u0 {"*"cmp=com.amazon.paladin/"*"from uid "*)
            case "$line" in
                *"act="*) ;;
                *) redirect_home ;;
            esac
            ;;
        *"START u0 {"*"cmp=com.amazon.neo.minerva/"*"from uid "*)
            case "$line" in
                *"act="*) ;;
                *) redirect_home ;;
            esac
            ;;
        *"START u0 {"*"cmp=com.amazon.ambienthome/"*"from uid "*)
            case "$line" in
                *"act="*) ;;
                *) redirect_home ;;
            esac
            ;;
    esac
done
