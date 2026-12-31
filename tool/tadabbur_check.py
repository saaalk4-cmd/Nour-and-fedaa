#!/usr/bin/env python3
"""يتحقق من دروس «وقفات تدبّر» على نص المصحف (quran-uthmani من AlQuran Cloud) وعلى
«التفسير الميسّر»:

    python3 -I tool/tadabbur_check.py          # check: يفشل عند أي خطأ
    python3 -I tool/tadabbur_check.py show     # كل خطوة، والكلمات الملوّنة من المصحف
    python3 -I tool/tadabbur_check.py sheet    # Markdown لورقة المراجعة
    python3 -I tool/tadabbur_check.py sheet drafts   # الورقة للمسودات وحدها

الدروس: content/drafts/tadabbur/*.json (مسودات)، وassets/content/lessons/td_*.json
بعد الاعتماد. تتحقق الأداة أن:
  1) كل خطوة على آية صحيحة كما في tool/fiqh_check.py: الآية موجودة، والكلمات
     الملوّنة متتالية داخلها، وحروف "check" فيها بعد حذف التشكيل؛
  2) كل خطوة آية تعرض معناها ("meaning")، ولسورتها تفسير في assets/content/tafsir،
     ونص المعنى هناك هو نص التفسير الميسّر للآية نفسها حرفيًا كما يرسله AlQuran
     Cloud (يُحفظ في ~/.cache/buraq/muyassar)؛
  3) لا يتكرر معنى واحد في الدرس (التفسير الميسّر يشرح آيات متتالية معًا أحيانًا)؛
  4) الشرح والأسئلة بلا رسم المصحف، والخيار حتى 30 حرفًا، وسطر القاعدة حتى 90،
     وطرفا لعبة التوصيل قصيران؛
  5) الدرس ينتهي بمكافأة، ودرس الناشئة ودرس المراهقين بنص واحد.
"""
import glob, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fiqh_check import HADITH, QURAN_MARKS, TEXT_KEYS, check_ayah, excerpt, muyassar  # noqa: E402
from tajweed_check import surah  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TAFSIR = os.path.join(ROOT, 'assets/content/tafsir')
MAX_OPTION, MAX_TIP, MAX_LEFT, MAX_RIGHT = 30, 90, 16, 18


def lessons(drafts='tadabbur', prefix='td'):
    """المسودات ثم المعتمد: (مسار الملف، الدرس)."""
    files = sorted(glob.glob(os.path.join(ROOT, f'content/drafts/{drafts}/{prefix}_*.json'))) + \
        sorted(glob.glob(os.path.join(ROOT, f'assets/content/lessons/{prefix}_*.json')))
    return [(os.path.relpath(f, ROOT), json.load(open(f, encoding='utf-8'))) for f in files]


_meanings = {}


def meanings(s):
    """معاني السورة كما في assets/content/tafsir، أو None إن لم يكن لها ملف."""
    if s not in _meanings:
        path = os.path.join(TAFSIR, f'{s}.json')
        _meanings[s] = json.load(open(path, encoding='utf-8'))['meanings'] if os.path.exists(path) else None
    return _meanings[s]


def group_of(s, n):
    """أول آية وآخر آية يشرحها معنى الآية n معًا (مثل SurahMeanings.groupOf)."""
    m = meanings(s)
    first = last = n
    while first > 1 and m[first - 2] == m[n - 1]:
        first -= 1
    while last < len(m) and m[last] == m[n - 1]:
        last += 1
    return first, last


def meaning_of(s, n):
    """(أول آية، آخر آية، معناهما معًا) كما يعرضه التطبيق تحت الآية، أو None."""
    m = meanings(s)
    if m is None or not 1 <= n <= len(m):
        return None
    return (*group_of(s, n), m[n - 1])


def meaning_title(first, last):
    """عنوان المعنى كما في التطبيق (meaningTitle في meanings_view.dart)."""
    if first == last:
        return 'معناها في التفسير الميسّر'
    if last - first == 1:
        return f'معنى الآيتين {first} و{last} في التفسير الميسّر'
    return f'معنى الآيات {first}–{last} في التفسير الميسّر'


