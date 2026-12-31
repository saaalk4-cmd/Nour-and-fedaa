#!/usr/bin/env bash
# هاتف أندرويد (محاكي) على GitHub Actions، يُجرَّب عليه التطبيق قبل أن يصل لأحد.
#
#   phone.sh start 24 720x1280 320    يشغّل هاتفًا: إصدار أندرويد، والشاشة، وكثافتها
#   phone.sh open buraq-0.1.455.apk   النسخة النهائية تُثبَّت وتفتح بلا أعطال
#   phone.sh walk walk.apk            رحلة أسرة جديدة (integration_test/first_day_test.dart)
#
# اللقطات والسجلات في build/phone. وGPU في البيئة طريقة الرسم (emulator -gpu)،
# وhost ترسم على شاشة وهمية (Xvfb). من أندرويد 10 يرسم التطبيق بمحرك Impeller،
# فيقع المحاكي نفسه بطريقته المعتادة إن كان الرسم بـOpenGL ES، ولذلك يُشغَّل
# بـhost أو يرسم التطبيق بـVulkan (walk-vulkan.apk).
set -euo pipefail

APP=com.buraq.buraq
OUT=build/phone
export ANDROID_AVD_HOME="$HOME/.android/avd"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
mkdir -p "$OUT" "$ANDROID_AVD_HOME"

# adb يقرأ من الدخل، فيأكل بقية السطور إن لم يُغلق عنه. وأندرويد 8 وما قبله
# يقطع الأمر أحيانًا بلا رد (255)، فيُعاد.
phone() {
  local code
  for _ in 1 2 3; do
    code=0
    adb shell "$@" < /dev/null || code=$?
    [ $code = 255 ] || return $code
    sleep 1
  done
  return $code
}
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
  # mainKeys=no: أزرار الرجوع والرئيسية على الشاشة كأغلب الهواتف، لا تحتها.
  printf '%s\n' "hw.lcd.width=${size%x*}" "hw.lcd.height=${size#*x}" \
    "hw.lcd.density=$dpi" hw.mainKeys=no hw.ramSize=3072 \
    disk.dataPartition.size=4G \
    >> "$ANDROID_AVD_HOME/phone.avd/config.ini"
  local x=""
  [ "${GPU:-}" != host ] || x="xvfb-run -a"
  # shellcheck disable=SC2016,SC2086
  nohup $x bash -c 'emulator "$@"; echo "انتهى المحاكي برقم $?"' _ \
    -avd phone -no-window -no-audio -no-boot-anim -no-snapshot \
    -gpu "${GPU:-swiftshader_indirect}" > "$OUT/emulator.log" 2>&1 &
  timeout 420 adb wait-for-device
  timeout 420 adb shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 2; done'
  if [ "$api" -ge 30 ]; then
    buttons "$dpi"
  else
    # المحاكي القديم ينام معالجه مع شاشته فلا يرد على شيء، والهاتف الحقيقي لا
    # يفعلها وهو على كابل. تنطفئ الشاشة كعادتها ويبقى المعالج.
    phone 'su 0 sh -c "echo buraq > /sys/power/wake_lock"'
  fi
  echo "أندرويد $(phone getprop ro.build.version.release)، $(phone wm size), $(phone wm density)"
}

# أزرار الرجوع والرئيسية الثلاثة بدل الإيماءات، وتأخذ من أسفل الشاشة 48 وحدة لا
# 24. وأندرويد 16 يقول بعد الإقلاع إنها مفعّلة ويبقى للشريط ارتفاع الإيماءات،
# حتى تُطفأ وتُفعَّل من جديد: فلا يُصدَّق إلا الارتفاع نفسه.
buttons() {
  local bar=com.android.internal.systemui.navbar.threebutton tall=0
  for _ in 1 2 3 4 5; do
    phone cmd overlay enable-exclusive --category $bar
    sleep "${PAUSE:-4}"
    tall=$(phone dumpsys window |
      sed -nE 's/.*type=(ITYPE_NAVIGATION_BAR|navigationBars) frame=\[[0-9]+,([0-9]+)\]\[[0-9]+,([0-9]+)\].*/\2 \3/p' |
      awk -v dpi="$1" '{ t = ($2 - $1) * 160 / dpi; if (t > most) most = t } END { printf "%.0f", most }')
    echo "أزرار الهاتف: $tall وحدة"
    [ "$tall" != 48 ] || return 0
    phone cmd overlay disable $bar
    sleep "${PAUSE:-4}"
  done
  echo '::warning::أزرار الهاتف الثلاثة لم تأخذ مكانها'
  phone cmd overlay enable-exclusive --category $bar
  phone cmd overlay list | grep navbar || true
  phone dumpsys window | grep -iE 'navigation_?bar' | head -20 || true
}

