#!/usr/bin/env python3
"""يطبع ورقة مراجعة (Markdown) لمسودات مستوى: python3 tool/review_sheet.py atfal2

لكل مسودة: العنوان، والمصدر، ونص الحديث كاملًا من assets/content/hadith، والأسئلة
بخياراتها والإجابة الصحيحة مُعلَّمة، ومكان لقرار المراجع.
"""
import importlib.util, json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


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
                h = json.load(open(os.path.join(ROOT, 'assets/content/hadith', st['hadith'] + '.json')))
                out.append(f'> **{h["collection"]} {h["number"]}** (الراوي: {h["narrator"]}): {h["matn"]}')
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
    main(sys.argv[1])
