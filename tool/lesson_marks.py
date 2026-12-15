#!/usr/bin/env python3
"""توقيت كلمات أصوات الدروس (audio_marks) لتلوين الكلمة مع الصوت.

يُكتب في كل خطوة اختيار أو قطعة قراءة لها صوت: بداية كل كلمة منطوقة بالمللي ثانية،
بترتيب النص المنطوق نفسه (السؤال، ثم الخيارات «...، أو ...» إن نُطقت). التوقيت حقل
صوت فقط، فلا يغيّر نص الدرس المعتمد. دروس البراعم بلا نص على الشاشة فلا توقيت لها.

مقاطع الأطفال الأولى أسماؤها باسم الدرس لا ببصمة النص؛ نص توليدها في
tool/atfal_clip_prompts.json (بعض الأرقام فيه مكتوبة كلمات، فالكلمات بعددها نفسه).
مقاطع دروس الحروف الأولى نُطقت بصياغة أخرى (أسماء الحروف) فلا توقيت لها.

مصدر التوقيت:
- timings: توقيت الكلمات كما أعادته ElevenLabs مع توليد المقطع (ملف JSON: النص → words
  بعناصر [كلمة، بداية، نهاية] بالثواني). يُطابَق بالمقطع ببصمة النص كاسم الملف.
- estimate: المقاطع القديمة التي لم يُحفظ توقيتها يُقدَّر توقيتها من الصوت نفسه:
  وقفات الصمت (الفواصل وعلامات الاستفهام وفراغ «…» تُنطق وقفات) مع طول متوقع لكل كلمة
  من حروفها، بنموذج معايَر على المقاطع ذات التوقيت المعروف وبالصوت نفسه. القياس على
  نصف المقاطع المعروفة لم يُعايَر عليه: الكلمة الصحيحة ملوّنة نحو 88% من الوقت (فرق البداية
  الوسيط 40 مللي ثانية)، والخيار الصحيح 99%.

CLI:
  python3 tool/lesson_marks.py timings <words.json>   ← يكتب التوقيت المعروف
  python3 tool/lesson_marks.py estimate               ← يقدّر الباقي (ffmpeg وnumpy)
  python3 tool/lesson_marks.py evaluate <words.json>  ← دقة التقدير على المقاطع المعروفة
  python3 tool/lesson_marks.py check                  ← كل صوت له توقيت بعدد كلماته
"""
import glob, hashlib, json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LESSONS = os.path.join(ROOT, 'assets/content/lessons')
_TO_INDIC = str.maketrans('0123456789', '٠١٢٣٤٥٦٧٨٩')


def clip_hash(text):
    # كاسم الملف في audio_tts.rel: الأرقام هندية قبل الحساب.
    return hashlib.sha1(text.translate(_TO_INDIC).encode()).hexdigest()[:12]


def candidates(st):
    """النصوص الممكن نطقها للخطوة (كما يبنيها audio_tts.spoken)."""
    if st['type'] == 'read':
        return [st['prompt'].strip()]
    q = st['question'].strip().replace('___', '…')
    return [q, q + ' ' + '، أو '.join(o.strip() for o in st['options']) + '.']


with open(os.path.join(ROOT, 'tool', 'atfal_clip_prompts.json'), encoding='utf-8') as _fh:
    PROMPTS = json.load(_fh)


def spoken(st):
    """(النص المعروض الذي يُنطق، نص التوليد) أو None إن لم يُعرف ما نُطق."""
    name = os.path.basename(st['audio'])
    if name.startswith('t_'):
        for t in candidates(st):
            if clip_hash(t) == name[2:14]:
                return t, t
        return None
    p = PROMPTS.get(st['audio'])
    if p:
        for t in candidates(st):
            if len(t.split()) == len(p.split()):
                return t, p
    return None


def spoken_text(st):
    s = spoken(st)
    return s[0] if s else None


def lessons():
    for f in sorted(glob.glob(os.path.join(LESSONS, '*.json'))):
        with open(f, encoding='utf-8') as fh:
            raw = fh.read()
        yield f, raw, json.loads(raw)


def voiced_steps(d):
    if d.get('band') == 'buraem':
        return
    for st in d['steps']:
        if st.get('type') in ('choose', 'read') and st.get('audio'):
            yield st


def write(f, raw, d):
    """بإزاحة الملف نفسها، ومصفوفات الأرقام (التوقيتات) في سطر واحد."""
    text = json.dumps(d, ensure_ascii=False, indent=2)
    text = re.sub(r'\[\s*(-?\d+(?:,\s*-?\d+)*)\s*\]',
                  lambda m: '[' + ', '.join(re.split(r',\s*', m.group(1))) + ']', text)
    with open(f, 'w', encoding='utf-8') as fh:
        fh.write(text + ('\n' if raw.endswith('\n') else ''))