# يثبّت النسخة: ثوانٍ في العادة، ونصف دقيقة على أبطأ هاتف. لكن الأمر يعلق
# أحيانًا بلا رد على محاكي أندرويد 7، فيُقطع ويُكتب ما كان الهاتف يفعله، ثم
# يُجرَّب الطريق الآخر: يُنسخ الملف كله إلى الهاتف أولًا ثم يُثبَّت.
put() {
  local way
  for way in -r '-r --no-streaming' -r '-r --no-streaming'; do
    # shellcheck disable=SC2086
    if timeout 60 adb install $way "$1" < /dev/null; then return; fi
    echo "::warning::النسخة لم تُثبَّت (adb install $way)"
    timeout 10 adb shell 'ps | grep -E "cmd|pm|install|dex2oat|adbd"' < /dev/null ||
      echo 'الهاتف نفسه لا يرد'
    timeout 10 adb logcat -d -t 400 2> /dev/null |
      grep -E 'Package|install|dex2oat|adbd' | tail -12 || true
  done
  fail 'النسخة لا تُثبَّت'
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
  put "$1"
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
  # من لمس الأيقونة إلى أول صفحة: كريمي وعلامة براق، لا شاشة بيضاء ولا سوداء.
  python3 -u tool/ci/opening.py
  timeout 30 adb logcat -d > "$OUT/open.log"
  if grep -aE 'FATAL EXCEPTION|E[/ ]flutter|Fatal signal' "$OUT/open.log"; then
    fail 'ظهر عطل حين فُتحت النسخة'
  fi
  [ $ok = 1 ] || fail 'النسخة ثُبّتت ولم تصل إلى شاشة الحساب'
  echo 'النسخة تفتح، وشاشة الحساب تظهر.'
}

walk() {
  put "$1"
  adb logcat -c || true
  adb logcat -s flutter < /dev/null &
  # shellcheck disable=SC2064
  trap "kill $! || true; story walk" EXIT
  adb reverse tcp:8765 tcp:8765
  # يفتح التطبيق، ويفعل ما يطلبه الاختبار من خارجه، وينتهي بنتيجته.
  python3 -u tool/ci/phone_hands.py 8765 "$OUT"
}

# ماذا حدث للهاتف والتطبيق: السجل كاملًا في build/phone، والمهم منه هنا.
story() {
  timeout 30 adb logcat -d > "$OUT/$1.log" || echo 'الهاتف لا يرد'
  # إن توقف محرك الرسم نفسه، كتب أندرويد بعد لحظة أين توقف.
  if grep -aq 'Fatal signal' "$OUT/$1.log"; then
    sleep 8
    timeout 30 adb logcat -d > "$OUT/$1.log" || true
  fi
  grep -aE -A3 'FATAL EXCEPTION|Fatal signal|E/flutter|E flutter|ANR in|lowmemorykiller: Kill' "$OUT/$1.log" | tail -40 || true
  grep -aoE 'DEBUG +: +(pid: |signal |Abort message|#[0-9]+ pc ).*' "$OUT/$1.log" | head -60 || true
  # وأين كانت بقية خيوط التطبيق لحظتها: من أفسد الذاكرة قد لا يكون من وقع.
  if grep -aq 'Fatal signal' "$OUT/$1.log"; then
    # shellcheck disable=SC2016
    timeout 30 adb shell 'su 0 sh -c "for t in /data/tombstones/tombstone_??; do cat \$t; done"' \
      < /dev/null > "$OUT/$1-fall.txt" || true
    grep -aE '^pid: .* name: |^ +#0[0-7] pc ' "$OUT/$1-fall.txt" | head -300 || true
  fi
  grep -aoE 'Using the Impeller rendering backend.*' "$OUT/$1.log" | head -1 || true
  grep -iE 'renderer|vulkan|gles|angle|crash|abort|fatal' "$OUT/emulator.log" | head -20 || true
  tail -15 "$OUT/emulator.log" || true
  pgrep -a qemu-system | cut -c1-60 ||
    echo '::error::المحاكي نفسه توقف، لا التطبيق (هل يحتاج هذا الهاتف gpu: host؟)'
  free -m
  ls -l "$OUT"
}

"$@"
