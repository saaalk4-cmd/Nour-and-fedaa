#!/usr/bin/env python3
"""صوت أسئلة الاختيار: نص منطوق ← ملف باسم بصمة النص.

- spoken(lesson_id, step): النص الذي يُنطق للسؤال، أو None إن لم يُنطق.
  دروس القراءة والنحو (READING: ay_ar_*, ny_ar_*, n_arabic_*, m_arabic_*، ودروس عربية المستوى الثاني) يُنطق فيها السؤال وحده حتى يبقى الاختيار قراءةً.
- path(band, text): assets/audio/<band>/t_<sha1>.mp3
- attach(d, band): يربط كل خطوة اختيار لها ملف موجود (يُستدعى من مولّدات المناهج).

CLI:
  python3 tool/audio_tts.py queue <band>   ← سطور path|text لما لم يُولَّد بعد (بلا تكرار)
  python3 tool/audio_tts.py attach <band>  ← يربط الملفات بدروس حصص الفئة المحفوظة

وبعد وضع أي صوت جديد في assets/audio: tool/compress_audio.sh ثم python3 tool/voice_level.py
(علوّ واحد لكل الأصوات، ويطلبه test/voice_level_test.dart).
"""
import hashlib, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LESSONS = os.path.join(ROOT, 'assets/content/lessons')
LIC = ("مولَّد بـ ElevenLabs (صوت «Abu Hassan»، الخطة المجانية) — "
       "التطبيق مجاني بلا إعلانات (استخدام غير تجاري)، والصوت منسوب لـElevenLabs في قسم الوالدين. يلزم ترقية الخطة قبل أي ميزة مدفوعة.")
READING = ('ay_ar_', 'a2_ar_', 'ny_ar_', 'ny_read_', 'n_arabic_', 'n2_ar_', 'mr_ar_', 'mr_read_', 'm_arabic_', 'm2_ar_')
NO_AUDIO = {'ay_ar_24', 'ay_ar_25', 'a2_ar_01', 'a2_ar_02', 'a2_ar_03', 'a2_ar_04'}  # «اقرأ: …» — النطق يكشف الإجابة
EMOJI_FREE = lambda s: all(ord(c) < 0x2190 or 0x0600 <= ord(c) <= 0x06FF or c in '«»…—،؟' for c in s)

_TO_INDIC = str.maketrans('0123456789', '٠١٢٣٤٥٦٧٨٩')

def spoken(lesson_id, step):
    # قطعة القراءة تُنطق كلها.
    if step.get('type') == 'read':
        return step['prompt'].strip()
    # دروس المراجعة تنسخ خطوات دروس أخرى بصوتها، فلا تُنطق من جديد.
    if step.get('type') != 'choose' or lesson_id in NO_AUDIO or re.match(r'^((ay|ny|mr)_s\d+_t|(a2|n2|m2)_s\d+_t)$', lesson_id):
        return None
    q = step['question'].strip().replace('___', '…')  # الفراغ يُنطق وقفة
    if lesson_id.startswith(READING):
        return q
    opts = step['options']
    if not all(EMOJI_FREE(o) for o in opts) or any('،' in o for o in opts):
        return q
    return q + ' ' + '، أو '.join(o.strip() for o in opts) + '.'

def rel(band, text):
    # أسماء الملفات اتعملت والأرقام هندية (١٢٣)؛ الأرقام دلوقتي إنجليزي فنرجّعها
    # للهندية قبل الحساب عشان نفس الجملة تفضل بنفس الملف.
    key = text.translate(_TO_INDIC)
    return f'assets/audio/{band}/t_{hashlib.sha1(key.encode()).hexdigest()[:12]}.mp3'

def attach(d, band):
    n = 0
    for st in d['steps']:
        if st.get('type') not in ('choose', 'read') or 'audio' in st:
            continue
        t = spoken(d['id'], st)
        if t and os.path.exists(os.path.join(ROOT, rel(band, t))):
            st['audio'] = rel(band, t)
            n += 1
    if any('audio' in st for st in d['steps']):
        d.setdefault('audio_license', LIC)
    return n

def session_lessons(band):
    sp = os.path.join(ROOT, f'assets/content/sessions/{band}.json')
    if not os.path.exists(sp):
        # فئة بلا منهج سنة بعد (المراهقون): كل دروسها.
        out = []
        for f in sorted(os.listdir(LESSONS)):
            d = json.load(open(os.path.join(LESSONS, f)))
            if d.get('band') == band: out.append(d['id'])
        return out
    s = json.load(open(sp))['sessions']
    out = []
    for x in s:
        for l in x['lessons']:
            if l not in out: out.append(l)
    return out

def main():
    cmd, band = sys.argv[1], sys.argv[2]
    if cmd == 'queue':
        seen = set()
        for lid in session_lessons(band):
            d = json.load(open(os.path.join(LESSONS, lid + '.json')))
            for st in d['steps']:
                if 'audio' in st: continue
                t = spoken(lid, st)
                if not t or t in seen: continue
                seen.add(t)
                if not os.path.exists(os.path.join(ROOT, rel(band, t))):
                    print(f'{rel(band, t)}|{t}')
    elif cmd == 'attach':
        total = 0
        for lid in session_lessons(band):
            p = os.path.join(LESSONS, lid + '.json')
            d = json.load(open(p))
            n = attach(d, band)
            if n:
                total += n
                with open(p, 'w', encoding='utf-8') as f:
                    f.write(json.dumps(d, ensure_ascii=False, indent=2) + '\n')
        print('attached', total)

if __name__ == '__main__':
    main()
