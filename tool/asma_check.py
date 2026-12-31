#!/usr/bin/env python3
"""يتحقق من دروس «أسماء الله الحسنى» على نص المصحف (quran-uthmani من AlQuran Cloud)
وعلى «التفسير الميسّر» وملفات الأحاديث المحلية:

    python3 -I tool/asma_check.py          # check: يفشل عند أي خطأ
    python3 -I tool/asma_check.py show     # كل خطوة، والكلمات الملوّنة من المصحف
    python3 -I tool/asma_check.py sheet    # Markdown لورقة المراجعة، وأوله جدول الأسماء
    python3 -I tool/asma_check.py sheet drafts   # الورقة للمسودات وحدها

الدروس: content/drafts/asma/as_*.json (مسودات)، وassets/content/lessons/as_*.json بعد
الاعتماد. تتحقق الأداة من كل ما تتحقق منه tool/tadabbur_check.py (الآية والكلمات
الملوّنة، والمعنى المعروض بنص التفسير الميسّر، وطول الكلام، والدرس نفسه للفئتين)، وأن:
  1) ملف معاني الآيات المفردة (tafsir_ayat.json مع المسودات، وassets/content/tafsir/
     ayat.json بعد الاعتماد): كل معنى نص التفسير الميسّر لكل آية يذكرها، ولا يشرح
     التي قبلها ولا التي بعدها، ولا يبقى فيه معنى لا يعرضه درس؛
  2) كل اسم في عنوان الدرس ملوّن في آية من آياته؛
  3) لا اسم من أسماء الله بين الخيارات الخاطئة؛
  4) سؤال المعنى ولعبة التوصيل من جدول المعاني نفسه (NAMES في tool/gen_asma.py):
     خيارات السؤال كلها معانٍ صحيحة لأسماء تعلّمها الطفل في هذا الدرس أو قبله، والصحيح
     منها معنى الاسم المسؤول عنه.
"""
import glob, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fiqh_check import check_ayah, muyassar, skeleton  # noqa: E402
from gen_asma import LESSONS, NAMES, WHICH  # noqa: E402
from tadabbur_check import lessons, meaning_of, run  # noqa: E402
from tajweed_check import surah  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERSES = [os.path.join(ROOT, p) for p in
          ('content/drafts/asma/tafsir_ayat.json', 'assets/content/tafsir/ayat.json')]
TAUGHT = {num: names for num, _, _, _, names, _ in LESSONS}
ASKED = re.compile(re.escape(WHICH).replace(r'\{\}', '(.+)'))

verses = [(path, m) for path in VERSES if os.path.exists(path)
          for m in json.load(open(path, encoding='utf-8'))['meanings']]


def known(s, n):
    """المعنى كما يعرضه التطبيق: من معاني السورة كلها، وإلا فمن الآيات المفردة."""
    return meaning_of(s, n) or next(
        ((m['first'], m['last'], m['text']) for _, m in verses
         if m['surah'] == s and m['first'] <= n <= m['last']), None)


def bare(word):
    """الكلمة بلا تشكيل ولا ألف، فيستوي رسم المصحف والرسم المعتاد."""
    return skeleton(word).replace('ا', '').replace('ى', 'ي')


def marked(d):
    """(السورة، الآية، كلماتها الملوّنة) لكل خطوة آية في الدرس."""
    for i, st in enumerate(d['steps']):
        if st['type'] == 'ayah':
            yield st['surah'], st['ayah'], check_ayah(d['id'], i, st)[1]


def verse_of(name, d):
    """أول آية في الدرس لُوّن فيها الاسم، أو None."""
    key = bare(name[2:])
    return next(((s, n) for s, n, words in marked(d) if any(key in bare(w) for w in words)), None)


def plain(text):
    """الكلام بلا تشكيل."""
    return re.sub('[ً-ْ]', '', text)


def names_in(text):
    """أسماء الله المعرّفة المكتوبة في [text]، ولو سبقتها حروف كالواو والباء واللام."""
    words = plain(text).split()
    forms = {'الله': '[بكت]?الله|لله', **{n: f'[بك]?{plain(n)}|لل{plain(n)[2:]}' for n in NAMES}}
    return [n for n, form in forms.items() if any(re.fullmatch(f'[وف]?(?:{form})', w) for w in words)]


