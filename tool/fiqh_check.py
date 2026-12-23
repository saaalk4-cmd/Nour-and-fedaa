#!/usr/bin/env python3
"""يتحقق من أدلة دروس «فقه عباداتي» على نص المصحف (quran-uthmani من AlQuran Cloud)
وعلى ملفات الأحاديث المحلية:

    python3 -I tool/fiqh_check.py          # check: يفشل عند أي خطأ
    python3 -I tool/fiqh_check.py show     # كل خطوة، والكلمات الملوّنة من المصحف
    python3 -I tool/fiqh_check.py sheet    # Markdown لورقة المراجعة (مع التفسير الميسّر)
    python3 -I tool/fiqh_check.py sheet drafts   # الورقة للمسودات وحدها

الدروس: assets/content/lessons/fq_*.json، ومسودات جديدة إن وُجدت في content/drafts/fiqh.
في كل خطوة على آية (ayah، أو choose على آية) تتحقق الأداة أن:
  1) الآية موجودة، وأرقام "words" متتالية داخل كلماتها كما يعدّها التطبيق
     (lib/domain/ayah_words.dart، والعدّ نفسه في tool/tajweed_check.py)؛
  2) المقطع "span" (إن وُجد) داخل الآية، والكلمات الملوّنة داخله؛
  3) كل حروف "check" موجودة في الكلمات الملوّنة بعد حذف التشكيل، فلا يلوّن خطأ
     في الترقيم كلمة غير المقصودة.
وأن كل حديث موجود في assets/content/hadith، وأن الشرح والأسئلة بلا رسم المصحف
(فلا نص قرآني مكتوب يدويًا)، وأن درس الناشئة ودرس المراهقين بنص واحد.
"""
import glob, json, os, re, sys, unicodedata, urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tajweed_check import CACHE, is_word, surah, words_of  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HADITH = os.path.join(ROOT, 'assets/content/hadith')
MUYASSAR = os.path.join(os.path.dirname(CACHE), 'muyassar')
MUYASSAR_API = 'https://api.alquran.cloud/v1/ayah/{}:{}/ar.muyassar'
QURAN_MARKS = re.compile('[ٱۖ-ۭ]')
TEXT_KEYS = ('prompt', 'question', 'tip')


def skeleton(word):
    """الكلمة بلا تشكيل ولا علامات صغيرة (للمطابقة فقط): NFD يفصل المدة والهمزة عن
    حرفها (آ أ إ ؤ ئ ← ا ا ا و ي)، والألف الوصلية ألف."""
    out = ''.join(c for c in unicodedata.normalize('NFD', word)
                  if unicodedata.category(c) not in ('Mn', 'Lm', 'Cf') and c != 'ـ')
    return out.replace('ٱ', 'ا')


def lessons():
    files = sorted(glob.glob(os.path.join(ROOT, 'content/drafts/fiqh/*.json'))) + \
        sorted(glob.glob(os.path.join(ROOT, 'assets/content/lessons/fq_*.json')))
    for f in files:
        yield os.path.relpath(f, ROOT), json.load(open(f, encoding='utf-8'))


def excerpt(text, words, span=None, mark=lambda t: f'**{t}**'):
    """نص الآية (أو مقطعها) كما يعرضه التطبيق، والكلمات الملوّنة بـ[mark]."""
    tokens = text.split()
    idx = []  # رقم الكلمة لكل قطعة، و None لعلامة الوقف
    k = 0
    for t in tokens:
        if is_word(t):
            idx.append(k)
            k += 1
        else:
            idx.append(None)
    start, end, cut_start, cut_end = 0, len(tokens), False, False
    if span:
        a, b = span
        start = 0 if a == 0 else idx.index(a)
        end = idx.index(b) + 1
        while end < len(tokens) and idx[end] is None:
            end += 1
        cut_start = a > 0
        cut_end = any(i is not None for i in idx[end:])
    out = [mark(t) if idx[i] is not None and idx[i] in words else t
           for i, t in enumerate(tokens) if start <= i < end]
    s = ' '.join(out).replace('** **', ' ')
    return ('… ' if cut_start else '') + s + (' …' if cut_end else '')


