#!/usr/bin/env python3
"""صوت جمل «رتّب الجملة» وتوقيت كلماتها (assets/content/sentences.json).

لكل جملة مقطع واحد بترتيبها الأول (text) مشكولًا كاملًا، يُسمع حين يكمل الطفل الجملة
(وقبلها بزر السماعة في المستوى السهل)، وتتلوّن كلمته مع الصوت (audio_marks: بداية كل
كلمة بالمللي ثانية). نص التوليد هو الجملة ونقطة في آخرها، بصوت «Abu Hassan» ونموذج
eleven_multilingual_v2 كباقي أصوات التطبيق.

CLI:
  python3 tool/sentence_audio.py prompts              ← رقم، مسار المقطع، نص التوليد (TSV)
  python3 tool/sentence_audio.py timings <words.json> ← يربط المقاطع الموجودة وتوقيتها
  python3 tool/sentence_audio.py check                ← كل جملة لها مقطع وتوقيت بعدد كلماتها

words.json: نص التوليد ← {"words": [[كلمة، بداية، نهاية] بالثواني]} كما أعادته ElevenLabs.
"""
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BANK = os.path.join(ROOT, 'assets', 'content', 'sentences.json')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audio_tts import LIC  # noqa: E402


def load():
    with open(BANK, encoding='utf-8') as fh:
        raw = fh.read()
    return raw, json.loads(raw)


def save(raw, d):
    text = json.dumps(d, ensure_ascii=False, indent=2)
    # مصفوفات الأرقام (التوقيت) في سطر واحد كما في ملفات الدروس.
    text = re.sub(r'\[\s*(-?\d+(?:,\s*-?\d+)*)\s*\]',
                  lambda m: '[' + ', '.join(re.split(r',\s*', m.group(1))) + ']', text)
    with open(BANK, 'w', encoding='utf-8') as fh:
        fh.write(text + ('\n' if raw.endswith('\n') else ''))


def clip(s):
    return f"assets/audio/sentences/{s['id']}.mp3"


def prompt(s):
    return s['text'] + '.'


def prompts():
    _, d = load()
    for i, s in enumerate(d['sentences'], 1):
        print(f'{i}\t{clip(s)}\t{prompt(s)}')


def timings(words_json):
    with open(words_json, encoding='utf-8') as fh:
        table = json.load(fh)
    raw, d = load()
    n = 0
    for s in d['sentences']:
        w = table.get(prompt(s))
        if not w or not os.path.exists(os.path.join(ROOT, clip(s))):
            continue
        marks = [round(x[1] * 1000) for x in w['words']]
        if len(marks) != len(s['text'].split()):
            print('عدد الكلمات لا يطابق:', s['id'])
            continue
        s['audio'] = clip(s)
        s['audio_license'] = LIC
        s['audio_marks'] = marks
        n += 1
    save(raw, d)
    print(f'ربط {n} مقطعًا من {len(d["sentences"])}')


def check():
    _, d = load()
    bad = []
    for s in d['sentences']:
        a = s.get('audio')
        if not a or not os.path.exists(os.path.join(ROOT, a)):
            bad.append(f"{s['id']}: بلا مقطع")
        elif len(s.get('audio_marks', [])) != len(s['text'].split()):
            bad.append(f"{s['id']}: التوقيت لا يطابق الكلمات")
    print('\n'.join(bad) or f"كل الجمل ({len(d['sentences'])}) لها صوت وتوقيت")
    return not bad


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else ''
    if cmd == 'prompts':
        prompts()
    elif cmd == 'timings' and len(sys.argv) == 3:
        timings(sys.argv[2])
    elif cmd == 'check':
        sys.exit(0 if check() else 1)
    else:
        print(__doc__)
        sys.exit(2)
