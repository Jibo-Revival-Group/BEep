#!/bin/bash
# Runs on the Android emulator: home screen and a robot's BEacon, against
# the stand-in robot (ci/fake-beacon.py on 8123) on the host, 10.0.2.2.
set -ex
APP=com.jiborevival.beep
adb install -r android/app/build/outputs/apk/stable/release/app-stable-release.apk
start() { adb shell am force-stop $APP; adb shell am start -W -n $APP/.MainActivity "$@"; }
shot() { sleep "$2"; adb exec-out screencap -p > "$1"; }
start --ez BEepStayHome true
shot android-home.png 6
start --ez BEepStayHome true --es BEepOpen 10.0.2.2 --es BEepPanel store
shot android-robot.png 20
adb shell uiautomator dump /sdcard/ui.xml >/dev/null && adb shell cat /sdcard/ui.xml > ui.xml
grep -q 'text="Store"' ui.xml
touch full-page
start --ez BEepStayHome true --es BEepOpen 10.0.2.2
shot android-full-page.png 15
rm full-page
start --ez BEepStayHome true --es BEepOpen 10.0.2.2 --es BEepPanel etc
shot android-more.png 15
