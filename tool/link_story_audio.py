#!/usr/bin/env python3
"""يربط صوت الراوي بالقصص المصوّرة المعتمدة.

لكل قصة معتمدة (content_verified) وُجدت كل مقاطعها في assets/audio/stories:
  <id>_<n>.mp3 لكل مشهد (من 1)، و<id>_end.mp3 لصفحة النهاية («انتهت القصة.» ثم العبرة)
يضيف "audio" لكل مشهد، و"end_audio" و"audio_license" للقصة.
القصة التي ينقصها مقطع واحد لا تُربط (لا يُقرأ نصفها).
المسودات لا تُربط: صوتها يُولَّد بعد موافقة المراجع.

توقيت الكلمات (للقراءة مع الراوي): ملف JSON بالشكل {path: [[word, start_ms, end_ms], ...]}
كما تعيده ElevenLabs مع كل مقطع. يضيف "audio_marks" لكل مشهد (بداية كل كلمة من كلمات
السرد بالمللي ثانية)، و"end_audio_marks" لكلمات العبرة (بعد «انتهت القصة.»).
لا يُربط توقيت مقطع إلا إذا طابقت كلماته النص كلمةً كلمة.

«ﷺ» في النص يُنطق كاملًا «صلّى الله عليه وسلّم» كباقي أصوات التطبيق: نص التوليد
يكتبها كاملة، وتوقيت كلماتها الأربع يصير بداية كلمة «ﷺ» الواحدة في النص.

CLI:
  python3 tool/link_story_audio.py              ← يربط ويطبع ما رُبط
  python3 tool/link_story_audio.py texts        ← سطور path|text للمقاطع الناقصة (للتوليد)
  python3 tool/link_story_audio.py marks W.json ← يربط توقيت الكلمات من الملف
"""
import glob, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIC = ("مولَّد بـ ElevenLabs (صوت «Abu Hassan»، الخطة المجانية) — "
       "التطبيق مجاني بلا إعلانات (استخدام غير تجاري)، والصوت منسوب لـElevenLabs في قسم الوالدين. يلزم ترقية الخطة قبل أي ميزة مدفوعة.")


SALLA = 'صلّى الله عليه وسلّم'


def spoken(text):
    """نص التوليد: النص نفسه و«ﷺ» فيه مكتوبة كاملة."""
    return text.replace('ﷺ', SALLA)


def clips(d):
    """(مسار، النص المنطوق) لكل صفحة في القصة بالترتيب."""
    out = [(f"assets/audio/stories/{d['id']}_{i}.mp3", s['narration'].strip())
           for i, s in enumerate(d['scenes'], 1)]
    out.append((f"assets/audio/stories/{d['id']}_end.mp3", HEAD + ' ' + d['lesson'].strip()))
    return out


def stories():
    for f in sorted(glob.glob(os.path.join(ROOT, 'assets/content/stories/*.json'))):
        with open(f, encoding='utf-8') as fh:
            yield f, json.load(fh)


def indent_of(f):
    """مسافة الإزاحة في الملف كما هو (القصص القديمة 1، وقصص الأنبياء والسيرة 2)."""
    with open(f, encoding='utf-8') as fh:
        fh.readline()
        line = fh.readline()
    return max(1, len(line) - len(line.lstrip(' ')))


HEAD = 'انتهت القصة.'


def write(f, d):
    """يكتب القصة بإزاحة ملفها، ومصفوفات الأرقام (التوقيتات) في سطر واحد."""
    text = json.dumps(d, ensure_ascii=False, indent=indent_of(f))
    text = re.sub(r'\[\s*(-?\d+(?:,\s*-?\d+)*)\s*\]',
                  lambda m: '[' + ', '.join(re.split(r',\s*', m.group(1))) + ']', text)
    with open(f, 'w', encoding='utf-8') as fh:
        fh.write(text + '\n')


def link():
    linked = []
    for f, d in stories():
        if not d.get('content_verified'):
            continue
        cs = clips(d)
        if not all(os.path.exists(os.path.join(ROOT, p)) for p, _ in cs):
            continue
        for s, (p, _) in zip(d['scenes'], cs):
            s['audio'] = p
        out = {}
        for k, v in d.items():
            if k in ('end_audio', 'end_audio_marks', 'audio_license'):
                continue
            out[k] = v
            if k == 'lesson':
                # بترتيب ثابت، فلا يتغيّر ملف قصة مربوطة من قبل.
                out['end_audio'] = cs[-1][0]
                if 'end_audio_marks' in d:
                    out['end_audio_marks'] = d['end_audio_marks']
                out['audio_license'] = d.get('audio_license', LIC)
        write(f, out)
        linked.append(d['id'])
    print('linked', len(linked), ' '.join(linked))


def starts(words, path, text):
    """بدايات كلمات النص في المقطع، أو None إن لم تطابق كلماته النص المنطوق.
    كلمات «صلّى الله عليه وسلّم» الأربع تُحسب بداية لكلمة «ﷺ» الواحدة."""
    got = words.get(path)
    if not got or [w for w, _, _ in got] != spoken(text).split():
        return None
    out, i = [], 0
    for tok in text.split():
        out.append(int(got[i][1]))
        i += len(spoken(tok).split())
    return out


def marks(path):
    with open(path, encoding='utf-8') as fh:
        words = json.load(fh)
    done = []
    for f, d in stories():
        if not d.get('end_audio'):
            continue
        cs = clips(d)
        got = [starts(words, p, t) for p, t in cs]
        if any(g is None for g in got):
            print('skip', d['id'], '(توقيت ناقص أو لا يطابق النص)')
            continue
        for sc, m in zip(d['scenes'], got):
            sc['audio_marks'] = m
        out = {}
        for k, v in d.items():
            if k == 'end_audio_marks':
                continue
            out[k] = v
            if k == 'end_audio':
                out['end_audio_marks'] = got[-1][len(HEAD.split()):]
        write(f, out)
        done.append(d['id'])
    print('marked', len(done), ' '.join(done))


def texts():
    for _, d in stories():
        if not d.get('content_verified'):
            continue
        for p, t in clips(d):
            if not os.path.exists(os.path.join(ROOT, p)):
                print(f'{p}|{spoken(t)}')


if __name__ == '__main__':
    if sys.argv[1:] == ['texts']:
        texts()
    elif sys.argv[1:2] == ['marks'] and len(sys.argv) == 3:
        marks(sys.argv[2])
    else:
        link()
