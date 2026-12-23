"""يحفظ «التفسير الميسّر» (مجمع الملك فهد) لسور المنهج كما يرسله AlQuran Cloud حرفيًا.

الاستخدام: python3 -I tool/fetch_muyassar.py
- يتحقق أن عدد المعاني يساوي عدد آيات السورة في المصحف (quran-uthmani).
- لا يعدّل النص إلا بإزالة المسافات الزائدة في الطرفين.
"""
import glob
import json
import os
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'content', 'tafsir')
API = 'https://api.alquran.cloud/v1/surah/{n}/editions/quran-uthmani,ar.muyassar'


# خطوات الحفظ تعرض المعاني، وخطوة الآية التي تعرض معناها ("meaning" في دروس
# التدبّر)؛ أما الآية دليلًا أو مثالًا (ayah، أو choose على آية في التجويد والفقه)
# فلا تحتاج تفسير سورتها كلها.
MEMORIZE = ('surah', 'order')


def shows_meaning(st):
    return st.get('type') in MEMORIZE or (st.get('type') == 'ayah' and st.get('meaning') is True)


def curriculum_surahs():
    s = set()
    for f in glob.glob(os.path.join(ROOT, 'assets', 'content', 'lessons', '*.json')):
        with open(f, encoding='utf-8') as fh:
            for st in json.load(fh)['steps']:
                if st.get('surah') and shows_meaning(st):
                    s.add(st['surah'])
    return sorted(s)


def main():
    os.makedirs(OUT, exist_ok=True)
    for n in curriculum_surahs():
        with urllib.request.urlopen(API.format(n=n), timeout=30) as r:
            data = json.load(r)['data']
        quran, tafsir = data
        assert tafsir['edition']['identifier'] == 'ar.muyassar'
        if len(quran['ayahs']) != len(tafsir['ayahs']):
            raise SystemExit(f'سورة {n}: عدد المعاني لا يطابق عدد الآيات')
        meanings = [a['text'].strip() for a in tafsir['ayahs']]
        for i, a in enumerate(tafsir['ayahs']):
            assert a['numberInSurah'] == i + 1
        out = {
            'surah': n,
            'source': 'التفسير الميسّر، مجمع الملك فهد لطباعة المصحف الشريف',
            'url': f'https://api.alquran.cloud/v1/surah/{n}/ar.muyassar',
            'meanings': meanings,
        }
        with open(os.path.join(OUT, f'{n}.json'), 'w', encoding='utf-8') as fh:
            json.dump(out, fh, ensure_ascii=False, indent=1)
            fh.write('\n')
        print(n, len(meanings))


if __name__ == '__main__':
    main()
