#!/usr/bin/env bash
# يعيد ترميز ملفات الكلام إلى MP3 أحادي 24kHz بمعدل 40kbps (كافٍ للكلام) ويحافظ على المدة.
# الاستخدام: tool/compress_audio.sh [مجلد]   (الافتراضي assets/audio)
# وبعده python3 tool/voice_level.py: علوّ واحد لكل الأصوات.
set -euo pipefail
dir="${1:-assets/audio}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
find "$dir" -name '*.mp3' -print0 | while IFS= read -r -d '' f; do
  rate=$(ffprobe </dev/null -v error -select_streams a:0 -show_entries stream=bit_rate -of csv=p=0 "$f")
  [ "${rate:-0}" -le 40000 ] && continue
  out="$tmp/x.mp3"
  ffmpeg -nostdin -v error -y -i "$f" -map_metadata 0 -ac 1 -ar 24000 -b:a 40k "$out"
  a=$(ffprobe </dev/null -v error -show_entries format=duration -of csv=p=0 "$f")
  b=$(ffprobe </dev/null -v error -show_entries format=duration -of csv=p=0 "$out")
  if awk -v a="$a" -v b="$b" 'BEGIN{d=a-b; if(d<0)d=-d; exit !(d<0.15)}'; then
    mv "$out" "$f"
  else
    echo "تخطّي $f (المدة تغيّرت $a → $b)" >&2
  fi
done
