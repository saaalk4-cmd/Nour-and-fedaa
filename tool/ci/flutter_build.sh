#!/bin/bash
# flutter_build.sh apk --release … : «flutter build» نفسه، ويصبر على زحام مخازن المكتبات.
#
# مخازن مكتبات أندرويد ترفض أحيانًا أجهزة GitHub لكثرة ما تطلب (429)، وفلاتر يعيد
# المحاولة بعد عُشر ثانية، مرة واحدة. فننتظر ونعيد في هذه الحالة وحدها، لا في خطأ بالكود.
set -u
log=$(mktemp)
for wait in 60 120 240 ""; do
  flutter build "$@" 2>&1 | tee "$log"
  code=${PIPESTATUS[0]}
  [ "$code" -eq 0 ] && exit 0
  grep -q "error while downloading artifacts from the network" "$log" || exit "$code"
  [ -n "$wait" ] || exit "$code"
  echo "::warning::مخزن المكتبات لا يجيب، نعيد البناء بعد $wait ثانية"
  sleep "$wait"
done
