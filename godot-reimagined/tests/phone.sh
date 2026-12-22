#!/bin/bash
# Installs the app on the connected Android device or emulator, starts it, taps through the start
# and fails if it dies. Leaves pictures and the system log in logs/.
#   tests/phone.sh [apk]
APK=${1:-build/android/SystemFrontierReimagined.apk}
P=io.github.narmanb.systemfrontier.reimagined
ADB=${ANDROID_HOME:+$ANDROID_HOME/platform-tools/}adb
mkdir -p logs
$ADB install -r "$APK" | tail -1 || exit 1
A=$($ADB shell cmd package resolve-activity --brief $P | tail -1 | tr -d '\r')
$ADB logcat -c
$ADB shell settings put global window_animation_scale 0
$ADB shell am start -W -n "$A"
sleep 2
FIRST=$($ADB shell pidof $P | tr -d '\r')
bad=0
for t in 04 08 12 20 30 45 60; do
  now=$(($(date +%s) - ${T0:=$(date +%s)}))
  [ $now -lt $((10#$t)) ] && sleep $((10#$t - now))
  $ADB exec-out screencap -p > logs/start_$t.png
  PID=$($ADB shell pidof $P | tr -d '\r')
  echo "after ${t}s: pid ${PID:-none}, $($ADB shell dumpsys meminfo $P 2>/dev/null | grep -E 'TOTAL PSS|TOTAL RSS' | head -1 | tr -s ' ')"
  if [ -z "$PID" ] || [ "$PID" != "$FIRST" ]; then bad=1; break; fi
done
$ADB logcat -d > logs/logcat.txt
grep -E " godot |Fatal signal|DEBUG  |FATAL EXCEPTION|AndroidRuntime|lowmemorykiller.*$P|has died" logs/logcat.txt | cut -c1-260 | head -150 > logs/story.txt
tail -90 logs/story.txt
[ $bad = 0 ] && echo "PHONE OK" || echo "PHONE FAILED: the app died"
exit $bad
