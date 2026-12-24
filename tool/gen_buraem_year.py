#!/usr/bin/env python3
"""يولّد منهج سنة البراعم: 70 حصة × درسان، وكتالوج مقاطع الصوت.

التشغيل من جذر المستودع: python3 tool/gen_buraem_year.py
- الدروس: assets/content/lessons/by_sNNN_q.json (القرآن) و by_sNNN_t.json (محور اليوم)
- الحصص: assets/content/sessions/buraem.json
- كتالوج الصوت: tool/buraem_year_clips.json و docs/audio/buraem-year-scripts.md
الصوت يُربط بالخطوة فقط إن وُجد ملفه، فيُعاد التشغيل بعد توليد مقاطع جديدة.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LESSONS = os.path.join(ROOT, 'assets/content/lessons')
AUDIO_DIR = 'assets/audio/by'
LIC = ("مولَّد بـ ElevenLabs (صوت «Abu Hassan»، الخطة المجانية) — "
       "التطبيق مجاني بلا إعلانات (استخدام غير تجاري)، والصوت منسوب لـElevenLabs في قسم الوالدين. يلزم ترقية الخطة قبل أي ميزة مدفوعة.")
REVIEWED = "مبني على نصوص البراعم التي روجعت شرعيًا (28 نوفمبر 2026)؛ أسئلة اللعبة وجمل الربط وافق عليها المراجع الشرعي (ورقة المراجعة 2، 29 نوفمبر 2026)."

clips = {}  # key -> (path, text)

def clip(key, text, path=None):
    clips[key] = (path or f'{AUDIO_DIR}/{key}.mp3', text)
    return key

def audio_of(key):
    path = clips[key][0]
    return path if os.path.exists(os.path.join(ROOT, path)) else None

# ---------- الحروف ----------
# (الحرف، الصوت، الكلمة مشكولة، الإيموجي، مقطع موجود إن وُجد)
LETTERS = {
 'م': ('مَ', 'مَوْزٌ', '🍌', 'assets/audio/t_letters_01.mp3'),
 'ب': ('بَ', 'بَطَّةٌ', '🦆', 'assets/audio/t_letters_02.mp3'),
 'د': ('دَ', 'دُبٌّ', '🐻', 'assets/audio/t_letters_03.mp3'),
 'ت': ('تَ', 'تُفَّاحٌ', '🍎', 'assets/audio/t_letters_04.mp3'),
 'ن': ('نَ', 'نَحْلَةٌ', '🐝', 'assets/audio/t_letters_05.mp3'),
 'ف': ('فَ', 'فَرَاشَةٌ', '🦋', 'assets/audio/t_letters_06.mp3'),
 'س': ('سَ', 'سَمَكَةٌ', '🐟', 'assets/audio/t_letters_07.mp3'),
 'ل': ('لَ', 'لَيْمُونٌ', '🍋', 'assets/audio/t_letters_08.mp3'),
 'ر': ('رَ', 'رِيشَةٌ', '🪶', None), 'ك': ('كَ', 'كُرَةٌ', '⚽', None),
 'هـ': ('هَ', 'هَدِيَّةٌ', '🎁', None), 'و': ('وَ', 'وَرْدَةٌ', '🌹', None),
 'ي': ('يَ', 'يَدٌ', '✋', None), 'ج': ('جَ', 'جَمَلٌ', '🐪', None),
 'ش': ('شَ', 'شَمْسٌ', '☀️', None), 'ز': ('زَ', 'زَرَافَةٌ', '🦒', None),
 'أ': ('أَ', 'أَرْنَبٌ', '🐇', None), 'ح': ('حَ', 'حِصَانٌ', '🐎', None),
 'خ': ('خَ', 'خَرُوفٌ', '🐑', None), 'ذ': ('ذَ', 'ذُرَةٌ', '🌽', None),
 'ص': ('صَ', 'صَارُوخٌ', '🚀', None), 'ض': ('ضَ', 'ضِفْدَعٌ', '🐸', None),
 'ط': ('طَ', 'طَائِرَةٌ', '✈️', None), 'ظ': ('ظَ', 'ظَرْفٌ', '✉️', None),
 'ع': ('عَ', 'عِنَبٌ', '🍇', None), 'غ': ('غَ', 'غَيْمَةٌ', '☁️', None),
 'ق': ('قَ', 'قَمَرٌ', '🌙', None), 'ث': ('ثَ', 'ثَعْلَبٌ', '🦊', None),
}
LETTER_KEYS = list(LETTERS)
for i, (l, (snd, word, emo, existing)) in enumerate(LETTERS.items()):
    clip(f'letter_{i:02d}', f'{word}... {snd}، {snd}، {snd}. {word}!', existing)
    clip(f'letterq_{i:02d}', f'أَيُّ صُورَةٍ تَبْدَأُ بِصَوْتِ {snd}؟ {snd}، {snd}.')

def letter_question(l, salt):
    i = LETTER_KEYS.index(l)
    emo = LETTERS[l][2]
    # مشتّتان من حروف بعيدة في الترتيب، ثابتان لكل (حرف، ملح).
    d1 = LETTERS[LETTER_KEYS[(i + 9 + salt) % 28]][2]
    d2 = LETTERS[LETTER_KEYS[(i + 17 + 2 * salt) % 28]][2]
    opts = [d1, d2]
    pos = (i + salt) % 3
    opts.insert(pos, emo)
    step = {'type': 'choose', 'question': f'أيّ صورة تبدأ بصوت {LETTERS[l][0]}؟',
            'options': opts, 'answer': pos}
    a = audio_of(f'letterq_{i:02d}')
    if a: step['audio'] = a
    return step

# ---------- المحاور ----------
UP, DOWN = '👍', '👎'
# key: (عنوان، أيقونة، مقطع السماع (مفتاح كتالوج)، نوع المصدر، ملاحظة، أسئلة [(نص مشكول، خيارات، إجابة)])
TOPICS = {}
def topic(key, title, icon, listen_key, source, note, qs):
    TOPICS[key] = dict(title=title, icon=icon, listen=listen_key, source=source, note=note, qs=[])
    for j, (text, opts, ans) in enumerate(qs):
        k = clip(f'q_{key}_{j}', text)
        TOPICS[key]['qs'].append((k, text, opts, ans))

def ex(key, path, text):  # مقطع موجود
    return clip(key, text, path)

ex('greet', 'assets/audio/t_adab_greet.mp3', 'السلامُ عليكم. نُسلّمُ على مَن نعرفُ ومَن لا نعرف.')
ex('thanks', 'assets/audio/t_akhlaq_thanks.mp3', 'إذا أعطاني أحدٌ شيئًا أقول: شكرًا.')
ex('khalaq', 'assets/audio/t_know_1.mp3', 'اللهُ خلقني، وخلقَ الشمسَ والقمرَ والشجر.')
ex('food', 'assets/audio/t_adab_food.mp3', 'قبلَ الأكل نقول: بسمِ الله، ونأكلُ باليمين، ومما يلينا.')
ex('after_meal', 'assets/audio/t_adab_after_meal.mp3', 'بعدَ الأكل نقول: الحمدُ لله.')
ex('share', 'assets/audio/t_akhlaq_share.mp3', 'ألعبُ مع أصحابي، ونتشاركُ الألعاب.')
ex('wahid', 'assets/audio/t_know_2.mp3', 'اللهُ واحدٌ أحد.')
ex('sleep', 'assets/audio/t_adab_sleep.mp3', 'قبلَ النوم نقول: باسمِكَ اللهمَّ أموتُ وأحيا.')
ex('tidy', 'assets/audio/t_akhlaq_tidy.mp3', 'بعدَ اللعب أرتّبُ ألعابي في مكانها.')
ex('takbir', 'assets/audio/t_salah_1.mp3', 'نرفعُ أيديَنا ونقول: اللهُ أكبر.')
ex('ruku', 'assets/audio/t_salah_2.mp3', 'نركعُ ونقول: سُبحانَ ربّيَ العظيم.')
ex('sujud', 'assets/audio/t_salah_3.mp3', 'نسجدُ ونقول: سُبحانَ ربّيَ الأعلى.')
ex('kind_word', 'assets/audio/t_akhlaq_kind_word.mp3', 'أقولُ كلامًا طيبًا: من فضلك، وشكرًا.')
ex('sneeze', 'assets/audio/t_adab_sneeze.mp3', 'إذا عطسنا نقول: الحمدُ لله. ويقولُ لنا أخونا: يرحمُكَ الله. فنقول: يهديكمُ اللهُ ويُصلحُ بالَكم.')
ex('nabi', 'assets/audio/t_know_3.mp3', 'نبيُّنا محمدٌ، صلّى اللهُ عليه وسلّم، رسولُ الله.')
clip('wake', 'إِذَا اسْتَيْقَظْنَا نَقُولُ: الحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا، وَإِلَيْهِ النُّشُورُ.')
clip('salah_all', 'نُصَلِّي: نَقُولُ اللَّهُ أَكْبَرُ، ثُمَّ نَرْكَعُ، ثُمَّ نَسْجُدُ.')
clip('mercy', 'نَرْحَمُ الحَيَوَانَاتِ: نُطْعِمُهَا، وَلَا نُؤْذِيهَا.')
clip('respect', 'نَحْتَرِمُ الكَبِيرَ: نُسَلِّمُ عَلَيْهِ، وَنُسَاعِدُهُ.')

H = 'sahih_sunnah'; E = 'educational'; Q = 'quran'
topic('greet', 'إلقاء السلام', '👋', 'greet', H, 'صحيح البخاري 6236.', [
  ('نَقُولُ لِأَصْحَابِنَا: السَّلَامُ عَلَيْكُمْ؟', [UP, DOWN], 0),
  ('نَدْخُلُ البَيْتَ وَلَا نُسَلِّمُ؟', [UP, DOWN], 1)])
topic('thanks', 'الشكر', '🙏', 'thanks', E, 'محتوى تربوي عام.', [
  ('أَعْطَتْكَ أُمُّكَ هَدِيَّةً، تَقُولُ: شُكْرًا؟', [UP, DOWN], 0),
  ('نَأْخُذُ الهَدِيَّةَ وَلَا نَقُولُ شَيْئًا؟', [UP, DOWN], 1)])
topic('khalaq', 'الله خلقني', '🌍', 'khalaq', Q, 'مبني على سورة الزمر 62 «الله خالق كل شيء».', [
  ('اللَّهُ خَلَقَ الشَّمْسَ. أَيْنَ الشَّمْسُ؟', ['🚗', '☀️', '⚽'], 1),
  ('اللَّهُ خَلَقَ الشَّجَرَ. أَيْنَ الشَّجَرَةُ؟', ['🌳', '🏠', '✏️'], 0)])
topic('food', 'قبل الأكل', '🍽️', 'food', H, 'صحيح البخاري 5376.', [
  ('نَأْكُلُ بِاليَدِ اليُمْنَى؟', [UP, DOWN], 0),
  ('نَأْكُلُ وَلَا نَقُولُ: بِسْمِ اللَّهِ؟', [UP, DOWN], 1)])
topic('after_meal', 'بعد الأكل', '🤲', 'after_meal', H, 'صحيح البخاري 5458.', [
  ('بَعْدَ الأَكْلِ نَقُولُ: الحَمْدُ لِلَّهِ؟', [UP, DOWN], 0),
  ('نَقُومُ مِنَ الأَكْلِ وَلَا نَحْمَدُ اللَّهَ؟', [UP, DOWN], 1)])
topic('share', 'مشاركة اللعب', '🧸', 'share', E, 'محتوى تربوي عام.', [
  ('نَلْعَبُ مَعَ أَصْحَابِنَا وَنَتَشَارَكُ الأَلْعَابَ؟', [UP, DOWN], 0),
  ('آخُذُ كُلَّ الأَلْعَابِ لِنَفْسِي؟', [UP, DOWN], 1)])
topic('wahid', 'الله واحد', '☝️', 'wahid', Q, 'مبني على سورة الإخلاص 1 «قل هو الله أحد».', [
  ('اللَّهُ وَاحِدٌ. المِسْ إِصْبَعًا وَاحِدًا.', ['✌️', '☝️', '🖐️'], 1)])
topic('sleep', 'قبل النوم', '😴', 'sleep', H, 'صحيح البخاري 6324.', [
  ('مَتَى نَقُولُ: بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا؟', ['🍽️', '⚽', '🛏️'], 2),
  ('قَبْلَ النَّوْمِ نَقُولُ: بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا؟', [UP, DOWN], 0)])
topic('wake', 'إذا استيقظنا', '🌅', 'wake', H, 'صحيح البخاري 6324.', [
  ('مَتَى نَقُولُ: الحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا؟', ['🌅', '🍽️', '🛏️'], 0)])
topic('tidy', 'ترتيب ألعابي', '🧺', 'tidy', E, 'محتوى تربوي عام.', [
  ('بَعْدَ اللَّعِبِ نُرَتِّبُ أَلْعَابَنَا؟', [UP, DOWN], 0),
  ('نَتْرُكُ الأَلْعَابَ عَلَى الأَرْضِ؟', [UP, DOWN], 1)])
topic('takbir', 'الله أكبر', '🙌', 'takbir', H, 'صحيح البخاري 789.', [
  ('أَيْنَ: اللَّهُ أَكْبَرُ؟', ['🙌', '🙇', '🧎'], 0)])
topic('ruku', 'الركوع', '🙇', 'ruku', H, 'صحيح مسلم 772.', [
  ('أَيْنَ الرُّكُوعُ؟', ['🧎', '🙇', '🙌'], 1)])
topic('sujud', 'السجود', '🧎', 'sujud', H, 'صحيح مسلم 772.', [
  ('أَيْنَ السُّجُودُ؟', ['🙌', '🙇', '🧎'], 2)])
topic('salah_all', 'نصلّي معًا', '🕌', 'salah_all', H, 'صحيح البخاري 789 وصحيح مسلم 772.', [])
topic('kind_word', 'الكلمة الطيبة', '💬', 'kind_word', E, 'محتوى تربوي عام.', [
  ('نَقُولُ: مِنْ فَضْلِكَ، وَشُكْرًا؟', [UP, DOWN], 0),
  ('نَصْرُخُ عَلَى أَصْحَابِنَا؟', [UP, DOWN], 1)])
topic('sneeze', 'بعد العطاس', '🤧', 'sneeze', H, 'صحيح البخاري 6224.', [
  ('إِذَا عَطَسْنَا نَقُولُ: الحَمْدُ لِلَّهِ؟', [UP, DOWN], 0),
  ('مَتَى نَقُولُ: يَرْحَمُكَ اللَّهُ؟', ['🛏️', '🤧', '🍽️'], 1)])
topic('mercy', 'الرحمة بالحيوان', '🐱', 'mercy', E, 'محتوى تربوي عام.', [
  ('نُطْعِمُ القِطَّةَ الجَائِعَةَ؟', [UP, DOWN], 0),
  ('نَضْرِبُ العُصْفُورَ؟', [UP, DOWN], 1)])
topic('respect', 'احترام الكبير', '🤝', 'respect', E, 'محتوى تربوي عام.', [
  ('جَدَّتِي تَحْمِلُ حَقِيبَةً ثَقِيلَةً، أُسَاعِدُهَا؟', [UP, DOWN], 0),
  ('أُقَاطِعُ جَدِّي وَهُوَ يَتَكَلَّمُ؟', [UP, DOWN], 1)])
topic('nabi', 'نبيّنا محمد ﷺ', '🌙', 'nabi', Q, 'مبني على سورة الفتح 29 «محمد رسول الله».', [
  ('نُحِبُّ نَبِيَّنَا مُحَمَّدًا، صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ؟', [UP, DOWN], 0)])

def topic_questions(key):
    out = []
    for k, text, opts, ans in TOPICS[key]['qs']:
        s = {'type': 'choose', 'question': text, 'options': opts, 'answer': ans}
        a = audio_of(k)
        if a: s['audio'] = a
        out.append(s)
    return out

POSTURES = ['takbir', 'ruku', 'sujud']

def listen(key, prompt=None):
    s = {'type': 'listen'}
    if prompt: s['prompt'] = prompt
    a = audio_of(key)
    if a: s['audio'] = a
    return s

# ---------- القرآن ----------
# الأقصر أولًا (الكوثر والعصر والنصر ثلاث آيات)، والفاتحة (سبع آيات) آخرًا وقد سمعها الطفل في الصلاة طوال السنة.
SURAHS = [(112, 'الإخلاص', 'الإِخْلَاصِ'), (108, 'الكوثر', 'الكَوْثَرِ'), (103, 'العصر', 'العَصْرِ'),
          (110, 'النصر', 'النَّصْرِ'), (113, 'الفلق', 'الفَلَقِ'), (114, 'الناس', 'النَّاسِ'),
          (1, 'الفاتحة', 'الفَاتِحَةِ')]
for n, _, voc in SURAHS:
    clip(f'surah_listen_{n}', f'هَيَّا نَسْمَعُ سُورَةَ {voc}.')
    clip(f'surah_repeat_{n}', f'هَيَّا نُرَدِّدُ سُورَةَ {voc}.')

UNIT_TITLES = ['أنا وربي', 'طعامي', 'يومي ونومي', 'صلاتي', 'أخلاقي', 'نبيي', 'مراجعة السنة']

# المستوى الثاني (3–4 سنوات): عشرة أصوات فقط، كل صوت يُقدَّم ثم يُراجَع، ثم مراجعة تراكمية.
UNITS = [
 (['م', 'ب'], ['greet', 'thanks', 'khalaq', ('mix', ['greet', 'thanks', 'khalaq'])]),
 (['د', 'ت'], ['food', 'after_meal', 'wahid', 'share']),
 (['ن', 'ف'], ['sleep', 'wake', ('mix', ['khalaq', 'wahid']), 'tidy']),
 (['س', 'ل'], ['takbir', 'ruku', 'sujud', 'salah_all']),
 (['ر', 'ك'], ['kind_word', 'sneeze', ('mix', ['wahid', 'nabi']), 'mercy']),
 (['م', 'ب', 'د', 'ت', 'ن'], ['respect', ('mix', ['greet', 'thanks']), 'nabi', ('mix', ['food', 'sleep', 'sneeze'])]),
 (['ف', 'س', 'ل', 'ر', 'ك'], [('mix', ['food', 'after_meal', 'sleep', 'sneeze']),
                             ('mix', ['khalaq', 'wahid', 'nabi']),
                             ('mix', POSTURES),
                             ('mix', ['thanks', 'share', 'tidy', 'kind_word'])]),
]

# المستوى الأول (2–3 سنوات): بلا تعليم حروف. سماع وتقليد: كلمة مألوفة وصوتها الأول،
# ومحور اليوم بسؤال واحد فقط، مع تكرار المحاور (التكرار أنفع لهذا السن).
SMALL_UNITS = [
 (['م', 'ب', 'د'], ['greet', 'thanks', 'khalaq', 'wahid']),
 (['ت', 'س', 'ع'], ['food', 'after_meal', 'share', 'thanks']),
 (['ق', 'ش', 'ي'], ['sleep', 'wake', 'tidy', 'khalaq']),
 (['ك', 'ن', 'ف'], ['takbir', 'ruku', 'sujud', 'salah_all']),
 (['أ', 'ح', 'خ'], ['kind_word', 'sneeze', 'mercy', 'share']),
 (['ج', 'ز', 'ض'], ['nabi', 'respect', 'greet', 'kind_word']),
 (['م', 'ب', 'ت'], ['food', 'sleep', 'salah_all', 'mercy']),
]

def lesson(id_, title, icon, source, note, steps):
    d = {'id': id_, 'title': title, 'icon': icon, 'section': 'course', 'band': 'buraem',
         'source_type': source, 'source_note': note, 'content_verified': True,  # وافق المراجع الشرعي (ورقة المراجعة 2، 29 نوفمبر 2026)
         'steps': steps + [{'type': 'reward', 'stars': 2}]}
    if any('audio' in s for s in steps):
        d['audio_license'] = LIC
    return d

QURAN_NOTE = ('النص من مشروع تنزيل عبر AlQuran Cloud، والتلاوة للشيخ محمد أيوب (مجمع الملك فهد) أونلاين. '
              'ترخيص التلاوة مؤكَّد بقرار صاحب المشروع (27 نوفمبر 2026). جملة التحية وافق عليها المراجع الشرعي (ورقة المراجعة 2، 29 نوفمبر 2026).')

def quran_lesson(sid, unit_i, k, small=False):
    n, name, _ = SURAHS[unit_i]
    if small:
        # سماع بلا ضغط حفظ: مرة، ثم مرتان في الحصص الزوجية.
        steps = [listen(f'surah_listen_{n}', '📖'),
                 {'type': 'surah', 'surah': n, 'repeat_each': 1 if k % 2 else 2}]
    else:
        full = k >= 8
        first = k == 1 or full
        steps = [listen(f'surah_listen_{n}' if first else f'surah_repeat_{n}', '📖'),
                 {'type': 'surah', 'surah': n, 'repeat_each': 1 if first else 3}]
        if k == 9:
            steps.append({'type': 'surah', 'surah': n, 'repeat_each': 3})
    if k == 10 and unit_i > 0:
        pn = SURAHS[unit_i - 1][0]
        steps += [listen(f'surah_listen_{pn}', '📖'), {'type': 'surah', 'surah': pn, 'repeat_each': 1}]
    return lesson(f'{sid}_q', f'سورة {name}', '📖', 'quran', QURAN_NOTE, steps)

def _plain(word):
    return ''.join(ch for ch in word if not ('\u064b' <= ch <= '\u0652'))

def sound_play(sid, l):
    """المستوى الأول: يسمع الكلمة وصوتها الأول ويردّدها، بلا سؤال."""
    idx = LETTER_KEYS.index(l)
    snd, word, emo, _ = LETTERS[l]
    steps = [listen(f'letter_{idx:02d}', emo), {'type': 'repeat', 'times': 2, 'prompt': emo}]
    return lesson(f'{sid}_t', f'أسمع: {_plain(word)}', emo, 'educational',
                  'لعب بالأصوات: كلمة مألوفة وصوتها الأول، بلا تعليم حروف.', steps)

def letter_lesson(sid, l, prev):
    idx = LETTER_KEYS.index(l)
    emo = LETTERS[l][2]
    steps = [listen(f'letter_{idx:02d}', emo), {'type': 'repeat', 'times': 3, 'prompt': emo},
             letter_question(l, 0), letter_question(prev, 1), letter_question(l, 2)]
    return lesson(f'{sid}_t', f'صوت {l}', emo, 'educational', 'محتوى لغوي: صوت الحرف وكلمة تبدأ به.', steps)

def letter_review(sid, title, letters):
    steps = [letter_question(l, j % 3) for j, l in enumerate(letters)]
    return lesson(f'{sid}_t', title, '🔤', 'educational', 'مراجعة أصوات سبق تعلّمها.', steps)

def topic_only(sid, key, max_q=None):
    T = TOPICS[key]
    qs = topic_questions(key)
    if key == 'salah_all':
        qs = [q for p in POSTURES for q in topic_questions(p)]
    if max_q is not None:
        qs = qs[:max_q]
    steps = [listen(T['listen'], T['icon']), {'type': 'repeat', 'times': 3 if max_q is None else 2, 'prompt': T['icon']}] + qs
    return lesson(f'{sid}_t', T['title'], T['icon'], T['source'], f"{T['note']} {REVIEWED}", steps)

def mix_lesson(sid, keys):
    steps = []
    for key in keys:
        steps += (topic_questions(key)[:1] if key not in POSTURES else topic_questions(key))
    if keys == POSTURES:
        steps = [listen('salah_all', '🕌')] + steps
    srcs = {TOPICS[x]['source'] for x in keys}
    src = 'sahih_sunnah' if 'sahih_sunnah' in srcs else ('quran' if 'quran' in srcs else 'educational')
    return lesson(f'{sid}_t', 'مراجعة', '🔁', src, REVIEWED, steps)

def celebrate(sid, unit_i, keys, letters=None):
    steps = []
    if letters:
        steps += [letter_question(letters[0], 1), letter_question(letters[-1], 2)]
    for key in keys:
        steps += topic_questions(key)[:1]
    return lesson(f'{sid}_t', f'احتفال وحدة «{UNIT_TITLES[unit_i]}»', '🎉', 'educational', REVIEWED, steps)

def _key(t):
    return t if isinstance(t, str) else t[1][0]

def topic_lesson(sid, unit_i, k, letters, topics):
    """المستوى الثاني (3–4)."""
    if unit_i < 5:
        a, b = letters
        before = UNITS[unit_i - 1][0][-1] if unit_i > 0 else a
        if k == 1: return letter_lesson(sid, a, before)
        if k == 3: return letter_lesson(sid, b, a)
        if k == 5: return letter_review(sid, f'مراجعة صوت {a}', [a, before, a])
        if k == 7: return letter_review(sid, f'مراجعة صوت {b}', [b, a, b])
        if k == 9:
            seen = [l for u in UNITS[:unit_i + 1] for l in u[0]]
            return letter_review(sid, 'مراجعة الحروف', list(dict.fromkeys(seen[-4:])))
    else:
        if k in (1, 3, 5, 7):
            j = (k - 1) // 2
            pick = [letters[(j + x) % len(letters)] for x in range(3)]
            return letter_review(sid, 'مراجعة الحروف', pick)
        if k == 9:
            return letter_review(sid, 'مراجعة الحروف', letters)
    if k == 10:
        return celebrate(sid, unit_i, [_key(topics[0]), _key(topics[2])], letters)
    t = topics[(k - 2) // 2]
    return mix_lesson(sid, t[1]) if isinstance(t, tuple) else topic_only(sid, t)

SMALL_PATTERN = {1: ('t', 0), 2: ('s', 0), 3: ('t', 1), 4: ('t', 2), 5: ('s', 1),
                 6: ('t', 3), 7: ('t', 0), 8: ('s', 2), 9: ('t', 2)}

def small_topic_lesson(sid, unit_i, k, words, topics):
    """المستوى الأول (2–3)."""
    if k == 10:
        return celebrate(sid, unit_i, [topics[0], topics[1]])
    kind, j = SMALL_PATTERN[k]
    return sound_play(sid, words[j]) if kind == 's' else topic_only(sid, topics[j], max_q=1)

def build(prefix, units, small, out_name):
    sessions = []
    n = 0
    for ui, (letters, topics) in enumerate(units):
        for k in range(1, 11):
            n += 1
            sid = f'{prefix}_s{n:03d}'
            a = quran_lesson(sid, ui, k, small=small)
            b = (small_topic_lesson if small else topic_lesson)(sid, ui, k, letters, topics)
            for d in (a, b):
                with open(os.path.join(LESSONS, d['id'] + '.json'), 'w') as f:
                    f.write(json.dumps(d, ensure_ascii=False, indent=2) + '\n')
            sessions.append({'n': n, 'unit': ui + 1, 'unit_title': UNIT_TITLES[ui], 'lessons': [a['id'], b['id']]})
    with open(os.path.join(ROOT, f'assets/content/sessions/{out_name}.json'), 'w') as f:
        f.write(json.dumps({'band': 'buraem', 'sessions': sessions}, ensure_ascii=False, indent=1) + '\n')
    return sessions

def main():
    sessions = build('by', UNITS, False, 'buraem')
    small = build('bs', SMALL_UNITS, True, 'buraem_small')
    cat = {k: {'path': p, 'text': t, 'exists': os.path.exists(os.path.join(ROOT, p))} for k, (p, t) in clips.items()}
    with open(os.path.join(ROOT, 'tool/buraem_year_clips.json'), 'w') as f:
        f.write(json.dumps(cat, ensure_ascii=False, indent=1) + '\n')
    missing = [(k, v) for k, v in cat.items() if not v['exists']]
    md = ['# مقاطع صوت منهج سنة البراعم', '',
          f'> مولَّد آليًا من tool/gen_buraem_year.py. المقاطع: {len(cat)}، الموجود منها: {len(cat) - len(missing)}، الناقص: {len(missing)} (≈ {sum(len(v["text"]) for _, v in missing)} حرفًا).', '',
          '| المفتاح | الملف | النص | موجود؟ |', '|---|---|---|---|']
    for k, v in cat.items():
        md.append(f"| `{k}` | `{v['path']}` | {v['text']} | {'✅' if v['exists'] else '—'} |")
    with open(os.path.join(ROOT, 'docs/audio/buraem-year-scripts.md'), 'w') as f:
        f.write('\n'.join(md) + '\n')
    print(f'{len(sessions)}+{len(small)} sessions, {2*(len(sessions)+len(small))} lessons, clips {len(cat)}, missing {len(missing)} '
          f'({sum(len(v["text"]) for _, v in missing)} chars)')

if __name__ == '__main__':
    main()
