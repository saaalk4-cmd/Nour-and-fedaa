"""يبني فهرس سور الحفظ assets/content/surah_index.json لشاشة «سماء حفظي».

فيه: أسماء الفاتحة وسور جزء عمّ، ولكل درس فيه تلاوة سورة أرقام سوره بترتيبها.
فلا يفتح التطبيق كل ملفات الدروس ليعرف ما الذي تدرّب عليه الطفل. شغّله بعد أي
تعديل في دروس القرآن:
    python3 -I tool/surah_index.py          # يكتب الملف
    python3 -I tool/surah_index.py check    # يفشل إن اختلف عن الدروس
واختبار test/hifz_test.dart يتأكد أنه مطابق للملفات.

أسماء السور لا تُكتب هنا: تؤخذ من عناوين الدروس المعتمدة («سورة العصر»)، وتُقارن
باسم السورة في مصدر المصحف نفسه (AlQuran Cloud، بعد حذف التشكيل).
"""
import collections
import importlib.util
import json
import pathlib
import sys
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parent.parent
LESSONS = ROOT / 'assets/content/lessons'
OUT = ROOT / 'assets/content/surah_index.json'
SURAHS = [1, *range(78, 115)]
PREFIX = 'سورة '


def _source():
    """نص المصحف من tajweed_check (بذاكرته المحلية)، لمقارنة الأسماء."""
    spec = importlib.util.spec_from_file_location(
        'tajweed_check', ROOT / 'tool/tajweed_check.py')
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def plain(name):
    """الاسم بلا تشكيل ولا فرق بين صور الهمزة: للمقارنة فقط لا للعرض."""
    out = ''.join(c for c in unicodedata.normalize('NFD', name)
                  if not unicodedata.combining(c) and c.isalpha() or c == ' ')
    return out.replace('ٱ', 'ا').strip()


def build():
    lessons, titles = {}, collections.defaultdict(collections.Counter)
    for p in sorted(LESSONS.glob('*.json')):
        j = json.loads(p.read_text(encoding='utf-8'))
        found = []
        for s in j['steps']:
            if s['type'] == 'surah' and s['surah'] not in found:
                found.append(s['surah'])
        if not found:
            continue
        lessons[p.stem] = found
        if len(found) == 1 and j['title'].startswith(PREFIX):
            titles[found[0]][j['title'][len(PREFIX):]] += 1
    names = []
    for n in SURAHS:
        if len(titles[n]) != 1:
            sys.exit(f'اسم السورة {n} غير محسوم من عناوين الدروس: {dict(titles[n])}')
        names.append([n, next(iter(titles[n]))])
    extra = {n for v in lessons.values() for n in v} - set(SURAHS)
    if extra:
        sys.exit(f'سور خارج الفاتحة وجزء عمّ في الدروس: {sorted(extra)}')
    return {'surahs': names, 'lessons': lessons}


def check_names(index):
    src = _source()
    for n, name in index['surahs']:
        want = plain(src.surah(n)['name']).removeprefix(plain(PREFIX)).strip()
        if plain(name) != want:
            sys.exit(f'اسم السورة {n}: «{name}» في الدروس و«{want}» في المصدر')


if __name__ == '__main__':
    index = build()
    check_names(index)
    text = json.dumps(index, ensure_ascii=False, separators=(',', ':')) + '\n'
    if sys.argv[1:] == ['check']:
        if not OUT.exists() or OUT.read_text(encoding='utf-8') != text:
            sys.exit('surah_index.json لا يطابق الدروس: شغّل tool/surah_index.py')
    else:
        OUT.write_text(text, encoding='utf-8')
    print(f"{len(index['surahs'])} سورة، {len(index['lessons'])} درس فيه تلاوة")
