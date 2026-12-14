#!/usr/bin/env python3
"""يربط صوت الراوي بالقصص المصوّرة المعتمدة.

لكل قصة معتمدة (content_verified) وُجدت كل مقاطعها في assets/audio/stories:
  <id>_<n>.mp3 لكل مشهد (من 1)، و<id>_end.mp3 لصفحة النهاية («انتهت القصة.» ثم العبرة)
يضيف "audio" لكل مشهد، و"end_audio" و"audio_license" للقصة.
القصة التي ينقصها مقطع واحد لا تُربط (لا يُقرأ نصفها).
المسودات لا تُربط: صوتها يُولَّد بعد موافقة المراجع.

CLI:
  python3 tool/link_story_audio.py         ← يربط ويطبع ما رُبط
  python3 tool/link_story_audio.py texts   ← سطور path|text للمقاطع الناقصة (للتوليد)
"""
import glob, json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIC = ("مولَّد بـ ElevenLabs (صوت «Abu Hassan»، الخطة المجانية) — "
       "التطبيق مجاني بلا إعلانات (استخدام غير تجاري)، والصوت منسوب لـElevenLabs في قسم الوالدين. يلزم ترقية الخطة قبل أي ميزة مدفوعة.")


def clips(d):
    """(مسار، النص المنطوق) لكل صفحة في القصة بالترتيب."""
    out = [(f"assets/audio/stories/{d['id']}_{i}.mp3", s['narration'].strip())
           for i, s in enumerate(d['scenes'], 1)]
    out.append((f"assets/audio/stories/{d['id']}_end.mp3", 'انتهت القصة. ' + d['lesson'].strip()))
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
            if k in ('end_audio', 'audio_license'):
                continue
            out[k] = v
            if k == 'lesson':
                out['end_audio'] = cs[-1][0]
                out['audio_license'] = d.get('audio_license', LIC)
        ind = indent_of(f)
        with open(f, 'w', encoding='utf-8') as fh:
            json.dump(out, fh, ensure_ascii=False, indent=ind)
            fh.write('\n')
        linked.append(d['id'])
    print('linked', len(linked), ' '.join(linked))


def texts():
    for _, d in stories():
        if not d.get('content_verified'):
            continue
        for p, t in clips(d):
            if not os.path.exists(os.path.join(ROOT, p)):
                print(f'{p}|{t}')


if __name__ == '__main__':
    texts() if sys.argv[1:] == ['texts'] else link()
