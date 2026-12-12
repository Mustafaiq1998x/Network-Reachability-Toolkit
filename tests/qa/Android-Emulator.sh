#!/usr/bin/env bash
set -euo pipefail
mkdir -p qa-output/android
adb shell getprop ro.build.version.release
adb shell getprop ro.product.cpu.abi
termuxdir="$RUNNER_TEMP/termux-official"
mkdir -p "$termuxdir"
base='https://github.com/termux/termux-app/releases/download/v0.118.3'
apk='termux-app_v0.118.3+github-debug_x86_64.apk'
checksums='termux-app_v0.118.3+github-debug_sha256sums'
curl --fail --location --retry 2 --max-time 120 -o "$termuxdir/$apk" "$base/$apk"
curl --fail --location --retry 2 --max-time 30 -o "$termuxdir/$checksums" "$base/$checksums"
(cd "$termuxdir"; grep -F "$apk" "$checksums" | sha256sum -c -)
adb install -g "$termuxdir/$apk"
adb shell mkdir -p /sdcard/Download
adb push "$RUNNER_TEMP/assets/Network-Reachability-Toolkit-0.3.0-linux-termux.tar.gz" /sdcard/Download/nrt-portable.tar.gz
adb push tests/qa/termux-device.sh /sdcard/Download/nrt-android-test.sh
adb push tests/qa/verify-portable.py /sdcard/Download/nrt-verify.py
adb shell am start -n com.termux/.app.TermuxActivity
# Wait for the app's normal first-run bootstrap to finish.
for i in $(seq 1 45); do
  if adb shell run-as com.termux test -x files/usr/bin/bash >/dev/null 2>&1; then break; fi
  sleep 2
done
# Send the command through the app's terminal; no root or external-command permission.
adb shell input keyevent 4 || true
adb shell am start -n com.termux/.app.TermuxActivity
sleep 3
adb shell input text 'bash%s/sdcard/Download/nrt-android-test.sh'
adb shell input keyevent 66
for i in $(seq 1 110); do
  if adb shell test -f /sdcard/Download/nrt-android.result; then
    adb pull /sdcard/Download/nrt-android.log qa-output/android/termux.log
    adb pull /sdcard/Download/nrt-android.result qa-output/android/result.txt
    adb exec-out screencap -p > qa-output/android/termux.png
    cat qa-output/android/termux.log
    test "$(tr -d '\r\n ' < qa-output/android/result.txt)" = "0"
    exit 0
  fi
  sleep 3
done
adb pull /sdcard/Download/nrt-android.log qa-output/android/termux.log || true
adb exec-out screencap -p > qa-output/android/termux.png || true
test ! -f qa-output/android/termux.log || tail -n 80 qa-output/android/termux.log
echo "Android test did not complete: emulator/Termux setup or network may be unavailable."
exit 1
