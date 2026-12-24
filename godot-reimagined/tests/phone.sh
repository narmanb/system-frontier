#!/bin/bash
# Installs the app on the connected Android device or emulator, starts it and watches it until
# the desktop is up, begins a campaign and a flight, and fails if it dies. Then makes it fall on
# purpose, to see whether the next start tells why. Leaves pictures and the system log in logs/. With PRINT=1 small copies of the
# pictures go into the output as base64.
#   tests/phone.sh [apk]
APK=${1:-build/android/SystemFrontierReimagined.apk}
P=io.github.narmanb.systemfrontier.reimagined
ADB=${ANDROID_HOME:+$ANDROID_HOME/platform-tools/}adb
mkdir -p logs
bad=0

shot() {
  $ADB exec-out screencap -p > "logs/$1.png"
  [ -n "$PRINT" ] && python3 - "$1" << 'PY'
import sys, io, base64
from PIL import Image
im = Image.open("logs/%s.png" % sys.argv[1]).convert("RGB")
im.thumbnail((900, 900))
out = io.BytesIO()
im.save(out, "JPEG", quality=60)
print("PICTURE", sys.argv[1], base64.b64encode(out.getvalue()).decode())
PY
}
pid() { $ADB shell pidof $P | tr -d '\r'; }
story() { $ADB logcat -d > "logs/$1.txt"; grep -E " godot +:|Fatal signal|DEBUG +:|FATAL EXCEPTION|AndroidRuntime|has died" "logs/$1.txt" | grep -vE "Method/function failed|_compile_specialization|_display_error|: *$|I godot +: 1:" | cut -c1-240 | tail -"$2"; }
begin() { $ADB logcat -c; $ADB shell am start -W -n "$A" "$@" | grep -E "Status|Error|TotalTime"; }

for i in $(seq 40); do                  # a fresh emulator goes offline once more after it says it is up
  $ADB shell pm path android 2> /dev/null | grep -q package: && break
  sleep 2
done
$ADB install -r "$APK" | tail -1
A=$($ADB shell cmd package resolve-activity --brief $P | tail -1 | tr -d '\r')
$ADB shell settings put secure immersive_mode_confirmations confirmed
echo "== a plain start on Android $($ADB shell getprop ro.build.version.release | tr -d '\r')"
begin
sleep 1
FIRST=$(pid)
for t in $(seq 6 6 ${WAIT:-150}); do          # an emulator without a graphics chip needs about 45 s
  sleep 6
  now=$(pid)
  [ $((t % 24)) = 0 ] && shot start_$t
  if [ -z "$now" ] || [ "$now" != "$FIRST" ]; then bad=1; echo "THE APP DIED after $t s"; break; fi
  $ADB logcat -d | grep -q "I godot *: start: done" && { echo "started after $t s"; break; }
done
sleep 3
shot started
echo "pid $(pid), $($ADB shell dumpsys meminfo $P 2>/dev/null | grep -m1 -E 'TOTAL PSS' | tr -s ' ')"
story plain 70
if ! grep -q "start: done" logs/plain.txt; then bad=1; echo "THE START NEVER FINISHED"; fi

echo "== a new campaign and the first flight, with the keyboard"
$ADB logcat -c
$ADB shell input keyevent KEYCODE_DPAD_DOWN KEYCODE_DPAD_UP
sleep 1
for i in 1 2 3 4 5; do $ADB shell input keyevent KEYCODE_ENTER; sleep 3; done
shot map
for i in $(seq 12); do                  # a slow emulator loses a key now and then: press until it loads
  $ADB logcat -d | grep -q "I godot *: start: flight" && break
  $ADB shell input keyevent KEYCODE_ENTER
  sleep 8
done
for t in $(seq 6 6 240); do              # without a graphics chip this alone took 122 s in 1.1.0
  sleep 6
  $ADB logcat -d | grep -q "I godot *: start: done" && { echo "in flight after $t s"; break; }
done
shot flight
[ "$(pid)" = "$FIRST" ] && [ -n "$FIRST" ] || { bad=1; echo "THE APP DIED"; }
story flight 40
grep -q "start: done" logs/flight.txt || { bad=1; echo "THE FLIGHT NEVER BEGAN"; }

echo "== a start that falls on purpose, and the one after it"
$ADB shell am force-stop $P
sleep 1
$ADB shell "run-as $P sh -c 'rm -f files/start.json; echo drawing: sky > files/fall.txt; ls files'"
begin
for i in $(seq 60); do sleep 1; [ -z "$(pid)" ] && break; done
[ -n "$(pid)" ] && { bad=1; echo "IT DID NOT FALL"; }
story fall 12
sleep 4
$ADB shell am force-stop $P
begin
sleep 18
shot told
story told 40
grep -q "Last step: drawing: sky" logs/told.txt || { bad=1; echo "THE NEXT START DID NOT NAME THE STEP"; }
grep -q "Android says" logs/told.txt || { bad=1; echo "ANDROID'S RECORD WAS NOT READ"; }
for f in plain flight told; do
  n=$(grep -c "exceed GL_MAX\|unable to bind shader\|instance variables" logs/$f.txt)
  echo "$f: $n shader complaints"
done
[ $bad = 0 ] && echo "PHONE OK" || echo "PHONE FAILED"
exit $bad
