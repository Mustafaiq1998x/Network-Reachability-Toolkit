#!/usr/bin/env bash
# Runs in the official Termux app on an isolated Android emulator.
set -eu
log=/sdcard/Download/nrt-android.log
result=/sdcard/Download/nrt-android.result
exec >"$log" 2>&1
trap 'rc=$?; echo "$rc" > "$result"; echo "NRT_TERMUX_EXIT=$rc"' EXIT
echo "Actual Android Termux userland"
uname -srm
getprop ro.build.version.release
export DEBIAN_FRONTEND=noninteractive
pkg update -y
pkg install -y python tar
python --version
mkdir -p "$HOME/nrt-qa"
cd "$HOME/nrt-qa"
tar -xzf /sdcard/Download/nrt-portable.tar.gz
cd Network-Reachability-Toolkit-0.3.0
python portable/nrt.py --version
printf '0\n' | python portable/nrt.py > menu.txt
grep -q 'Automatic baseline' menu.txt
python portable/nrt.py --host example.com --dns --direct --timeout 4 --output "$HOME/nrt-qa/reports"
python /sdcard/Download/nrt-verify.py "$HOME/nrt-qa/reports"
echo "PASS: actual Android Termux CLI, menu and connectivity/export."