def check_meaning(lid, i, st, known=meaning_of):
    where = f'{lid} خطوة {i + 1}'
    s, n = st['surah'], st['ayah']
    m = known(s, n)
    if m is None:
        return [f'{where}: لا معنى محفوظًا للآية {s}:{n}']
    if m[2] != muyassar(s, n):
        return [f'{where}: المعنى المحفوظ للآية {s}:{n} يخالف التفسير الميسّر']
    return []


def check_lesson(path, d, section='tadabbur', known=meaning_of):
    lid, errs, n_ayah, groups = d['id'], [], 0, set()
    if d.get('section') != section:
        errs.append(f'{lid}: القسم ليس {section}')
    if 'drafts' in path and d.get('content_verified') is not False:
        errs.append(f'{lid}: المسودة يجب أن تكون content_verified: false')
    steps = d['steps']
    if not steps or steps[-1].get('type') != 'reward':
        errs.append(f'{lid}: لا ينتهي بمكافأة')
    for i, st in enumerate(steps):
        where = f'{lid} خطوة {i + 1}'
        for k in TEXT_KEYS:
            if isinstance(st.get(k), str) and QURAN_MARKS.search(st[k]):
                errs.append(f'{where}: رسم المصحف في {k} (النص القرآني بالمرجع فقط)')
        for o in st.get('options', []) + st.get('items', []) + \
                [x for p in st.get('pairs', []) for x in p]:
            if QURAN_MARKS.search(o):
                errs.append(f'{where}: رسم المصحف في «{o}»')
        if 'meaning' in st and st['type'] != 'ayah':
            errs.append(f'{where}: المعنى لخطوة آية فقط')
        if st['type'] == 'choose':
            opts = st['options']
            if len(set(opts)) != len(opts) or not 0 <= st['answer'] < len(opts):
                errs.append(f'{where}: خيارات مكررة أو إجابة خارجها')
            errs += [f'{where}: خيار أطول من {MAX_OPTION} حرفًا «{o}»' for o in opts if len(o) > MAX_OPTION]
            if not st.get('tip'):
                errs.append(f'{where}: سؤال بلا سطر القاعدة')
            elif len(st['tip']) > MAX_TIP:
                errs.append(f'{where}: سطر القاعدة أطول من {MAX_TIP} حرفًا')
        if st['type'] == 'match':
            for a, b in st['pairs']:
                if len(a) > MAX_LEFT or len(b) > MAX_RIGHT:
                    errs.append(f'{where}: طرف توصيل طويل «{a}» — «{b}»')
        if st['type'] == 'hadith' and not os.path.exists(os.path.join(HADITH, st['hadith'] + '.json')):
            errs.append(f'{where}: الحديث {st["hadith"]} ليس في assets/content/hadith')
        if 'ayah' in st:
            errs += check_ayah(lid, i, st)[0]
        if st['type'] == 'ayah':
            n_ayah += 1
            if st.get('meaning') is not True:
                errs.append(f'{where}: آية بلا معناها')
                continue
            e = check_meaning(lid, i, st, known)
            errs += e
            if not e:
                g = (st['surah'], *known(st['surah'], st['ayah'])[:2])
                if g in groups:
                    errs.append(f'{where}: المعنى نفسه تكرر في الدرس ({g})')
                groups.add(g)
    if not n_ayah:
        errs.append(f'{lid}: لا آية')
    return errs, n_ayah


