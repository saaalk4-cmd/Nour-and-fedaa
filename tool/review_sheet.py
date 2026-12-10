#!/usr/bin/env python3
"""يطبع ورقة مراجعة (Markdown) لمسودات مستوى: python3 tool/review_sheet.py atfal2

لكل مسودة: العنوان، والمصدر، ونص الحديث كاملًا من assets/content/hadith، والأسئلة
بخياراتها والإجابة الصحيحة مُعلَّمة، ومكان لقرار المراجع.

ومسودات القصص: python3 -I tool/review_sheet.py stories
لكل مشهد: السرد، ونص الآيات من المصحف (quran-uthmani) والتفسير الميسّر كما يرسلهما
AlQuran Cloud بالمرجع (لا يُكتب نص قرآني يدويًا)، وأساس المشاهد التي بلا آيات من
content/drafts/stories/notes.json، مع تعليم ما يحتاج قرار المراجع.
"""
import importlib.util, json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STORY_TAIL = ' نص الآيات يُعرض من المصحف بالمرجع. السرد والعبرة مسودة بانتظار المراجع الشرعي.'


def _hadith_quote(hid):
    h = json.load(open(os.path.join(ROOT, 'assets/content/hadith', hid + '.json'), encoding='utf-8'))
    return f'> **{h["collection"]} {h["number"]}** (الراوي: {h["narrator"]}): {h["matn"]}'


def stories():
    import urllib.request

    cache = {}

    def ayah(surah, n, edition):
        key = (surah, n, edition)
        if key not in cache:
            url = f'https://api.alquran.cloud/v1/ayah/{surah}:{n}/{edition}'
            with urllib.request.urlopen(url, timeout=30) as r:
                cache[key] = json.load(r)['data']
        return cache[key]

    # البسملة من الفاتحة نفسها، كما يفعل التطبيق، لتُحذف من أول آية في السورة.
    basmala = ayah(1, 1, 'quran-uthmani')['text'].replace('﻿', '').strip()
    notes = json.load(open(os.path.join(ROOT, 'content/drafts/stories/notes.json'), encoding='utf-8'))
    folder = os.path.join(ROOT, 'assets/content/stories')
    out, i = [], 0
    for name in sorted(os.listdir(folder)):
        d = json.load(open(os.path.join(folder, name), encoding='utf-8'))
        if d.get('content_verified'):
            continue
        i += 1
        story_notes = notes.get(d['id'], {})
        shown = {}  # التفسير الميسّر يجمع آيات متتالية في نص واحد؛ لا نكرره في القصة نفسها.
        out.append(f'### {i}. {d["title"]} {d["icon"]}')
        out.append(f'`{d["id"]}` · المصدر: {d["source_note"].replace(STORY_TAIL, "")}')
        out.append(f'العبرة في آخر القصة: {d["lesson"]}')
        out.append('')
        for k, sc in enumerate(d['scenes'], 1):
            out.append(f'{k}. {sc["emoji"]} {sc["narration"]}')
            ref = sc.get('ayah')
            if ref:
                texts, meanings = [], []
                for n in range(ref['from'], ref['to'] + 1):
                    t = ayah(ref['surah'], n, 'quran-uthmani')
                    s = t['text'].replace('﻿', '').strip()
                    if n == 1 and s.startswith(basmala + ' '):
                        s = s[len(basmala) + 1:]
                    texts.append(f'{s} ﴿{n}﴾')
                    m = ayah(ref['surah'], n, 'ar.muyassar')['text'].strip()
                    if m not in meanings:
                        meanings.append(m)
                span = str(ref['from']) if ref['from'] == ref['to'] else f'{ref["from"]}–{ref["to"]}'
                surah_name = t['surah']['name']
                out.append(f'   > {" ".join(texts)} ({surah_name} {span})')
                for m in meanings:
                    if m in shown:
                        out.append(f'   التفسير الميسّر: نفسه في المشهد {shown[m]}.')
                    else:
                        shown[m] = k
                        out.append(f'   التفسير الميسّر: {m}')
            note = story_notes.get(str(k))
            if note:
                if note.get('flag'):
                    out.append(f'   ⚠️ يحتاج قرارك: {note["note"]}')
                else:
                    out.append(f'   الأساس: {note["note"]}')
                if note.get('hadith'):
                    out.append('   ' + _hadith_quote(note['hadith']))
            elif not ref:
                raise SystemExit(f'{d["id"]} مشهد {k}: بلا آيات ولا أساس في notes.json')
        out.append('')
        out.append('القرار: ☐ موافق ☐ موافق بتعديل ☐ مرفوض — الملاحظة: ……')
        out.append('')
    print('\n'.join(out))


def main(key):
    folder = os.path.join(ROOT, 'content/drafts', key)
    out = []
    # بنفس ترتيب المنهج (ترتيب DRAFT_LIST في المولّد).
    sys.path.insert(0, os.path.join(ROOT, 'tool'))
    gen_path = os.path.join(ROOT, 'tool', f'gen_{key}_year.py')
    if not os.path.exists(gen_path):
        gen_path = os.path.join(ROOT, 'tool', f'gen_{key}.py')
    spec = importlib.util.spec_from_file_location('gen', gen_path)
    gen = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(gen)
    approved = getattr(gen, 'APPROVED', None) or ()
    i = 0
    for g in gen.DRAFT_LIST:
        path = os.path.join(folder, g['id'] + '.json')
        if g['id'] in approved or not os.path.exists(path):
            continue  # اتوافق عليه خلاص (ملف مسودة المستوى التاني بيفضل موجود)
        i += 1
        d = json.load(open(path))
        out.append(f'### {i}. {d["title"]}')
        note = d['source_note'].replace(' مسودة بانتظار المراجع الشرعي.', '').split('؛')[0]
        out.append(f'`{d["id"]}` · المصدر: {note}')
        out.append('')
        for st in d['steps']:
            t = st['type']
            if t == 'hadith':
                out.append(_hadith_quote(st['hadith']))
                out.append('')
            elif t == 'choose':
                opts = ' · '.join(('**✔ ' + o + '**') if j == st['answer'] else o
                                  for j, o in enumerate(st['options']))
                out.append(f'- سؤال: {st["question"]} — {opts}')
            elif t == 'order':
                pics = st.get('pictures') or [''] * len(st['items'])
                out.append('- رتّب: ' + ' ← '.join(f'{p} {x}'.strip() for p, x in zip(pics, st['items'])))
                if st.get('pictures'):
                    out.append('  (الصور بطاقات كبيرة يرتّبها الطفل، والاسم تحت كل صورة)')
        out.append('')
        out.append('القرار: ☐ موافق ☐ موافق بتعديل ☐ مرفوض — الملاحظة: ……')
        out.append('')
    print('\n'.join(out))


if __name__ == '__main__':
    stories() if sys.argv[1] == 'stories' else main(sys.argv[1])