def check_file():
    errs, shown = [], {(st['surah'], st['ayah']) for _, d in files for st in d['steps'] if st.get('meaning')}
    for path, m in verses:
        s, first, last = m['surah'], m['first'], m['last']
        where = f'{os.path.relpath(path, ROOT)} {s}:{first}–{last}'
        count = len(surah(s)['ayahs'])
        if not 1 <= first <= last <= count:
            errs.append(f'{where}: آيات غير موجودة')
            continue
        if any(muyassar(s, n) != m['text'] for n in range(first, last + 1)):
            errs.append(f'{where}: يخالف التفسير الميسّر')
        for n in (first - 1, last + 1):
            if 1 <= n <= count and muyassar(s, n) == m['text']:
                errs.append(f'{where}: المعنى يشرح الآية {n} أيضًا')
        if meaning_of(s, first):
            errs.append(f'{where}: للسورة ملف معانٍ كامل')
        if not any((s, n) in shown for n in range(first, last + 1)):
            errs.append(f'{where}: لا درس يعرضه')
    return errs


def check_names(_, d):
    lid, errs = d['id'], []
    num = lid.split('_')[-1]
    learned = [n for k in sorted(TAUGHT) if k <= num for n in TAUGHT[k]]
    for name in TAUGHT.get(num, []):
        if plain(name) not in plain(d['title']):
            errs.append(f'{lid}: «{name}» ليس في العنوان')
        if verse_of(name, d) is None:
            errs.append(f'{lid}: «{name}» غير ملوّن في آية من الدرس')
    for i, st in enumerate(d['steps']):
        where = f'{lid} خطوة {i + 1}'
        if st['type'] == 'choose':
            right = st['options'][st['answer']]
            wrong = [o for o in st['options'] if o != right]
            asked = ASKED.fullmatch(st['question'])
            if asked:
                texts = {NAMES[n][0]: n for n in learned}
                if NAMES.get(asked[1], [None])[0] != right:
                    errs.append(f'{where}: الإجابة ليست معنى «{asked[1]}» في الجدول')
                errs += [f'{where}: «{o}» ليس معنى اسم سبق تعلّمه' for o in st['options'] if o not in texts]
            elif st['question'] != 'ما معنى «حسبنا الله»؟':  # خياراتها كلها حق: كافينا وخلقنا ورزقنا.
                errs += [f'{where}: اسم من أسماء الله في خيار خاطئ «{o}»' for o in wrong if names_in(o)]
        if st['type'] == 'match' and st['pairs'][0][0].startswith('ال'):
            for a, b in st['pairs']:
                if a not in learned or NAMES[a][1] != b:
                    errs.append(f'{where}: «{a}» — «{b}» ليس في جدول الأسماء التي تعلّمها')
    return errs


def table():
    """جدول الأسماء لورقة المراجعة: الاسم وآيته، ومعناه حيث يُسأل عنه الطفل."""
    ours = [d for _, d in files if d['id'].startswith('as_n_')]
    steps = [st for d in ours for st in d['steps']]
    asked = {o for st in steps if st['type'] == 'choose' and ASKED.fullmatch(st['question'])
             for o in st['options']}
    paired = {a for st in steps if st['type'] == 'match' for a, _ in st['pairs']}
    print('| الاسم | آيته في الدرس | معناه في الأسئلة | معناه في لعبة التوصيل |\n|---|---|---|---|')
    for d, (_, names) in zip(ours, sorted(TAUGHT.items())):
        for name in names:
            s, n = verse_of(name, d)
            meaning, short = NAMES[name]
            print(f'| {name} | {surah(s)["name"]} {n} | {meaning if meaning in asked else "—"} | '
                  f'{short if name in paired else "—"} |')


files = lessons('asma', 'as')

if __name__ == '__main__':
    if sys.argv[1:2] == ['sheet']:
        table()
    more = check_file()
    code = run(files, 'as', 'asma', known, check_names)
    for e in more:
        print('✗', e)
    sys.exit(1 if more else code)