def sheet(files, prefix='td', known=meaning_of):
    seen = set()
    for _, d in files:
        key = d['id'].split('_', 2)[-1]
        if key in seen:  # الدرس نفسه للناشئة والمراهقين: يُطبع مرة
            continue
        seen.add(key)
        print(f'\n### {d["title"]} {d.get("icon", "")}')
        print(f'`{prefix}_n_{key}` للناشئة و`{prefix}_m_{key}` للمراهقين، بنص واحد. {d.get("subtitle", "")}')
        for i, st in enumerate(d['steps'], 1):
            t = st['type']
            ref = ''
            if 'ayah' in st:
                sur = surah(st['surah'])
                text = sur['ayahs'][st['ayah'] - 1]
                part = 'من الآية' if st.get('span') else 'الآية'
                ref = f'> {excerpt(text, st["words"], st.get("span"))} — {sur["name"]}، {part} {st["ayah"]}\n'
            if t == 'read':
                print(f'{i}. **شرح:** {st["prompt"]}')
            elif t == 'ayah':
                first, last, text = known(st['surah'], st['ayah'])
                print(f'{i}. **آية:**\n{ref}\n   الشرح تحت الآية: {st["prompt"]}\n'
                      f'   {meaning_title(first, last)} (يظهر تحت الشرح): {text}')
            elif t == 'hadith':
                h = json.load(open(os.path.join(HADITH, st['hadith'] + '.json'), encoding='utf-8'))
                print(f'{i}. **حديث:** {h["collection"]} {h["number"]}، الراوي: {h["narrator"]}\n> {h["matn"]}')
            elif t == 'choose':
                opts = ' / '.join(f'**{o}** ✓' if j == st['answer'] else o
                                for j, o in enumerate(st['options']))
                tip = f'\n   القاعدة بعد الإجابة: {st["tip"]}' if st.get('tip') else ''
                pre = ''
                if ref:
                    pre = (f'\n{ref}\n   للمراجع، معنى الآية في التفسير الميسّر (لا يظهر مع السؤال): '
                           f'{muyassar(st["surah"], st["ayah"])}')
                print(f'{i}. **سؤال:** {st["question"]}{pre}\n   الخيارات: {opts}{tip}')
            elif t == 'order':
                print(f'{i}. **لعبة ترتيب:** {st["question"]}: ' + ' ← '.join(st['items']))
            elif t == 'match':
                print(f'{i}. **لعبة توصيل:** {st["question"]}: ' +
                      ' / '.join(f'{a} — {b}' for a, b in st['pairs']))
            elif t == 'reward':
                print(f'{i}. مكافأة: {st["stars"]} نجوم')
            else:
                print(f'{i}. {t}')


def run(files, prefix='td', section='tadabbur', known=meaning_of, more=lambda path, d: []):
    """check أو show أو sheet على [files]. و[more] ما يخص قسمًا وحده من أخطاء الدرس."""
    mode = sys.argv[1] if len(sys.argv) > 1 else 'check'
    errs, n_steps, ids, by_id, out = [], 0, set(), {}, []
    for path, d in files:
        lid = d['id']
        if lid in ids:
            errs.append(f'{lid}: معرّف مكرر')
        ids.add(lid)
        by_id[lid] = d
        e, n = check_lesson(path, d, section, known)
        errs += e + more(path, d)
        n_steps += n
        if mode == 'show':
            out.append(f'\n== {lid} «{d["title"]}» ({path})')
            for i, st in enumerate(d['steps']):
                if 'ayah' in st:
                    marked = check_ayah(lid, i, st)[1]
                    out.append(f'  {i + 1}. {st["type"]} {st["surah"]}:{st["ayah"]} '
                               f'{st["words"]} «{" ".join(marked)}»')
                else:
                    q = st.get('question') or st.get('prompt') or ''
                    out.append(f'  {i + 1}. {st["type"]}: {q}')
    # الدرس نفسه للفئتين: كل شيء مطابق إلا المعرّف والفئة.
    for lid, n in by_id.items():
        if not lid.startswith(f'{prefix}_n_'):
            continue
        m = by_id.get(lid.replace('_n_', '_m_'))
        if m is None:
            errs.append(f'{lid}: لا درس مقابل للمراهقين')
            continue
        for k in set(n) | set(m):
            if k not in ('id', 'band') and n.get(k) != m.get(k):
                errs.append(f'{lid}: «{k}» يختلف عن درس المراهقين')
    if mode == 'show':
        print('\n'.join(out))
    elif mode == 'sheet':
        sheet([(p, d) for p, d in files if 'drafts' not in sys.argv[2:] or 'drafts' in p], prefix, known)
    for e in errs:
        print('✗', e)
    print(f'{len(ids)} درس، {n_steps} آية بمعناها، {len(errs)} خطأ')
    return 1 if errs else 0


if __name__ == '__main__':
    sys.exit(run(lessons()))