def check_ayah(lid, i, st):
    """أخطاء خطوة على آية، والكلمات الملوّنة كما في المصحف."""
    where = f'{lid} خطوة {i + 1}'
    s, n, ws = st['surah'], st['ayah'], st['words']
    ay = surah(s)['ayahs']
    if not 1 <= n <= len(ay):
        return [f'{where}: الآية {s}:{n} غير موجودة'], []
    all_words = words_of(ay[n - 1])
    if not ws or any(w < 0 or w >= len(all_words) for w in ws) or ws != sorted(set(ws)):
        return [f'{where}: words {ws} خارج كلمات {s}:{n} ({len(all_words)})'], []
    errs = []
    if ws != list(range(ws[0], ws[-1] + 1)):
        errs.append(f'{where}: الكلمات الملوّنة غير متتالية {ws}')
    span = st.get('span')
    if span is not None:
        if (len(span) != 2 or not 0 <= span[0] <= span[1] < len(all_words)
                or ws[0] < span[0] or ws[-1] > span[1]):
            errs.append(f'{where}: المقطع {span} لا يحوي الكلمات {ws} في {s}:{n} ({len(all_words)})')
        elif span == [0, len(all_words) - 1]:
            errs.append(f'{where}: المقطع هو الآية كلها، فلا داعي له')
    marked = [all_words[w] for w in ws]
    flat = ' '.join(skeleton(w) for w in marked)
    keys = st.get('check') or []
    if not keys:
        errs.append(f'{where}: خطوة على آية بلا check')
    for key in keys:
        if skeleton(key) not in flat:
            errs.append(f'{where}: «{key}» ليس في الكلمات الملوّنة «{" ".join(marked)}» ({s}:{n})')
    return errs, marked


def check_lesson(path, d):
    lid, errs, n_ayah = d['id'], [], 0
    if d.get('section') != 'fiqh':
        errs.append(f'{lid}: القسم ليس fiqh')
    if 'drafts' in path and d.get('content_verified') is not False:
        errs.append(f'{lid}: المسودة يجب أن تكون content_verified: false')
    steps = d['steps']
    if not steps or steps[-1].get('type') != 'reward':
        errs.append(f'{lid}: لا ينتهي بمكافأة')
    for i, st in enumerate(steps):
        for k in TEXT_KEYS:
            if isinstance(st.get(k), str) and QURAN_MARKS.search(st[k]):
                errs.append(f'{lid} خطوة {i + 1}: رسم المصحف في {k} (النص القرآني بالمرجع فقط)')
        for o in st.get('options', []) + st.get('items', []) + \
                [x for p in st.get('pairs', []) for x in p]:
            if QURAN_MARKS.search(o):
                errs.append(f'{lid} خطوة {i + 1}: رسم المصحف في «{o}»')
        if st['type'] == 'hadith' and not os.path.exists(os.path.join(HADITH, st['hadith'] + '.json')):
            errs.append(f'{lid} خطوة {i + 1}: الحديث {st["hadith"]} ليس في assets/content/hadith')
        if 'ayah' in st:
            n_ayah += 1
            errs += check_ayah(lid, i, st)[0]
    if not n_ayah:
        errs.append(f'{lid}: لا دليل من القرآن')
    return errs, n_ayah


def muyassar(s, n):
    """معنى الآية من التفسير الميسّر كما يرسله AlQuran Cloud (يُحفظ محليًا)."""
    os.makedirs(MUYASSAR, exist_ok=True)
    path = os.path.join(MUYASSAR, f'{s}_{n}.json')
    if not os.path.exists(path):
        with urllib.request.urlopen(MUYASSAR_API.format(s, n), timeout=30) as r:
            body = json.load(r)
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(body, f, ensure_ascii=False)
    data = json.load(open(path, encoding='utf-8'))['data']
    assert data['edition']['identifier'] == 'ar.muyassar'
    assert data['surah']['number'] == s and data['numberInSurah'] == n
    return data['text'].strip()


