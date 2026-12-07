#!/usr/bin/env python3
"""يولّد منهج سنة الأطفال (٥–٧): ٧٠ حصة × درسان.

التشغيل من جذر المستودع: python3 tool/gen_atfal_year.py
- دروس جديدة: assets/content/lessons/ay_*.json
- الحصص: assets/content/sessions/atfal.json (تعيد استخدام دروس الأطفال الموجودة حيث تناسب)
الأسئلة الدينية من نص المصحف أو من الأحاديث الموثّقة في assets/content/hadith فقط.
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audio_tts import attach  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LESSONS = os.path.join(ROOT, 'assets/content/lessons')
FATHA, DAMMA, KASRA, SUKUN, SHADDA = 'َ', 'ُ', 'ِ', 'ْ', 'ّ'
TAN_F, TAN_D, TAN_K = 'ً', 'ٌ', 'ٍ'
LETTERS = list('بتثجحخدذرزسشصضطظعغفقكلمنهوي')
NAME = {FATHA: 'فتحة', DAMMA: 'ضمة', KASRA: 'كسرة', SUKUN: 'سكون', SHADDA: 'شدّة',
        TAN_F: 'تنوين فتح', TAN_D: 'تنوين ضم', TAN_K: 'تنوين كسر'}

def ch(q, opts, ans, prompt=None):
    assert len(set(opts)) == len(opts), opts
    s = {'type': 'choose', 'question': q, 'options': opts, 'answer': ans}
    if prompt: s['prompt'] = prompt
    return s

def place(correct, others, k):
    """يضع الإجابة في موضع يتغير مع k."""
    opts = list(others[:2])
    pos = k % (len(opts) + 1)
    opts.insert(pos, correct)
    return opts, pos

def lesson(id_, title, icon, section, source, note, steps, level=1):
    d = {'id': id_, 'title': title, 'icon': icon, 'section': section, 'band': 'atfal',
         'source_type': source, 'source_note': note, 'content_verified': True,  # وافق المراجع الشرعي (ورقة المراجعة ٢، ٢٩ نوفمبر ٢٠٢٦)
         'steps': steps + [{'type': 'reward', 'stars': 3}]}
    if level != 1: d['level'] = level
    return d

AR_NOTE = 'محتوى تعليمي لغوي. بلا محتوى ديني. يولّده tool/gen_atfal_year.py.'
COURSE = 'course'  # لا يظهر في أقسام التدريب الحر

# ---------- عربيتي: ٢٨ درسًا متدرجًا ----------
def mark_lesson(id_, title, marks, letters, k0):
    """أسئلة: «أيّ حرف عليه X؟» و«ما حركة الحرف…؟»."""
    steps = []
    for j, l in enumerate(letters):
        target = marks[j % len(marks)]
        others = [m for m in marks if m != target] + [m for m in (FATHA, DAMMA, KASRA) if m not in marks]
        others = [m for m in others if m != target]
        opts, pos = place(l + target, [l + m for m in others], k0 + j)
        steps.append(ch(f'أيّ حرف عليه {NAME[target]}؟', opts, pos))
    l = letters[0]; t = marks[-1]
    names = [NAME[m] for m in (marks + [m for m in (FATHA, DAMMA, KASRA) if m not in marks])][:3]
    if NAME[t] not in names: names[-1] = NAME[t]
    opts, pos = place(NAME[t], [n for n in names if n != NAME[t]], k0 + 2)
    steps.append(ch(f'ما العلامة على الحرف «{l + t}»؟', opts, pos, prompt=l + t))
    return lesson(id_, title, '🔤', COURSE, 'educational', AR_NOTE, steps)

def word_lesson(id_, title, items, k0, icon='📖'):
    """items: (سؤال، صحيح، [خطأ، خطأ], prompt?)"""
    steps = []
    for j, it in enumerate(items):
        q, right, wrong = it[0], it[1], it[2]
        opts, pos = place(right, wrong, k0 + j)
        steps.append(ch(q, opts, pos, prompt=it[3] if len(it) > 3 else None))
    return lesson(id_, title, icon, COURSE, 'educational', AR_NOTE, steps)

ARABIC = [
 # الوحدة ١: الحروف والفتحة
 mark_lesson('ay_ar_01', 'الفتحة ١', [FATHA], LETTERS[0:4], 0),
 mark_lesson('ay_ar_02', 'الفتحة ٢', [FATHA], LETTERS[4:8], 1),
 mark_lesson('ay_ar_03', 'الفتحة ٣', [FATHA], LETTERS[8:12], 2),
 word_lesson('ay_ar_04', 'كلمات مفتوحة', [
   ('أيّ كلمة كل حروفها مفتوحة؟', 'كَتَبَ', ['كُتُبٌ', 'كِتَابٌ']),
   ('أيّ كلمة كل حروفها مفتوحة؟', 'ذَهَبَ', ['ذُهِبَ', 'ذِهْنٌ']),
   ('أيّ كلمة كل حروفها مفتوحة؟', 'جَلَسَ', ['جُلُوسٌ', 'جِلْدٌ']),
   ('أيّ كلمة كل حروفها مفتوحة؟', 'فَتَحَ', ['فُتِحَ', 'فِيلٌ'])], 0),
 # الوحدة ٢: الضمة والكسرة
 mark_lesson('ay_ar_05', 'الضمة', [DAMMA], LETTERS[12:16], 1),
 mark_lesson('ay_ar_06', 'الكسرة', [KASRA], LETTERS[16:20], 2),
 mark_lesson('ay_ar_07', 'فتحة وضمة وكسرة', [FATHA, DAMMA, KASRA], LETTERS[20:24], 0),
 mark_lesson('ay_ar_08', 'الحركات الثلاث', [KASRA, FATHA, DAMMA], LETTERS[24:28], 1),
 # الوحدة ٣: السكون والشدة
 mark_lesson('ay_ar_09', 'السكون', [SUKUN], LETTERS[0:4], 2),
 word_lesson('ay_ar_10', 'السكون في الكلمة', [
   ('في أيّ كلمة حرف ساكن؟', 'قَلْبٌ', ['قَمَرٌ', 'قَلَمٌ']),
   ('في أيّ كلمة حرف ساكن؟', 'شَمْسٌ', ['شَجَرٌ', 'سَمَكٌ']),
   ('في أيّ كلمة حرف ساكن؟', 'بَحْرٌ', ['بَقَرٌ', 'جَمَلٌ']),
   ('في أيّ كلمة حرف ساكن؟', 'كَلْبٌ', ['وَلَدٌ', 'بَلَدٌ'])], 1),
 mark_lesson('ay_ar_11', 'الشدة', [SHADDA], LETTERS[4:8], 0),
 word_lesson('ay_ar_12', 'الشدة في الكلمة', [
   ('في أيّ كلمة شدّة؟', 'قِطَّةٌ', ['قَلَمٌ', 'قَمَرٌ']),
   ('في أيّ كلمة شدّة؟', 'بَطَّةٌ', ['بَيْتٌ', 'بَابٌ']),
   ('في أيّ كلمة شدّة؟', 'مُعَلِّمٌ', ['مَلِكٌ', 'مَطَرٌ']),
   ('في أيّ كلمة شدّة؟', 'سُكَّرٌ', ['سَمَكٌ', 'سَفَرٌ'])], 2),
 # الوحدة ٤: التنوين
 mark_lesson('ay_ar_13', 'التنوين ١', [TAN_D, TAN_F, TAN_K], LETTERS[8:9] * 3, 1),
 mark_lesson('ay_ar_14', 'التنوين ٢', [TAN_F, TAN_D, TAN_K], LETTERS[12:13] * 3, 2),
 mark_lesson('ay_ar_15', 'التنوين ٣', [TAN_K, TAN_F, TAN_D], LETTERS[16:17] * 3, 0),
 word_lesson('ay_ar_16', 'التنوين في الكلمة', [
   ('أيّ كلمة آخرها تنوين ضم؟', 'قَمَرٌ', ['قَمَرًا', 'قَمَرٍ']),
   ('أيّ كلمة آخرها تنوين فتح؟', 'بَيْتًا', ['بَيْتٌ', 'بَيْتٍ']),
   ('أيّ كلمة آخرها تنوين كسر؟', 'وَلَدٍ', ['وَلَدٌ', 'وَلَدًا']),
   ('أيّ كلمة آخرها تنوين ضم؟', 'شَجَرٌ', ['شَجَرٍ', 'شَجَرًا'])], 1),
 # الوحدة ٥: المدود
 word_lesson('ay_ar_17', 'المدّ بالألف', [
   ('في أيّ كلمة مدّ بالألف؟', 'بَابٌ', ['قَلَمٌ', 'وَرْدٌ']),
   ('في أيّ كلمة مدّ بالألف؟', 'نَارٌ', ['نَهْرٌ', 'نَمِرٌ']),
   ('في أيّ كلمة مدّ بالألف؟', 'دَارٌ', ['دُبٌّ', 'دَرْسٌ']),
   ('في أيّ كلمة مدّ بالألف؟', 'تَاجٌ', ['تَمْرٌ', 'تِينٌ'])], 2),
 word_lesson('ay_ar_18', 'المدّ بالواو', [
   ('في أيّ كلمة مدّ بالواو؟', 'نُورٌ', ['نَهْرٌ', 'نَارٌ']),
   ('في أيّ كلمة مدّ بالواو؟', 'فُولٌ', ['فِيلٌ', 'فَمٌ']),
   ('في أيّ كلمة مدّ بالواو؟', 'سُوقٌ', ['سَمَكٌ', 'سَيْفٌ']),
   ('في أيّ كلمة مدّ بالواو؟', 'دُودٌ', ['دِيكٌ', 'دَارٌ'])], 0),
 word_lesson('ay_ar_19', 'المدّ بالياء', [
   ('في أيّ كلمة مدّ بالياء؟', 'فِيلٌ', ['فُولٌ', 'فَمٌ']),
   ('في أيّ كلمة مدّ بالياء؟', 'دِيكٌ', ['دُبٌّ', 'دَارٌ']),
   ('في أيّ كلمة مدّ بالياء؟', 'تِينٌ', ['تَمْرٌ', 'تَاجٌ']),
   ('في أيّ كلمة مدّ بالياء؟', 'طِينٌ', ['طَبْلٌ', 'طُولٌ'])], 1),
 word_lesson('ay_ar_20', 'المدود الثلاثة', [
   ('بأيّ حرف المدّ في «بَابٌ»؟', 'الألف', ['الواو', 'الياء']),
   ('بأيّ حرف المدّ في «نُورٌ»؟', 'الواو', ['الألف', 'الياء']),
   ('بأيّ حرف المدّ في «فِيلٌ»؟', 'الياء', ['الواو', 'الألف']),
   ('بأيّ حرف المدّ في «سُوقٌ»؟', 'الواو', ['الياء', 'الألف'])], 2),
 # الوحدة ٦: أل الشمسية والقمرية
 word_lesson('ay_ar_21', 'أل القمرية', [
   ('أيّ كلمة لامها تُنطق (قمرية)؟', 'القَمَرُ', ['الشَّمْسُ', 'النُّورُ']),
   ('أيّ كلمة لامها تُنطق (قمرية)؟', 'الكِتَابُ', ['الدِّيكُ', 'السَّمَكُ']),
   ('أيّ كلمة لامها تُنطق (قمرية)؟', 'البَيْتُ', ['التُّفَّاحُ', 'الزَّيْتُ']),
   ('أيّ كلمة لامها تُنطق (قمرية)؟', 'الفِيلُ', ['الشَّجَرَةُ', 'الرَّجُلُ'])], 0),
 word_lesson('ay_ar_22', 'أل الشمسية', [
   ('أيّ كلمة لامها لا تُنطق (شمسية)؟', 'الشَّمْسُ', ['القَمَرُ', 'البَابُ']),
   ('أيّ كلمة لامها لا تُنطق (شمسية)؟', 'النُّورُ', ['الوَلَدُ', 'الكِتَابُ']),
   ('أيّ كلمة لامها لا تُنطق (شمسية)؟', 'الدِّيكُ', ['الفِيلُ', 'العِنَبُ']),
   ('أيّ كلمة لامها لا تُنطق (شمسية)؟', 'السَّمَكُ', ['الحُوتُ', 'المَاءُ'])], 1),
 word_lesson('ay_ar_23', 'شمسية أم قمرية؟', [
   ('«التُّفَّاحُ»: اللام…', 'شمسية', ['قمرية']),
   ('«الوَلَدُ»: اللام…', 'قمرية', ['شمسية']),
   ('«الزَّيْتُ»: اللام…', 'شمسية', ['قمرية']),
   ('«العِنَبُ»: اللام…', 'قمرية', ['شمسية'])], 0),
 word_lesson('ay_ar_24', 'أقرأ وأختار الصورة', [
   ('اقرأ: قَمَرٌ', '🌙', ['☀️', '🌳']),
   ('اقرأ: شَمْسٌ', '☀️', ['🌙', '🐟']),
   ('اقرأ: سَمَكَةٌ', '🐟', ['🐱', '🌹']),
   ('اقرأ: وَرْدَةٌ', '🌹', ['🌳', '🐟'])], 2),
 # الوحدة ٧: قراءة جمل قصيرة
 word_lesson('ay_ar_25', 'أقرأ الكلمة', [
   ('اقرأ: بَيْتٌ', '🏠', ['🚗', '🌳']),
   ('اقرأ: كِتَابٌ', '📖', ['✏️', '⚽']),
   ('اقرأ: قِطَّةٌ', '🐱', ['🐶', '🐟']),
   ('اقرأ: تُفَّاحَةٌ', '🍎', ['🍌', '🍇'])], 1),
 word_lesson('ay_ar_26', 'أكمل الجملة ١', [
   ('السَّمَكَةُ تَسْبَحُ فِي …', 'المَاءِ', ['الشَّجَرَةِ', 'السَّمَاءِ']),
   ('العُصْفُورُ يَطِيرُ فِي …', 'السَّمَاءِ', ['المَاءِ', 'البَيْتِ']),
   ('نَكْتُبُ بِـ …', 'القَلَمِ', ['الكُرَةِ', 'المِلْعَقَةِ']),
   ('نَأْكُلُ بِاليَدِ …', 'اليُمْنَى', ['اليُسْرَى', 'الكَبِيرَةِ'])], 2),
 word_lesson('ay_ar_27', 'أكمل الجملة ٢', [
   ('الشَّمْسُ تَطْلُعُ فِي …', 'النَّهَارِ', ['اللَّيْلِ', 'البَحْرِ']),
   ('نَنَامُ فِي …', 'اللَّيْلِ', ['السُّوقِ', 'المَاءِ']),
   ('نَشْرَبُ …', 'المَاءَ', ['الكِتَابَ', 'الحَجَرَ']),
   ('القِطَّةُ تَشْرَبُ …', 'الحَلِيبَ', ['الزَّيْتَ', 'الحِبْرَ'])], 0),
 word_lesson('ay_ar_28', 'أقرأ الجملة', [
   ('أيّ جملة تناسب الصورة؟', 'القَمَرُ جَمِيلٌ', ['الوَلَدُ نَائِمٌ', 'البَابُ مَفْتُوحٌ'], '🌙'),
   ('أيّ جملة تناسب الصورة؟', 'الوَلَدُ يَقْرَأُ', ['القِطَّةُ تَأْكُلُ', 'السَّمَكَةُ تَسْبَحُ'], '📖'),
   ('أيّ جملة تناسب الصورة؟', 'السَّمَكَةُ تَسْبَحُ', ['العُصْفُورُ يَطِيرُ', 'الوَلَدُ يَقْرَأُ'], '🐟'),
   ('أيّ جملة تناسب الصورة؟', 'العُصْفُورُ يَطِيرُ', ['السَّمَكَةُ تَسْبَحُ', 'القَمَرُ جَمِيلٌ'], '🐦')], 1),
]


# ---------- حروفي: الحروف الثمانية عشر التي لم تُدرَّس في البراعم ----------
# البراعم (٣–٤) تعلّموا عشرة: م ب د ت ن ف س ل ر ك. هنا الباقي، كل ثلاثة متشابهة معًا
# حتى يميّز الطفل بالنقاط، وكل حرف بصوته مع الفتحة كما في القاعدة النورانية.
from gen_buraem_year import LETTERS as BL, LETTER_KEYS as BL_KEYS, audio_of as b_audio  # noqa: E402
LETTER_GROUPS = [['أ', 'و', 'ي'], ['ج', 'ح', 'خ'], ['ث', 'ذ', 'ز'],
                 ['ش', 'ص', 'ض'], ['ط', 'ظ', 'ع'], ['غ', 'ق', 'هـ']]
LT_NOTE = 'محتوى تعليمي لغوي: صوت الحرف مع الفتحة وكلمة تبدأ به. بلا محتوى ديني. يولّده tool/gen_atfal_year.py.'

def _glyph(l):
    return 'ه' if l == 'هـ' else l

def letters_lesson(id_, title, group, k0):
    steps = []
    for j, l in enumerate(group):
        i = BL_KEYS.index(l)
        snd, word, emo, _ = BL[l]
        lst = {'type': 'listen', 'prompt': f'{_glyph(l)}  {emo}'}
        a = b_audio(f'letter_{i:02d}')
        if a: lst['audio'] = a
        steps.append(lst)
        others = [_glyph(x) for x in group if x != l]
        opts, pos = place(_glyph(l), others, k0 + j)
        steps.append(ch(f'أيّ حرف صوته {snd}؟', opts, pos))
    steps.append({'type': 'trace', 'prompt': _glyph(group[0])})
    l = group[(k0 + 1) % 3]
    word, emo = BL[l][1], BL[l][2]
    opts, pos = place(_glyph(l), [_glyph(x) for x in group if x != l], k0 + 2)
    steps.append(ch(f'بأيّ حرف تبدأ «{word}»؟', opts, pos, prompt=emo))
    return lesson(id_, title, '🔤', COURSE, 'educational', LT_NOTE, steps)

LETTERS_TRACK = [letters_lesson(f'ay_ar_l{n + 1}', 'حروفي: ' + ' '.join(g), g, n)
                 for n, g in enumerate(LETTER_GROUPS)]

# أشكال الحرف في أول الكلمة ووسطها وآخرها (مثل مرحلة «أشكال الحرف» في القاعدة).
TAT = 'ـ'
POS = [('في أول الكلمة', lambda x: x + TAT), ('في وسط الكلمة', lambda x: TAT + x + TAT),
       ('في آخر الكلمة', lambda x: TAT + x)]
FORM_ITEMS = [
 [('ج', 0, ['ح', 'خ']), ('ع', 1, ['غ', 'ف']), ('ه', 0, ['ع', 'م']), ('ي', 2, ['ب', 'ن']), ('ك', 1, ['ل', 'ق'])],
 [('ه', 1, ['ع', 'ف']), ('ع', 2, ['غ', 'ه']), ('ي', 0, ['ت', 'ن']), ('ق', 2, ['ف', 'ن']), ('ص', 1, ['ض', 'ط'])],
]

def forms_lesson(id_, title, items, k0):
    steps = []
    for j, (l, p, wrong) in enumerate(items):
        label, f = POS[p]
        opts, pos = place(f(l), [f(w) for w in wrong], k0 + j)
        steps.append(ch(f'كيف يُكتب «{l}» {label}؟', opts, pos, prompt=l))
    return lesson(id_, title, '✍️', COURSE, 'educational', AR_NOTE, steps)

FORMS_TRACK = [forms_lesson('ay_ar_f1', 'أشكال الحرف ١', FORM_ITEMS[0], 0),
               forms_lesson('ay_ar_f2', 'أشكال الحرف ٢', FORM_ITEMS[1], 1)]

# مسار العربية في المنهج: ٤ دروس لكل وحدة.
ARABIC_TRACK = [
 ['ay_ar_l1', 'ay_ar_l2', 'ay_ar_l3', 'ay_ar_l4'],       # حروفي ١
 ['ay_ar_l5', 'ay_ar_l6', 'ay_ar_f1', 'ay_ar_f2'],       # حروفي ٢ وأشكالها
 ['ay_ar_01', 'ay_ar_05', 'ay_ar_06', 'ay_ar_07'],       # الحركات
 ['ay_ar_09', 'ay_ar_11', 'ay_ar_13', 'ay_ar_16'],       # السكون والشدة والتنوين
 ['ay_ar_17', 'ay_ar_18', 'ay_ar_19', 'ay_ar_20'],       # المدود
 ['ay_ar_21', 'ay_ar_22', 'ay_ar_23', 'ay_ar_24'],       # أل
 ['ay_ar_25', 'ay_ar_26', 'ay_ar_27', 'ay_ar_28'],       # أقرأ
]

# ---------- دروس دينية وأخلاقية جديدة ----------
HNOTE = '؛ النص من مجموعة hadith-api المفتوحة ومطابق لـ sunnah.com، وأسئلة الفهم مأخوذة من نص الحديث نفسه.'
NEW = [
 lesson('ay_salah_qibla', 'القبلة', '🕋', COURSE, 'quran',
   'مبني على سورة البقرة ١٤٤ «فولّ وجهك شطر المسجد الحرام»، والنص القرآني مطابق لمصحف تنزيل عبر AlQuran Cloud. ليست اقتباسًا قرآنيًا.', [
   ch('إلى أين نتّجه في الصلاة؟', ['إلى الكعبة', 'إلى البحر', 'إلى الشمس'], 0, '🕋'),
   ch('الكعبة في المسجد…', ['الأقصى', 'الحرام', 'القريب'], 1, '🕌'),
   ch('ماذا نسمّي الجهة التي نصلّي إليها؟', ['الشارع', 'السوق', 'القبلة'], 2, '🧭')]),
 lesson('ay_salah_jamaa', 'صلاة الجماعة', '👥', COURSE, 'sahih_sunnah', 'صحيح البخاري ٦٤٥' + HNOTE, [
   {'type': 'hadith', 'hadith': 'bukhari_645'},
   ch('أيّهما أفضل: صلاة الجماعة أم صلاة الواحد وحده؟', ['صلاة الجماعة', 'صلاة الواحد', 'لا فرق'], 0, '👥'),
   ch('صلاة الجماعة أفضل بكم درجة؟', ['بعشر', 'بسبع وعشرين', 'بثلاث'], 1, '🔢')]),
 lesson('ay_aqeedah_rahman', 'الرحمن الرحيم', '💗', COURSE, 'quran',
   'من سورة الفاتحة ٣ «الرحمن الرحيم»، والنص القرآني مطابق لمصحف تنزيل. أسئلة بسيطة عن اسمين من أسماء الله في الفاتحة.', [
   ch('في سورة الفاتحة: «الرحمن …»', ['العالمين', 'الرحيم', 'الدين'], 1, '📖'),
   ch('في أيّ سورة نقرأ «الرحمن الرحيم» في كل صلاة؟', ['الفاتحة', 'الكوثر', 'الفيل'], 0, '🕌'),
   ch('«الرحمن» و«الرحيم» من أسماء…', ['الملائكة', 'الأنبياء', 'الله'], 2, '✨')]),
 lesson('ay_adhkar_two_words', 'كلمتان حبيبتان', '⚖️', COURSE, 'sahih_sunnah', 'صحيح البخاري ٦٤٠٦' + HNOTE, [
   {'type': 'hadith', 'hadith': 'bukhari_6406'},
   ch('الكلمتان خفيفتان على…', ['اللسان', 'اليد', 'الرجل'], 0, '👅'),
   ch('وحبيبتان إلى…', ['الناس', 'الرحمن', 'الأصحاب'], 1, '💗'),
   ch('ما الكلمتان؟', ['الله أكبر، الحمد لله', 'بسم الله، السلام عليكم', 'سبحان الله العظيم، سبحان الله وبحمده'], 2, '📿')]),
 lesson('ay_akhlaq_trust', 'الأمانة', '🤝', COURSE, 'educational', 'محتوى تربوي عام لمواقف يومية، بلا نسبة لنبي أو آية أو حديث.', [
   ch('وجدتَ قلم زميلك تحت المقعد. ماذا تفعل؟', ['أعيده إليه', 'آخذه لي', 'أرميه'], 0, '✏️'),
   ch('أعطتك أمك نقودًا لتشتري خبزًا. ماذا تفعل بالباقي؟', ['أشتري به حلوى', 'أعيده إلى أمي', 'أخفيه'], 1, '🍞'),
   ch('استعرتَ لعبة من صديقك. ماذا تفعل؟', ['أكسرها', 'لا أعيدها', 'أحافظ عليها وأعيدها'], 2, '🧸')]),
 lesson('ay_akhlaq_thanks', 'الشكر', '🙏', COURSE, 'educational', 'محتوى تربوي عام لمواقف يومية، بلا نسبة لنبي أو آية أو حديث.', [
   ch('ساعدك أخوك في ترتيب غرفتك. ماذا تقول؟', ['شكرًا', 'اذهب', 'لا شيء'], 0, '🧺'),
   ch('أعطتك جدّتك هدية. ماذا تقول؟', ['لا أريدها', 'شكرًا يا جدّتي', 'أعطني غيرها'], 1, '🎁'),
   ch('صنعت أمك لك الطعام. ماذا تقول؟', ['الطعام سيئ', 'متى نأكل؟', 'شكرًا يا أمي'], 2, '🍲')]),
]

# ---------- القرآن ----------
# الأقصر أولًا: قريش ٤ آيات، الفيل ٥، المسد ٥، الكافرون ٦، الماعون ٧، التكاثر ٨، الهمزة ٩.
# ومع كل سورة مراجعة سورة من البراعم بنفس ترتيبها هناك.
SURAHS = [(106, 'قريش', 112), (105, 'الفيل', 108), (111, 'المسد', 103), (109, 'الكافرون', 110),
          (107, 'الماعون', 113), (102, 'التكاثر', 114), (104, 'الهمزة', 1)]
# سؤال فهم من ألفاظ السورة نفسها
COMPREHEND = {
 109: ('ماذا تقول آخر آية في سورة الكافرون؟', 'لكم دينكم ولي دين', ['لكم بيتكم ولي بيتي', 'لكم مالكم ولي مالي']),
 111: ('من الذي ذُكر اسمه في أول سورة المسد؟', 'أبو لهب', ['فرعون', 'قارون']),
 106: ('ما الرحلتان المذكورتان في سورة قريش؟', 'رحلة الشتاء والصيف', ['رحلة البحر والبر', 'رحلة الليل والنهار']),
 107: ('سورة الماعون تذكر اليتيم و…', 'المسكين', ['التاجر', 'الملك']),
 105: ('عن أصحاب أيّ حيوان تتحدث السورة؟', 'الفيل', ['الجمل', 'الحصان']),
 104: ('ماذا جمع الهمزة اللمزة في السورة؟', 'مالًا', ['أصحابًا', 'كتبًا']),
 102: ('ماذا ألهاكم في أول سورة التكاثر؟', 'التكاثر', ['اللعب', 'النوم']),
}
QNOTE = ('النص من مشروع تنزيل عبر AlQuran Cloud، والتلاوة للشيخ محمد أيوب (مجمع الملك فهد) أونلاين. '
         'ترخيص التلاوة مؤكَّد بقرار صاحب المشروع (٢٧ نوفمبر ٢٠٢٦). سؤال الفهم من ألفاظ السورة نفسها.')

def quran_lesson(sid, ui, k):
    n, name, review = SURAHS[ui]
    steps = []
    if k == 1:
        steps = [{'type': 'surah', 'surah': n, 'repeat_each': 1}]
    elif k <= 7:
        steps = [{'type': 'surah', 'surah': n, 'repeat_each': 3}]
    elif k == 8:
        steps = [{'type': 'surah', 'surah': n, 'repeat_each': 1}, {'type': 'surah', 'surah': review, 'repeat_each': 1}]
    else:
        steps = [{'type': 'surah', 'surah': n, 'repeat_each': 1}]
    if k >= 8:
        q, right, wrong = COMPREHEND[n]
        opts, pos = place(right, wrong, ui)
        steps.append(ch(q, opts, pos, '📖'))
    return lesson(f'{sid}_q', f'سورة {name}', '📖', COURSE, 'quran', QNOTE, steps)

UNITS = [
 # (العنوان، أربعة دروس على قدّ العنوان: الحصص ٢ و٤ و٦ و٨ من الوحدة)
 ('ديني الإسلام', 'a_aqeedah_pillars', 'a_aqeedah_iman', 'a_aqeedah_ihsan', 'a_salah_five'),
 ('ربي ونبيي', 'a_aqeedah_tawhid', 'ay_aqeedah_rahman', 'ay_adhkar_two_words', 'a_akhlaq_mercy'),
 ('طهارتي وصلاتي', 'a_salah_wudu', 'a_akhlaq_clean', 'a_salah_takbir', 'a_salah_rakat'),
 ('أذكار يومي', 'a_adhkar_greet', 'a_adhkar_food', 'a_adhkar_after_meal', 'a_adhkar_sleep'),
 ('أخلاقي', 'a_akhlaq_truth', 'a_akhlaq_respect', 'a_akhlaq_help', 'ay_akhlaq_thanks'),
 ('في المسجد ومع الناس', 'ay_salah_qibla', 'ay_salah_jamaa', 'a_adhkar_sneeze', 'ay_akhlaq_trust'),
 ('مراجعة السنة', 'a_aqeedah_pillars', 'a_salah_wudu', 'a_adhkar_sleep', 'a_akhlaq_truth'),
]

def load(id_):
    p = os.path.join(LESSONS, id_ + '.json')
    if os.path.exists(p):
        return json.load(open(p))
    for d in ARABIC + LETTERS_TRACK + FORMS_TRACK + NEW:
        if d['id'] == id_: return d
    raise KeyError(id_)

def chooses(id_):
    return [s for s in load(id_)['steps'] if s['type'] == 'choose']

def review_lesson(id_, title, icon, source_ids):
    steps = []
    for j, sid in enumerate(source_ids):
        cs = chooses(sid)
        steps.append(cs[(j + 1) % len(cs)])
    srcs = {load(s)['source_type'] for s in source_ids}
    src = 'sahih_sunnah' if 'sahih_sunnah' in srcs else ('quran' if 'quran' in srcs else 'educational')
    note = 'مراجعة: أسئلة مأخوذة كما هي من دروس الوحدة: ' + '، '.join(source_ids) + '.'
    lic = next((load(s).get('audio_license') for s in source_ids if load(s).get('audio_license')), None)
    d = lesson(id_, title, icon, COURSE, src, note, steps)
    if lic and any('audio' in st for st in steps): d['audio_license'] = lic
    return d

def main():
    for d in ARABIC + LETTERS_TRACK + FORMS_TRACK + NEW:
        attach(d, 'atfal')
        with open(os.path.join(LESSONS, d['id'] + '.json'), 'w') as f:
            f.write(json.dumps(d, ensure_ascii=False, indent=2) + '\n')
    sessions, n = [], 0
    for ui, (utitle, salah, aq, dh, ak) in enumerate(UNITS):
        ar = ARABIC_TRACK[ui]
        for k in range(1, 11):
            n += 1
            sid = f'ay_s{n:03d}'
            a = quran_lesson(sid, ui, k)
            attach(a, 'atfal')
            with open(os.path.join(LESSONS, a['id'] + '.json'), 'w') as f:
                f.write(json.dumps(a, ensure_ascii=False, indent=2) + '\n')
            if k in (1, 3, 5, 7):
                b = ar[(k - 1) // 2]
            elif k == 2: b = salah
            elif k == 4: b = aq
            elif k == 6: b = dh
            elif k == 8: b = ak
            else:
                rid = f'{sid}_t'
                src = [salah, aq, dh, ak] + ar[:2] if k == 9 else [ar[2], ar[3], salah, aq]
                d = review_lesson(rid, 'مراجعة الوحدة' if k == 9 else f'احتفال وحدة «{utitle}»',
                                  '🔁' if k == 9 else '🎉', src)
                with open(os.path.join(LESSONS, rid + '.json'), 'w') as f:
                    f.write(json.dumps(d, ensure_ascii=False, indent=2) + '\n')
                b = rid
            sessions.append({'n': n, 'unit': ui + 1, 'unit_title': utitle, 'lessons': [a['id'], b]})
    with open(os.path.join(ROOT, 'assets/content/sessions/atfal.json'), 'w') as f:
        f.write(json.dumps({'band': 'atfal', 'sessions': sessions}, ensure_ascii=False, indent=1) + '\n')
    print(len(sessions), 'sessions;', len({l for s in sessions for l in s['lessons']}), 'distinct lessons')

if __name__ == '__main__':
    main()