def known(words_json):
    """بصمة النص → بدايات الكلمات (مللي ثانية) من نتائج التوليد."""
    with open(words_json, encoding='utf-8') as fh:
        w = json.load(fh)
    return {clip_hash(p): [round(x[1] * 1000) for x in v['words']] for p, v in w.items()}


def timings(words_json):
    table = known(words_json)
    n = 0
    for f, raw, d in lessons():
        changed = False
        for st in voiced_steps(d):
            t = spoken_text(st)
            marks = table.get(os.path.basename(st['audio'])[2:14])
            if t is None or marks is None or len(marks) != len(t.split()):
                continue
            if st.get('audio_marks') != marks:
                st['audio_marks'] = marks
                changed = True
                n += 1
        if changed:
            write(f, raw, d)
    print(f'توقيت معروف: {n} خطوة')


# ---------- التقدير من الصوت ----------
# الفئة ← (بداية، لكل حرف، انحراف، أقل وقفة، أطول وقفة) بالثواني، معايَرة على المقاطع المعروفة.
MODEL = {
    'w': (0.042, 0.102, 0.096, 0.00, 0.07),
    'last': (0.191, 0.071, 0.136, 0.00, 0.00),
    '،': (0.178, 0.078, 0.101, 0.29, 0.81),
    '؟': (0.460, 0.026, 0.181, 0.50, 1.10),
    '…': (0.138, 0.102, 0.160, 0.41, 1.12),
    '.': (0.212, 0.072, 0.115, 0.52, 1.27),
    '»': (0.254, 0.068, 0.105, 0.14, 0.68),
    ':': (0.160, 0.083, 0.090, 0.43, 1.08),
}
MODEL['!'] = MODEL['.']
MODEL['؛'] = MODEL['،']
# طول نطق الكلمة بخصائص أدق: [ثابت، حروف، ا/آ/ى/و، ي، شدّة، تنوين، «ال»، ة، همزة]
RICH = {
    'w': [0.023, 0.118, -0.039, -0.035, 0.083, 0.065, -0.062, 0.035, 0.004],
    'last': [0.086, 0.106, -0.028, -0.023, 0.099, 0.094, -0.082, -0.057, -0.026],
    '،': [0.107, 0.104, -0.020, -0.012, 0.088, 0.057, -0.075, -0.036, -0.024],
}
SIL_DB = 33          # الصمت: أقل من قمة المقطع بـ33 ديسيبل
TASHKEEL = re.compile('[\u064B-\u0652\u0670\u0640]')


def letters(tok):
    return len(re.sub(r'[^\u0621-\u064A0-9\u0660-\u0669]', '', TASHKEEL.sub('', tok)))


def category(tok, last):
    if last:
        return 'last'
    if tok.endswith('…') or tok.endswith('…»'):
        return '…'
    if tok.endswith('»'):
        return '»'
    return tok[-1] if tok[-1] in '،؟.!:؛' else 'w'


def features(tok):
    t = re.sub(r'[^\u0621-\u0652\u0670]', '', tok)
    base = TASHKEEL.sub('', t)
    return [1, len(base), sum(base.count(c) for c in 'اآىو'), base.count('ي'),
            t.count('\u0651'), sum(t.count(c) for c in '\u064B\u064C\u064D'),
            1 if base.startswith(('ال', 'وال', 'بال')) else 0, base.count('ة'),
            sum(base.count(c) for c in 'ءأإؤئ')]


# «ﷺ» حرف واحد في النص يُنطق «صلى الله عليه وسلم»: أربع كلمات بخمسة عشر حرفًا.
SALLA = 4 * MODEL['w'][0] + 15 * MODEL['w'][1]


def expected(cat, tok):
    extra = tok.count('\uFDFA') * SALLA
    if cat in RICH:
        return extra + max(0.06, sum(a * b for a, b in zip(RICH[cat], features(tok))))
    a, b = MODEL[cat][:2]
    return extra + a + b * letters(tok)


def energy(path):
    import numpy as np
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 's16le', '-ac', '1', '-ar', '16000', '-'],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768
    n = len(x) // 160
    e = (x[:n * 160].reshape(n, 160) ** 2).mean(1)
    e = np.convolve(e, np.ones(3) / 3, mode='same')
    return 10 * np.log10(e + 1e-10)


