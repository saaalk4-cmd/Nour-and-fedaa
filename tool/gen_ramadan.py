#!/usr/bin/env python3
"""دروس رمضان (أذكار الصيام والإفطار وآدابه) لكل فئة: python3 tool/gen_ramadan.py

كل درس مسودة في content/drafts/ramadan/ لحد ما المراجع الشرعي يوافق عليه، وبعدها
معرّفه يتحط في APPROVED فيتكتب في assets/content/lessons/ ويظهر في شاشة رمضان.
الأحاديث من assets/content/hadith (البخاري، متحقق منها من مصدرين مستقلين)،
والأسئلة من نص الحديث نفسه. البراعم مالهمش دروس هنا (شاشتهم من غير كلام).
"""
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DRAFTS = os.path.join(ROOT, 'content/drafts/ramadan')
LESSONS = os.path.join(ROOT, 'assets/content/lessons')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audio_tts import attach  # noqa: E402

# المعرّفات اللي وافق عليها المراجع (مع رقم ورقة المراجعة والتاريخ).
# وافق المراجع الشرعي على الورقة كلها (ورقة المراجعة 6، 9 ديسمبر 2026، بتأكيد صاحب المشروع).
_NOTE = 'روجع شرعيًا ووُوفق عليه (ورقة المراجعة 6، 9 ديسمبر 2026، بتأكيد صاحب المشروع).'
APPROVED = None  # يتملا تحت بعد DRAFT_LIST

def q(question, options, answer, prompt):
    return {'type': 'choose', 'question': question, 'options': options,
            'answer': answer, 'prompt': prompt}

def lesson(id_, title, icon, band, hadiths, questions):
    nums = ' و'.join(h.split('_')[1] for h in hadiths)
    return {
        'id': id_, 'title': title, 'icon': icon, 'section': 'ramadan', 'band': band,
        'source_type': 'sahih_sunnah',
        'source_note': f'صحيح البخاري {nums}؛ نص الحديث من assets/content/hadith '
                       '(مطابق لـ sunnah.com)، والأسئلة من نصه.',
        'content_verified': False,
        'steps': [*({'type': 'hadith', 'hadith': h} for h in hadiths), *questions,
                  {'type': 'reward', 'stars': 3}],
    }

