"""يبني فهرس الدروس assets/content/lesson_index.json (المعرّف ← القسم والفئة).

التطبيق بيقرا الفهرس ده بدل ما يفتح كل ملفات الدروس عشان يعرف كل قسم فيه إيه،
وده بيفرق جامد على الموبايلات الضعيفة. شغّله بعد أي تعديل في الدروس:
    python3 tool/lesson_index.py
واختبار test/lesson_index_test.dart بيتأكد إنه مطابق للملفات.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
LESSONS = ROOT / 'assets/content/lessons'
OUT = ROOT / 'assets/content/lesson_index.json'


def build():
    rows = []
    for p in sorted(LESSONS.glob('*.json')):
        j = json.loads(p.read_text(encoding='utf-8'))
        rows.append([p.stem, j.get('section'), j['band']])
    return rows


if __name__ == '__main__':
    rows = build()
    OUT.write_text(json.dumps({'lessons': rows}, ensure_ascii=False,
                              separators=(',', ':')) + '\n', encoding='utf-8')
    print(f'{len(rows)} درس في الفهرس')
