#!/usr/bin/env python3
"""يتحقق من أمثلة دروس التجويد على نص المصحف نفسه (quran-uthmani من AlQuran Cloud).

    python3 -I tool/tajweed_check.py            # check: يفشل عند أي خطأ
    python3 -I tool/tajweed_check.py show       # كل خطوة بكلماتها الملوّنة وأحكامها
    python3 -I tool/tajweed_check.py sheet      # Markdown لورقة المراجعة
    python3 -I tool/tajweed_check.py find ikhfa # أمثلة حكم من جزء عمّ والفاتحة

الدروس: assets/content/lessons/tj_*.json، ومسودات جديدة إن وُجدت في content/drafts/tajweed.
كل خطوة فيها آية (ayah، أو choose على آية) تذكر الحكم في "rule"، فتتحقق الأداة أن:
  1) أرقام "words" داخل كلمات الآية كما يعدّها التطبيق (lib/domain/ayah_words.dart:
     النص يُقسم على المسافات، وعلامات الوقف ليست كلمات، والبسملة تُحذف من أول آية
     إلا في الفاتحة والتوبة)؛
  2) الحكم موجود فعلًا في الكلمات الملوّنة (الحرف وما بعده كلاهما ملوّن)؛
  3) في سؤال الاختيار: الخيار الصحيح اسم الحكم نفسه، ولا يوجد حكم خيار آخر فيها.

المصنّف هنا قواعد رواية حفص المشهورة للأمثلة الواضحة فقط (النون الساكنة والتنوين،
والميم الساكنة، والغنة، والقلقلة، والمد الطبيعي)، ليمنع خطأ الترقيم والنقل؛ أما الشرح
نفسه فيعتمده المراجع الشرعي. لا يُكتب نص قرآني يدويًا: النص كله من المصدر بالمرجع.
"""
import glob, json, os, sys, unicodedata, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.environ.get('BURAQ_QURAN_CACHE') or os.path.join(
    os.path.expanduser('~'), '.cache', 'buraq', 'quran')
API = 'https://api.alquran.cloud/v1/surah/{}/quran-uthmani'

# --- نص المصحف -------------------------------------------------------------

_surahs = {}


def surah(n):
    """آيات السورة كما يعرضها التطبيق (بلا BOM، والبسملة محذوفة من أول آية)."""
    if n in _surahs:
        return _surahs[n]
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, f'{n}.json')
    if not os.path.exists(path):
        with urllib.request.urlopen(API.format(n), timeout=30) as r:
            body = json.load(r)
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(body, f, ensure_ascii=False)
    data = json.load(open(path, encoding='utf-8'))['data']
    if data['number'] != n or data['numberOfAyahs'] != len(data['ayahs']):
        sys.exit(f'بيانات السورة {n} غير متطابقة')
    clean = lambda s: s.replace('﻿', '').strip()
    ayahs = [clean(a['text']) for a in data['ayahs']]
    if n not in (1, 9):
        b = surah(1)['basmala']
        if ayahs[0].startswith(b + ' '):
            ayahs[0] = ayahs[0][len(b) + 1:]
    _surahs[n] = {'name': clean(data['name']), 'ayahs': ayahs,
                  'basmala': ayahs[0] if n == 1 else None}
    return _surahs[n]


def is_word(token):
    return any(0x0621 <= ord(c) <= 0x064A or 0x0671 <= ord(c) <= 0x06D3 for c in token)


def words_of(text):
    """كلمات الآية بترتيبها (بلا علامات الوقف)، كما في ayahTokens."""
    return [t for t in text.split() if is_word(t)]


# --- المصنّف ---------------------------------------------------------------

FATHA, DAMMA, KASRA = 'َ', 'ُ', 'ِ'
TANWEEN = {'ً', 'ٌ', 'ٍ'}
SHADDA, SUKUN, MADDA = 'ّ', 'ْ', 'ٓ'
DAGGER_ALIF, SILENT = 'ٰ', '۟'
HARAKAT = {FATHA, DAMMA, KASRA} | TANWEEN | {SHADDA}
WASLA = 'ٱ'
HAMZAS = set('ءأإآؤئ')
HALQ = HAMZAS | set('هعحغخ')
YANMOU = set('ينمو')
IKHFA = set('تثجدذزسشصضطظفقك')
QALQALA = set('قطبجد')
ALIF_SEATS = set('اى')

