#!/usr/bin/env bash
# adb لهاتف قديم: كما هو في كل أمر إلا التثبيت (انظر phone.sh start).
#
# أندرويد 7 يعلق أحيانًا بلا نهاية حين يُبَثّ إليه التطبيق (streaming)، وflutter drive
# يثبّت بهذه الطريقة وحدها وبلا مهلة. هنا يُنسخ الملف إلى الهاتف ثم يُثبَّت، بمهلة،
# ويُعاد إن علق. والمحاولات الفاشلة في $INSTALL_LOG.
real="$0.bin"
installing="" args=()
for a in "$@"; do
  args+=("$a")
  [ "$a" != install ] || { installing=1; [ -n "$STREAM" ] || args+=(--no-streaming); }
done
[ -n "$installing" ] || exec "$real" "$@"

for try in 1 2 3; do
  start=$SECONDS
  timeout "${INSTALL_LIMIT:-150}" "$real" "${args[@]}" < /dev/null
  code=$?
  echo "محاولة التثبيت $try: خرجت برقم $code بعد $((SECONDS - start)) ثانية" >> "$INSTALL_LOG"
  [ $code != 0 ] || exit 0
  # تجربة: على ماذا يقف الهاتف؟
  {
    timeout 20 "$real" shell 'uptime; ps' | grep -E 'load|system_server|installd|dex2oat|cmd|app_process| pm$'
    timeout 40 "$real" shell 'su 0 sh -c "rm -f /data/anr/traces.txt; kill -3 $(pidof system_server); sleep 5; cat /data/anr/traces.txt"' |
      grep -aE -A16 'PackageManager|PackageInstaller|doWriteSplit|installd|InstallLock' | cut -c1-150 | head -150
    timeout 20 "$real" shell 'su 0 logcat -d -t 1500' | grep -aiE 'install|package|dex2oat|watchdog|blocked|lowmem' | tail -40 | cut -c1-200
  } >> "$INSTALL_LOG" 2>&1
done
exit 1
