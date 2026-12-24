#!/usr/bin/env bash
# هاتف أندرويد (محاكي) على GitHub Actions، يُجرَّب عليه التطبيق قبل أن يصل لأحد.
#
#   phone.sh start 24 720x1280 320    يشغّل هاتفًا: إصدار أندرويد، والشاشة، وكثافتها
#   phone.sh open app-release.apk     النسخة النهائية تُثبَّت وتفتح بلا أعطال
#   phone.sh walk walk.apk            رحلة أسرة جديدة (integration_test/first_day_test.dart)
#
# نسخة الرحلة تُبنى قبل تشغيل الهاتف لا بجانبه: البناء يأخذ المعالج كله، فيتجمّد
# الهاتف وهو يُثبّتها.
#
# اللقطات والسجلات في build/phone. وGPU في البيئة طريقة الرسم (emulator -gpu)،
# وhost ترسم على شاشة وهمية (Xvfb). محاكي أندرويد 11 وما بعده يقع هو نفسه
# بطريقته المعتادة إن رسم التطبيق بـOpenGL ES، فيُشغَّل بـhost أو يرسم التطبيق
# بـVulkan (walk-vulkan.apk).
set -euo pipefail

APP=com.buraq.buraq
OUT=build/phone
export ANDROID_AVD_HOME="$HOME/.android/avd"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
export INSTALL_LOG="$PWD/$OUT/install.log"
[ "${GPU:-}" != swiftshader_indirect ] || export STREAM=1 # تجربة
mkdir -p "$OUT" "$ANDROID_AVD_HOME"

# adb يقرأ من الدخل، فيأكل بقية السطور إن لم يُغلق عنه.
phone() { adb shell "$@" < /dev/null; }
shot() { adb exec-out screencap -p < /dev/null > "$OUT/$1.png"; }
fail() { echo "::error::$1"; exit 1; }

start() {
  local api=$1 size=$2 dpi=$3 kind=google_apis
  # هواتف بلا خدمات Google (مثل هواوي) موجودة أيضًا: القديم يُجرَّب بدونها.
  [ "$api" -ge 30 ] || kind=default
  local image="system-images;android-$api;$kind;x86_64"
  sudo chmod a+rw /dev/kvm
  (yes || true) | sdkmanager --install platform-tools emulator "$image" > "$OUT/sdk.log"
  # نسخة المحاكي من ملفه: «emulator -version» يطلب مكتبة صوت ليست على الخادم.
  echo "المحاكي $(sed -n 's/^Pkg.Revision *= *//p' "$ANDROID_HOME/emulator/source.properties")"
  echo no | avdmanager create avd --force --name phone --package "$image"
  printf '%s\n' "hw.lcd.width=${size%x*}" "hw.lcd.height=${size#*x}" \
    "hw.lcd.density=$dpi" hw.ramSize=3072 disk.dataPartition.size=4G \
    >> "$ANDROID_AVD_HOME/phone.avd/config.ini"
  local x=""
  [ "${GPU:-}" != host ] || x="xvfb-run -a"
  # shellcheck disable=SC2016,SC2086
  nohup $x bash -c 'emulator "$@"; echo "انتهى المحاكي برقم $?"' _ \
    -avd phone -no-window -no-audio -no-boot-anim -no-snapshot \
    -gpu "${GPU:-swiftshader_indirect}" > "$OUT/emulator.log" 2>&1 &
  # التثبيت على أندرويد القديم يعلق أحيانًا: انظر patient_adb.sh.
  if [ "$api" -lt 30 ]; then
    mv "$ANDROID_HOME/platform-tools/adb" "$ANDROID_HOME/platform-tools/adb.bin"
    install -m 755 tool/ci/patient_adb.sh "$ANDROID_HOME/platform-tools/adb"
  fi
  timeout 420 adb wait-for-device
  timeout 420 adb shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 2; done'
  # أزرار الرجوع والرئيسية الثلاثة تأخذ من أسفل الشاشة أكثر من الإيماءات.
  [ "$api" -lt 30 ] ||
    phone cmd overlay enable com.android.internal.systemui.navbar.threebutton
  echo "أندرويد $(phone getprop ro.build.version.release)، $(phone wm size), $(phone wm density)"
}

# ما يراه قارئ الشاشة على الهاتف الآن.
screen() {
  phone uiautomator dump /sdcard/screen.xml > /dev/null 2>&1 || true
  phone cat /sdcard/screen.xml 2> /dev/null || true
}

# ينتظر ظهور كلام على الشاشة: seen «الكلام» ثوانٍ
seen() {
  local end=$((SECONDS + $2))
  while [ $SECONDS -lt $end ]; do
    if screen | grep -q "$1"; then return 0; fi
    sleep 2
  done
  return 1
}

# يلمس وسط ما عليه هذا الكلام.
tap() {
  local box
  box=$(screen | grep -o "<node[^>]*\"$1\"[^>]*>" | head -1 |
    sed -E 's/.*bounds="\[([0-9]+),([0-9]+)\]\[([0-9]+),([0-9]+)\]".*/\1 \2 \3 \4/')
  [ -n "$box" ] || fail "لا زر باسم «$1»"
  # shellcheck disable=SC2086
  set -- $box
  phone input tap $((($1 + $3) / 2)) $((($2 + $4) / 2))
}

open() {
  adb install -r "$1"
  adb logcat -c || true
  phone am start -W -n "$APP/.MainActivity"
  local ok=0
  if seen 'ابدأ' 120; then
    ok=1
    shot open_welcome
    tap 'ابدأ'
    seen 'إنشاء الحساب' 30 || ok=0
  fi
  shot open_account
  timeout 30 adb logcat -d > "$OUT/open.log"
  if grep -aE 'FATAL EXCEPTION|E[/ ]flutter|Fatal signal' "$OUT/open.log"; then
    fail 'ظهر عطل حين فُتحت النسخة'
  fi
  [ $ok = 1 ] || fail 'النسخة ثُبّتت ولم تصل إلى شاشة الحساب'
  echo 'النسخة تفتح، وشاشة الحساب تظهر.'
}

walk() {
  trap 'story walk' EXIT
  adb logcat -c
  # ما يطلبه الاختبار من خارج التطبيق: لقطة، أو إذن، أو زر الرئيسية…
  python3 tool/ci/phone_hands.py 8765 "$OUT" &
  adb reverse tcp:8765 tcp:8765
  timeout -k 20 1200 flutter drive -d emulator-5554 \
    --driver=test_driver/integration_test.dart --use-application-binary="$1"
}

# ماذا حدث للهاتف والتطبيق: السجل كاملًا في build/phone، والمهم منه هنا.
story() {
  timeout 30 adb logcat -d > "$OUT/$1.log" || echo 'الهاتف لا يرد'
  cat "$INSTALL_LOG" 2> /dev/null || true
  grep -aE -A3 'FATAL EXCEPTION|Fatal signal|E/flutter|E flutter|ANR in|lowmemorykiller: Kill' "$OUT/$1.log" | tail -40 || true
  grep -aoE 'Using the Impeller rendering backend.*' "$OUT/$1.log" | head -1 || true
  grep -iE 'renderer|vulkan|gles|angle|crash|abort|fatal' "$OUT/emulator.log" | head -20 || true
  tail -15 "$OUT/emulator.log" || true
  pgrep -a qemu-system | cut -c1-60 || echo 'المحاكي توقف'
  free -m
  ls -l "$OUT"
}

"$@"