RULES = {
    'izhar': 'إظهار',
    'idgham_ghunnah': 'إدغام بغنة',
    'idgham_no_ghunnah': 'إدغام بلا غنة',
    'iqlab': 'إقلاب',
    'ikhfa': 'إخفاء',
    'izhar_shafawi': 'إظهار شفوي',
    'idgham_shafawi': 'إدغام شفوي',
    'ikhfa_shafawi': 'إخفاء شفوي',
    'ghunnah': 'غنة',
    'qalqalah_sughra': 'قلقلة صغرى',
    'qalqalah_kubra': 'قلقلة كبرى',
    'madd_tabii': 'مد طبيعي',
    # أوصاف لا أحكام: لأسئلة «نون ساكنة أم تنوين؟».
    'noon_sakinah': 'نون ساكنة',
    'tanween': 'تنوين',
    'meem_sakinah': 'ميم ساكنة',
}
# أسماء الخيارات في الأسئلة ← الحكم (اسم مختصر أو كامل).
OPTION_RULES = {v: k for k, v in RULES.items()}
OPTION_RULES.update({
    'إدغام': None,  # مبهم بين النوعين: لا يُقبل خيارًا صحيحًا ولا يُتحقق منه
    'إظهار حلقي': 'izhar', 'إخفاء حقيقي': 'ikhfa',
    'إدغام بغُنّة': 'idgham_ghunnah', 'إدغام بلا غُنّة': 'idgham_no_ghunnah',
    'غُنّة': 'ghunnah', 'مدّ طبيعي': 'madd_tabii',
    'إدغام متماثلين': 'idgham_shafawi', 'إدغام مثلين': 'idgham_shafawi',
})
# أحكام لا تجتمع في سؤال واحد: كلٌّ منها يُسأل عنه مع إخوته فقط.
FAMILIES = [
    {'izhar', 'idgham_ghunnah', 'idgham_no_ghunnah', 'iqlab', 'ikhfa'},
    {'izhar_shafawi', 'idgham_shafawi', 'ikhfa_shafawi'},
    {'qalqalah_sughra', 'qalqalah_kubra'},
    {'noon_sakinah', 'tanween', 'meem_sakinah'},
]


def units(word):
    """الكلمة حروفًا: [(الحرف، علاماته)]، والتطويل يُهمل."""
    out = []
    for c in word:
        if unicodedata.category(c) == 'Mn':
            if out:
                out[-1] = (out[-1][0], out[-1][1] + c)
        elif c != 'ـ':
            out.append((c, ''))
    return out