def estimate_marks(path, toks):
    """بداية كل كلمة (مللي ثانية): برمجة ديناميكية على إطارات 10 مللي ثانية تزن
    طول نطق كل كلمة المتوقع، والصمت داخلها (وقفة بعد علامات الترقيم فقط)، وأن تبدأ
    الكلمة حيث يعود الصوت."""
    import numpy as np
    E = energy(path)
    T = len(E)
    sil = (E < np.percentile(E, 95) - SIL_DB).astype(float)
    on = np.nonzero(sil == 0)[0]
    s0, s1 = int(on[0]), int(on[-1]) + 1
    cs = np.concatenate([[0], np.cumsum(sil)])
    N = len(toks)
    cats = [category(t, i == N - 1) for i, t in enumerate(toks)]
    mus = np.array([expected(c, t) for c, t in zip(cats, toks)]) * 100
    rate = float(np.clip(((s1 - s0) - (cs[s1] - cs[s0])) / mus.sum(), 0.6, 1.6))
    t = np.arange(T + 1)

    def frac(a, b):
        a = np.clip(a, 0, T)
        b = np.clip(b, 0, T)
        return (cs[b] - cs[a]) / np.maximum(b - a, 1)
    before = frac(t - 6, t)   # صمت قبل بداية الكلمة
    at = frac(t, t + 3)       # صمت عند بدايتها (لا تبدأ كلمة في صمت)
    INF = 1e18
    cost = np.full(T + 1, INF)
    cost[s0] = 0
    back = []
    for k in range(N):
        c = cats[k]
        _, _, sd, plo, phi = MODEL[c]
        if c in RICH:
            sd *= 0.92
        mu = mus[k] * rate
        sdf = sd * 100 * 1.3 * rate + 3
        plo *= 100
        phi *= 100
        if k == N - 1:
            bc = np.full(T + 1, INF)
            bc[s1] = 0
        elif c == 'w':
            bc = 3 * at
        else:
            bc = 3 * at + 4 * (1 - before)
        new = np.full(T + 1, INF)
        arg = np.zeros(T + 1, dtype=np.int64)
        for d in range(1, min(int(mu + 4 * sdf + phi * 1.6) + 2, T) + 1):
            silin = cs[d:] - cs[:T + 1 - d]
            cc = ((d - silin - mu) / sdf) ** 2
            if c in ('w', 'last'):
                cc = cc + 2 * np.maximum(0, silin - 10) / 10
            else:
                cc = cc + (np.maximum(0, plo * 0.6 - silin) / 10) ** 2 + 0.5 * np.maximum(0, silin - phi * 1.5) / 10
            cand = cost[:T + 1 - d] + cc
            tgt = new[d:]
            better = cand < tgt
            tgt[better] = cand[better]
            arg[d:][better] = np.nonzero(better)[0]
        cost = new + bc
        back.append(arg)
    if cost[s1] >= INF:
        return None
    ends = [s1]
    for k in range(N - 1, 0, -1):
        ends.append(int(back[k][ends[-1]]))
    starts = [s0] + ends[::-1][:-1]
    return [s * 10 for s in starts[:N]]


def estimate():
    done = {}
    skipped = set()
    n = 0
    for f, raw, d in lessons():
        changed = False
        for st in voiced_steps(d):
            if st.get('audio_marks'):
                continue
            sp = spoken(st)
            if sp is None:
                skipped.add(st['audio'])
                continue
            if st['audio'] not in done:
                done[st['audio']] = estimate_marks(os.path.join(ROOT, st['audio']), sp[1].split())
            marks = done[st['audio']]
            if marks:
                st['audio_marks'] = marks
                changed = True
                n += 1
        if changed:
            write(f, raw, d)
    print(f'توقيت مقدَّر: {n} خطوة ({len(done)} مقطعًا)، وبلا نص معروف: {len(skipped)} مقطعًا')


def evaluate(words_json):
    import numpy as np
    table = known(words_json)
    seen = set()
    hit = total = 0.0
    errs = []
    for _, _, d in lessons():
        for st in voiced_steps(d):
            h = os.path.basename(st['audio'])[2:14]
            t = spoken_text(st)
            if h in seen or h not in table or t is None:
                continue
            seen.add(h)
            truth = table[h]
            est = estimate_marks(os.path.join(ROOT, st['audio']), t.split())
            errs += [abs(a - b) for a, b in zip(est, truth)]
            ts = np.arange(truth[0], truth[-1] + 400, 10)
            p = np.searchsorted(est, ts, side='right')
            q = np.searchsorted(truth, ts, side='right')
            hit += float((p == q).sum())
            total += len(ts)
    print(f'{len(seen)} مقطعًا: الكلمة الصحيحة {hit / total:.1%} من الوقت، '
          f'فرق البداية الوسيط {np.median(errs):.0f} مللي ثانية (90% أقل من {np.percentile(errs, 90):.0f})')


def check():
    bad = 0
    unknown = 0
    n = 0
    for _, _, d in lessons():
        for st in voiced_steps(d):
            t = spoken_text(st)
            m = st.get('audio_marks')
            if t is None:
                unknown += 1
                continue
            if m is None or len(m) != len(t.split()) or m != sorted(m):
                bad += 1
                print('ناقص أو غير مطابق:', d['id'], st['audio'])
            else:
                n += 1
    print(f'{n} خطوة بتوقيت سليم، {bad} ناقصة، {unknown} بصوت لا يُعرف نصه (بلا تلوين)')
    return bad


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'check'
    if cmd == 'timings':
        timings(sys.argv[2])
    elif cmd == 'estimate':
        estimate()
    elif cmd == 'evaluate':
        evaluate(sys.argv[2])
    else:
        sys.exit(1 if check() else 0)