def sheet(drafts_only=False):
    seen = set()
    for path, d in lessons():
        if drafts_only and 'drafts' not in path:
            continue
        key = d['id'].split('_', 2)[-1]
        if key in seen:  # الدرس نفسه للناشئة والمراهقين: يُطبع مرة
            continue
        seen.add(key)
        print(f'\n### {d["title"]} {d.get("icon", "")}')
        print(f'`fq_n_{key}` للناشئة و`fq_m_{key}` للمراهقين، بنص واحد. {d.get("subtitle", "")}')
        for i, st in enumerate(d['steps'], 1):
            t = st['type']
            ref = ''
            if 'ayah' in st:
                sur = surah(st['surah'])
                text = sur['ayahs'][st['ayah'] - 1]
                part = 'من الآية' if st.get('span') else 'الآية'
                ref = (f'> {excerpt(text, st["words"], st.get("span"))} — {sur["name"]}، {part} {st["ayah"]}\n'
                       f'>\n> التفسير الميسّر: {muyassar(st["surah"], st["ayah"])}\n')
            if t == 'read':
                print(f'{i}. **شرح:** {st["prompt"]}')
            elif t == 'ayah':
                print(f'{i}. **دليل من القرآن:**\n{ref}\n   الشرح تحت الآية: {st["prompt"]}')
            elif t == 'hadith':
                h = json.load(open(os.path.join(HADITH, st['hadith'] + '.json'), encoding='utf-8'))
                print(f'{i}. **حديث:** {h["collection"]} {h["number"]}، الراوي: {h["narrator"]}\n> {h["matn"]}')
            elif t == 'choose':
                opts = '، '.join(f'**{o}** ✓' if j == st['answer'] else o
                                for j, o in enumerate(st['options']))
                tip = f'\n   القاعدة بعد الإجابة: {st["tip"]}' if st.get('tip') else ''
                pre = f'\n{ref}' if ref else ''
                print(f'{i}. **سؤال:** {st["question"]}{pre}\n   الخيارات: {opts}{tip}')
            elif t == 'order':
                print(f'{i}. **لعبة ترتيب:** {st["question"]}: ' + ' ← '.join(st['items']))
            elif t == 'match':
                print(f'{i}. **لعبة توصيل:** {st["question"]}: ' +
                      '، '.join(f'{a} — {b}' for a, b in st['pairs']))
            elif t == 'reward':
                print(f'{i}. مكافأة: {st["stars"]} نجوم')
            else:
                print(f'{i}. {t}')


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else 'check'
    errs, n_steps, ids, by_id, out = [], 0, set(), {}, []
    for path, d in lessons():
        lid = d['id']
        if lid in ids:
            errs.append(f'{lid}: معرّف مكرر')
        ids.add(lid)
        by_id[lid] = d
        e, n = check_lesson(path, d)
        errs += e
        n_steps += n
        if mode == 'show':
            out.append(f'\n== {lid} «{d["title"]}» ({path})')
            for i, st in enumerate(d['steps']):
                if 'ayah' in st:
                    marked = check_ayah(lid, i, st)[1]
                    out.append(f'  {i + 1}. {st["type"]} {st["surah"]}:{st["ayah"]} '
                               f'{st["words"]} span={st.get("span")} «{" ".join(marked)}»')
                else:
                    q = st.get('question') or st.get('prompt') or st.get('hadith') or ''
                    out.append(f'  {i + 1}. {st["type"]}: {q}')
    # الدرس نفسه للفئتين: كل شيء مطابق إلا المعرّف والفئة.
    for lid, n in by_id.items():
        if not lid.startswith('fq_n_'):
            continue
        m = by_id.get(lid.replace('fq_n_', 'fq_m_'))
        if m is None:
            errs.append(f'{lid}: لا درس مقابل للمراهقين')
            continue
        for k in set(n) | set(m):
            if k not in ('id', 'band') and n.get(k) != m.get(k):
                errs.append(f'{lid}: «{k}» يختلف عن درس المراهقين')
    if mode == 'show':
        print('\n'.join(out))
    elif mode == 'sheet':
        sheet(drafts_only='drafts' in sys.argv[2:])
    for e in errs:
        print('✗', e)
    print(f'{len(ids)} درس، {n_steps} خطوة على آية، {len(errs)} خطأ')
    sys.exit(1 if errs else 0)


if __name__ == '__main__':
    main()