def classify(text):
    """أحكام الآية: [(الحكم، {أرقام الكلمات التي يقع فيها الحرف وما بعده})]."""
    ws = [units(w) for w in words_of(text)]
    hits = []

    def after(wi, ui):
        """أول حرف منطوق بعد الحرف (wi, ui) وموضعه، أو None عند آخر الآية."""
        w, u = wi, ui + 1
        while True:
            if u >= len(ws[w]):
                w, u = w + 1, 0
                if w >= len(ws):
                    return None
                continue
            ch, marks = ws[w][u]
            if SILENT in marks:
                u += 1
                continue
            return ch, marks, w

    for wi, w in enumerate(ws):
        last_word = wi == len(ws) - 1
        for ui, (ch, marks) in enumerate(w):
            prev = w[ui - 1] if ui else None
            # النون الساكنة والتنوين.
            tanween = bool(TANWEEN & set(marks))
            noon = ch == 'ن' and not (HARAKAT & set(marks))
            if tanween or noon:
                k = ui
                if tanween:  # ألف التنوين أو ياؤه لا تُنطق وصلًا.
                    while k + 1 < len(w) and w[k + 1][0] in ALIF_SEATS and not w[k + 1][1]:
                        k += 1
                nxt = after(wi, k)
                if nxt is not None:
                    hits.append(('tanween' if tanween else 'noon_sakinah', {wi}))
                    c2, m2, w2 = nxt
                    span = {wi, w2}
                    if c2 == WASLA:
                        pass  # يُكسر التنوين أو النون: ليس من الأحكام الأربعة
                    elif c2 in HALQ:
                        hits.append(('izhar', span))
                    elif c2 in YANMOU:
                        # في كلمة واحدة («الدنيا») إظهار مطلق: لا يُستعمل مثالًا.
                        hits.append(('idgham_ghunnah' if w2 != wi else 'izhar_mutlaq', span))
                    elif c2 in 'لر':
                        hits.append(('idgham_no_ghunnah', span))
                    elif c2 == 'ب':
                        hits.append(('iqlab', span))
                    elif c2 in IKHFA:
                        hits.append(('ikhfa', span))
            # الميم الساكنة.
            if ch == 'م' and not (HARAKAT & set(marks)):
                nxt = after(wi, ui)
                if nxt is not None:
                    hits.append(('meem_sakinah', {wi}))
                    c2, m2, w2 = nxt
                    span = {wi, w2}
                    if c2 == 'ب':
                        hits.append(('ikhfa_shafawi', span))
                    elif c2 == 'م':
                        hits.append(('idgham_shafawi', span))
                    elif c2 != WASLA:
                        hits.append(('izhar_shafawi', span))
            # الغنة: النون والميم المشددتان.
            if ch in 'نم' and SHADDA in marks:
                hits.append(('ghunnah', {wi}))
            # القلقلة.
            if ch in QALQALA:
                is_last = last_word and ui == len(w) - 1
                if SUKUN in marks and not is_last:
                    hits.append(('qalqalah_sughra', {wi}))
                elif is_last and SHADDA not in marks:
                    hits.append(('qalqalah_kubra', {wi}))
            # المد الطبيعي: حرف المد بعد حركته، بلا همز ولا سكون بعده، ولا بعد همز.
            madd = ((ch == 'ا' and not marks and prev and FATHA in prev[1])
                    or (ch == 'و' and not marks and prev and DAMMA in prev[1])
                    or (ch in 'يى' and not marks and prev and KASRA in prev[1]))
            dagger = DAGGER_ALIF in marks and MADDA not in marks
            if madd or dagger:
                badal = madd and prev[0] in HAMZAS
                nxt = after(wi, ui)
                # عند الوقف آخر الآية يصير عارضًا للسكون.
                arid = last_word and (ui >= len(w) - 2)
                hamza_next = nxt is not None and nxt[0] in HAMZAS
                if not (badal or arid or hamza_next or nxt is None):
                    hits.append(('madd_tabii', {wi}))
    return hits


def focus(text, words):
    """الأحكام التي يقع حرفها وما بعده كلاهما في الكلمات الملوّنة."""
    return {r for r, span in classify(text) if span <= set(words)}


# --- الدروس ---------------------------------------------------------------

def lessons():
    files = sorted(glob.glob(os.path.join(ROOT, 'content/drafts/tajweed/*.json'))) + \
        sorted(glob.glob(os.path.join(ROOT, 'assets/content/lessons/tj_*.json')))
    for f in files:
        yield os.path.relpath(f, ROOT), json.load(open(f, encoding='utf-8'))