DRAFT_LIST = [
    # الأطفال (5–7)
    lesson('r_a_suhoor', 'السحور', '🌙', 'atfal', ['bukhari_1923'], [
        q('بماذا أمرنا النبي ﷺ في الحديث؟', ['أن نتسحّر', 'أن ننام مبكرًا', 'أن نلعب'], 0, '🌙'),
        q('ماذا في السحور كما في الحديث؟', ['تعب', 'بركة', 'نوم'], 1, '✨'),
    ]),
    lesson('r_a_iftar_time', 'وقت الإفطار', '🌅', 'atfal', ['bukhari_1954'], [
        q('متى يُفطر الصائم كما في الحديث؟', ['إذا طلعت الشمس', 'عند الظهر', 'إذا غربت الشمس'], 2, '🌅'),
        q('ما الذي يُقبل في الحديث؟', ['الليل', 'النهار', 'المطر'], 0, '🌙'),
    ]),
    lesson('r_a_iftar_adab', 'آداب الإفطار', '🍽️', 'atfal', ['bukhari_5376'], [
        q('ماذا قال النبي ﷺ للغلام أولًا؟', ['سمِّ الله', 'اغسل يديك', 'اجلس'], 0, '🤲'),
        q('بأي يد نأكل كما في الحديث؟', ['باليسار', 'باليمين', 'بالملعقة فقط'], 1, '✋'),
        q('من أين نأكل؟', ['مما يلينا', 'من أي مكان', 'من طبق غيرنا'], 0, '🍽️'),
    ]),
    # الناشئة (8–11)
    lesson('r_n_fitr', 'تعجيل الفطر', '🌅', 'nashia', ['bukhari_1957', 'bukhari_1954'], [
        q('يبقى الناس بخير ما داموا…', ['يعجّلون الفطر', 'يؤخّرون الفطر', 'يتركون السحور'], 0, '🌅'),
        q('متى يُفطر الصائم كما في الحديث الثاني؟', ['إذا غربت الشمس', 'بعد العشاء', 'عند العصر'], 0, '🌇'),
        q('من روى حديث «لا يزال الناس بخير»؟', ['أنس بن مالك', 'سهل بن سعد', 'أبو هريرة'], 1, '📜'),
    ]),
    lesson('r_n_farhatan', 'فرحتا الصائم', '😊', 'nashia', ['bukhari_1904'], [
        q('كم فرحة للصائم في الحديث؟', ['فرحة واحدة', 'فرحتان', 'ثلاث فرحات'], 1, '😊'),
        q('متى يفرح الصائم الفرحة الأولى؟', ['إذا أفطر', 'إذا نام', 'إذا تسحّر'], 0, '🌅'),
        q('ماذا يقول الصائم إذا سابّه أحد؟', ['أنا أقوى منك', 'إني امرؤ صائم', 'لا شيء'], 1, '🤐'),
    ]),
    lesson('r_n_suhoor', 'بركة السحور', '🌙', 'nashia', ['bukhari_1923'], [
        q('أكمل: «تسحّروا فإن في السحور…»', ['بركة', 'قوة', 'راحة'], 0, '🌙'),
        q('من روى الحديث؟', ['أنس بن مالك', 'عمر بن الخطاب', 'سهل بن سعد'], 0, '📜'),
    ]),
    # المراهقون (12–14)
    lesson('r_m_junnah', 'الصيام جُنّة', '🛡️', 'murahiqun', ['bukhari_1894'], [
        q('بماذا وصف الحديث الصيام؟', ['جُنّة', 'تعب', 'عادة'], 0, '🛡️'),
        q('ماذا يقول الصائم إن قاتله أحد أو شاتمه؟', ['إني صائم', 'سأردّ عليك', 'لا أسامحك'], 0, '🤐'),
        q('كم مرة يقولها كما في الحديث؟', ['مرة', 'مرتين', 'ثلاثًا'], 1, '✌️'),
    ]),
    lesson('r_m_zur', 'صيام اللسان', '🤐', 'murahiqun', ['bukhari_1903'], [
        q('من لم يدَع ماذا، فليس لله حاجة في أن يدع طعامه وشرابه؟',
          ['قول الزور والعمل به', 'النوم', 'اللعب'], 0, '🤐'),
    ]),
    lesson('r_m_iman', 'إيمانًا واحتسابًا', '🌙', 'murahiqun', ['bukhari_38'], [
        q('أكمل: «من صام رمضان إيمانًا و…»', ['احتسابًا', 'تعبًا', 'عادة'], 0, '🌙'),
        q('ما جزاؤه كما في الحديث؟', ['غُفر له ما تقدّم من ذنبه', 'لا شيء', 'يأكل كثيرًا'], 0, '🤲'),
    ]),
]


APPROVED = {d['id']: _NOTE for d in DRAFT_LIST}


def main():
    os.makedirs(DRAFTS, exist_ok=True)
    for d in DRAFT_LIST:
        draft = os.path.join(DRAFTS, d['id'] + '.json')
        live = os.path.join(LESSONS, d['id'] + '.json')
        if d['id'] in APPROVED:
            d = {**d, 'content_verified': True,
                 'source_note': d['source_note'] + ' ' + APPROVED[d['id']]}
            # صوت الأسئلة المعتمدة (لو اتولّد) في assets/audio/<الفئة>/.
            d['steps'] = [dict(st) for st in d['steps']]
            attach(d, d['band'])
            path, other = live, draft
        else:
            d = {**d, 'source_note': d['source_note'] + ' مسودة بانتظار المراجع الشرعي.'}
            path, other = draft, live
        if os.path.exists(other):
            os.remove(other)
        with open(path, 'w', encoding='utf-8') as f:
            f.write(json.dumps(d, ensure_ascii=False, indent=2) + '\n')
    print(len(DRAFT_LIST), 'دروس رمضان؛', len(APPROVED), 'معتمد')


if __name__ == '__main__':
    main()
