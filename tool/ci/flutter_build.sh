#!/bin/bash
# flutter_build.sh apk --release … : «flutter build» نفسه، ويصبر على ما ينزّله.
#
# مخازن مكتبات أندرويد ترفض أحيانًا أجهزة GitHub لكثرة ما تطلب (429)، وفلاتر يعيد
# المحاولة بعد عُشر ثانية، مرة واحدة. وأدوات أندرويد (NDK، نحو 700 ميجا) تصل أحيانًا
# مقطوعة. فننتظر ونعيد في هاتين الحالتين وحدهما، لا في خطأ بالكود.
set -u
log=$(mktemp)
for wait in 60 120 240 ""; do
  flutter build "$@" 2>&1 | tee "$log"
  code=${PIPESTATUS[0]}
  [ "$code" -eq 0 ] && exit 0
  grep -qE "error while downloading artifacts from the network|An error occurred while preparing SDK package" "$log" ||
    exit "$code"
  [ -n "$wait" ] || exit "$code"
  echo "::warning::لم يصل ما ينزّله البناء، نعيده بعد $wait ثانية"
  sleep "$wait"
done