def check_step(lid, i, st):
    """أخطاء خطوة فيها آية، وكلماتها الملوّنة، وأحكامها."""
    errs = []
    s, n, ws = st['surah'], st['ayah'], st['words']
    ay = surah(s)['ayahs']
    if not 1 <= n <= len(ay):
        return [f'{lid} خطوة {i + 1}: الآية {s}:{n} غير موجودة'], [], set()
    text = ay[n - 1]
    all_words = words_of(text)
    if not ws or any(w < 0 or w >= len(all_words) for w in ws) or ws != sorted(set(ws)):
        return [f'{lid} خطوة {i + 1}: words {ws} خارج كلمات {s}:{n} ({len(all_words)})'], [], set()
    marked = [all_words[w] for w in ws]
    if ws != list(range(ws[0], ws[-1] + 1)):
        errs.append(f'{lid} خطوة {i + 1}: الكلمات الملوّنة غير متتالية {ws}')
    said = st.get('question') or st.get('prompt') or ''
    if ('الكلمتين الملوّنتين' in said and len(ws) != 2) or \
            ('الكلمة الملوّنة' in said and len(ws) != 1):
        errs.append(f'{lid} خطوة {i + 1}: النص يذكر عددًا من الكلمات غير {len(ws)}')
    got = focus(text, ws)
    rule = st.get('rule')
    if rule not in RULES:
        errs.append(f'{lid} خطوة {i + 1}: rule غير معروف {rule!r}')
    elif rule not in got:
        errs.append(f'{lid} خطوة {i + 1}: «{RULES[rule]}» ليس في {" ".join(marked)} ({s}:{n})؛ الموجود: {sorted(got)}')
    if st['type'] == 'choose':
        right = st['options'][st['answer']]
        if right in OPTION_RULES and OPTION_RULES[right] != rule:
            errs.append(f'{lid} خطوة {i + 1}: الخيار الصحيح «{right}» لا يطابق rule {rule}')
        fam = next((f for f in FAMILIES if rule in f), set())
        for j, o in enumerate(st['options']):
            r = OPTION_RULES.get(o)
            if j != st['answer'] and r and r in got and r in fam:
                errs.append(f'{lid} خطوة {i + 1}: الخيار «{o}» صحيح أيضًا في {" ".join(marked)}')
    return errs, marked, got


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else 'check'
    if mode == 'find':
        return find(sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 12)
    errs, n_steps, ids = [], 0, set()
    out = []
    for path, d in lessons():
        lid = d['id']
        if lid in ids:
            errs.append(f'{lid}: معرّف مكرر')
        ids.add(lid)
        if mode == 'show':
            out.append(f'\n== {lid} «{d["title"]}» ({path})')
        for i, st in enumerate(d['steps']):
            if 'ayah' not in st:
                if mode == 'show':
                    q = st.get('question') or st.get('prompt') or ''
                    out.append(f'  {i + 1}. {st["type"]}: {q}')
                continue
            n_steps += 1
            e, marked, got = check_step(lid, i, st)
            errs += e
            if mode == 'show':
                out.append(f'  {i + 1}. {st["type"]} {st["surah"]}:{st["ayah"]} {st["words"]} '
                           f'«{" ".join(marked)}» rule={st.get("rule")} found={sorted(got)}')
    if mode == 'show':
        print('\n'.join(out))
    elif mode == 'sheet':
        sheet()
    for e in errs:
        print('✗', e)
    print(f'{len(ids)} درس، {n_steps} خطوة على آية، {len(errs)} خطأ')
    sys.exit(1 if errs else 0)


def find(rule, limit):
    """أمثلة حكم من جزء عمّ ثم الفاتحة، من السور القصيرة أولًا."""
    shown = 0
    for s in list(range(114, 77, -1)) + [1]:
        for n, text in enumerate(surah(s)['ayahs'], 1):
            ws = words_of(text)
            for r, span in classify(text):
                if r != rule:
                    continue
                idx = sorted(span)
                print(f'{s}:{n} words={idx} «{" ".join(ws[i] for i in idx)}»')
                shown += 1
                if shown >= limit:
                    return


# --- ورقة المراجعة -------------------------------------------------------

def highlighted(text, words):
    """نص الآية والكلمات الملوّنة بخط عريض (للورقة)."""
    out, k = [], 0
    for t in text.split():
        if is_word(t):
            out.append(f'**{t}**' if k in words else t)
            k += 1
        else:
            out.append(t)
    return ' '.join(out).replace('** **', ' ')


def sheet():
    seen = set()
    for path, d in lessons():
        key = d['id'].split('_', 2)[-1]
        if key in seen:  # الدرس نفسه للناشئة والمراهقين: يُطبع مرة
            continue
        seen.add(key)
        print(f'\n### {d["title"]} {d.get("icon", "")}')
        print(f'`tj_n_{key}` للناشئة و`tj_m_{key}` للمراهقين، بنص واحد')
        for i, st in enumerate(d['steps'], 1):
            t = st['type']
            ref = ''
            if 'ayah' in st:
                sur = surah(st['surah'])
                text = sur['ayahs'][st['ayah'] - 1]
                ref = f'> {highlighted(text, st["words"])} ﴿{st["ayah"]}﴾ — {sur["name"]}\n'
            if t == 'ayah':
                print(f'{i}. **شرح على آية** ({RULES[st["rule"]]}):\n{ref}\n   {st["prompt"]}')
            elif t == 'choose':
                opts = '، '.join(f'**{o}** ✓' if j == st['answer'] else o
                                for j, o in enumerate(st['options']))
                tip = f'\n   القاعدة بعد الإجابة: {st["tip"]}' if st.get('tip') else ''
                print(f'{i}. **سؤال:** {st["question"]}\n{ref}   الخيارات: {opts}{tip}')
            elif t == 'reward':
                print(f'{i}. مكافأة: {st["stars"]} نجوم')
            else:
                print(f'{i}. {t}')


if __name__ == '__main__':
    main()
