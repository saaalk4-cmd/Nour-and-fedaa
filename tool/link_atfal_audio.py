"""Links per-question audio clips in assets/audio/atfal/<lesson>_<step>.mp3
to the matching choose step of each a_* lesson (only when the file exists)."""
import json, os, re, glob

LIC = ("مولَّد بـ ElevenLabs (صوت «Abu Hassan»، الخطة المجانية) — "
       "التطبيق مجاني بلا إعلانات (استخدام غير تجاري)، والصوت منسوب لـElevenLabs في قسم الوالدين. يلزم ترقية الخطة قبل أي ميزة مدفوعة.")
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
linked = 0
for mp3 in sorted(glob.glob(os.path.join(root, 'assets/audio/atfal/*.mp3'))):
    key = os.path.basename(mp3)[:-4]
    m = re.match(r'(.+)_(\d+)$', key)
    lid, idx = m.group(1), int(m.group(2))
    path = os.path.join(root, 'assets/content/lessons', lid + '.json')
    with open(path, encoding='utf-8') as f:
        d = json.load(f)
    step = d['steps'][idx]
    assert step['type'] == 'choose', key
    step['audio'] = f'assets/audio/atfal/{key}.mp3'
    d.setdefault('audio_license', LIC)
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
        f.write('\n')
    linked += 1
print('linked', linked)
