import 'package:buraq/data/repositories/lesson_repository.dart';
import 'package:buraq/domain/age_band.dart';
import 'package:buraq/domain/lesson.dart';
import 'package:flutter_test/flutter_test.dart';

Iterable<LessonStep> _chooses(Lesson l) =>
    l.steps.where((s) => s.type == StepType.choose);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final repo = LessonRepository();
  moreContentTests();
  olderAkhlaqTests();

  test(
      'arabic letters: all 28 letters once, each answer word starts with its letter',
      () async {
    final lessons = await repo.bySection('arabic', AgeBand.atfal);
    final letterLessons =
        lessons.where((l) => l.id.startsWith('a_arabic_letters_')).toList();
    expect(letterLessons.length, 7);
    final seen = <String>[];
    for (final l in letterLessons) {
      expect(l.sourceType, 'educational');
      for (final s in _chooses(l)) {
        final letter = s.prompt!.replaceAll('ـ', '');
        seen.add(letter);
        expect(s.optionLabels[s.answer].startsWith(letter), isTrue,
            reason: '${l.id}: ${s.optionLabels[s.answer]} / $letter');
        // المشتتات لا تبدأ بالحرف نفسه
        for (var i = 0; i < s.optionLabels.length; i++) {
          if (i != s.answer) {
            expect(s.optionLabels[i].startsWith(letter), isFalse);
          }
        }
      }
    }
    expect(seen.length, 28);
    expect(seen.toSet().length, 28);
  });

  test('salah: five prayers and the fard rak`ah counts are correct', () async {
    final lessons = await repo.bySection('prayer', AgeBand.atfal);
    // دروس القسم المعتمدة (ورقة المراجعة 7) في المستوى الأول بعد الوضوء.
    expect(lessons.map((l) => l.id), [
      'a_salah_five',
      'a_salah_wudu',
      'ax_adhan',
      'ax_masjid',
      'ax_salah_order',
      'a_salah_rakat',
      'a_salah_takbir',
    ]);
    Lesson byId(String id) => lessons.firstWhere((l) => l.id == id);
    String correct(LessonStep s) => s.options[s.answer];

    final five = _chooses(byId('a_salah_five')).toList();
    expect(correct(five[0]), '5');
    expect(five.skip(1).map(correct), ['الفجر', 'العصر', 'المغرب', 'العشاء']);

    final rakat = _chooses(byId('a_salah_rakat')).map(correct).toList();
    // الفجر، الظهر، العصر، المغرب، العشاء
    expect(rakat, ['2', '4', '4', '3', '4']);
  });

  test('answer positions vary so the child cannot always tap the same spot',
      () async {
    final lessons = [
      ...await repo.bySection('arabic', AgeBand.atfal),
      ...await repo.bySection('prayer', AgeBand.atfal),
    ];
    final positions = lessons.expand(_chooses).map((s) => s.answer).toSet();
    expect(positions.length, greaterThan(1));
  });
}

void moreContentTests() {
  final repo = LessonRepository();

  test(
      'first/last letter questions: the right option is really the first/last letter',
      () async {
    final lessons = (await repo.bySection('arabic', AgeBand.atfal))
        .where((l) => l.id.startsWith('a_arabic_words_'));
    expect(lessons.length, 4);
    for (final l in lessons) {
      for (final s in _chooses(l)) {
        final word = s.prompt!;
        final isFirst = s.question!.contains('الأول');
        final expected = isFirst ? word[0] : word[word.length - 1];
        expect(s.options[s.answer], expected, reason: '${l.id}: $word');
        expect(s.options.toSet().length, s.options.length);
      }
    }
  });

  test('akhlaq for 5-7 is general educational content', () async {
    final lessons = await repo.bySection('akhlaq', AgeBand.atfal);
    _expectGeneralPlusApproved(lessons, general: 5, prefix: 'ax_');
  });

  test('older bands now have Arabic lessons', () async {
    for (final b in [AgeBand.nashia, AgeBand.murahiqun]) {
      final ls = await repo.bySection('arabic', b);
      expect(ls.where((l) => l.level == 1).length, 3, reason: b.name);
      expect(ls.where((l) => l.level == 2).length, 3, reason: b.name);
      expect(ls.where((l) => l.level == 3).length, 3, reason: b.name);
      // «عربيتي المتقدمة»: عشرة دروس (ثلاثة أولى، ثم ثلاثة، ثم أربعة).
      expect(ls.where((l) => l.level == 4).length, 10, reason: b.name);
      // الترتيب: كل مستوى بعد الذي قبله.
      final levels = [for (final l in ls) l.level];
      expect(levels, [...levels]..sort(), reason: b.name);
    }
  });

  test(
      'advanced Arabic (level 4): educational, correct answers, voiced '
      'or waiting for voice', () async {
    // الدروس الأربعة الأخيرة لكل فئة (l4c) نصّ بلا صوت حتى يتجدد رصيد
    // ElevenLabs (12 يناير 2027)، ثم تُنطق كباقي المستوى وتخرج من هنا.
    const waitingForVoice = {
      'n_arabic_l4c_alif',
      'n_arabic_l4c_atf',
      'n_arabic_l4c_muradif',
      'n_arabic_l4c_tanween',
      'm_arabic_l4c_ajlihi',
      'm_arabic_l4c_kinaya',
      'm_arabic_l4c_nida',
      'm_arabic_l4c_tamyiz',
    };
    final want = {
      'n_arabic_l4_ishara': ['هذا', 'هذه', 'هاتان', 'ذلك'],
      'n_arabic_l4_mawsul': ['الذي', 'التي', 'الذين', 'اللذان'],
      'n_arabic_l4_taa': ['مدرسة', 'سيارات', 'تاء مفتوحة', 'هاءً'],
      'm_arabic_l4_idafa': ['الطالبِ', 'مجرور', 'الأسدِ', '«أل» والتنوين'],
      'm_arabic_l4_tashbih': ['الجنديُّ', 'المرآةِ', 'أداة التشبيه', 'الجمال'],
      'm_arabic_l4_khamsa': ['أبو', 'أخو', 'أبا', 'أخي'],
      'n_arabic_l4b_hamza': ['ابن', 'أكل', 'أمّ', 'انطلق'],
      'n_arabic_l4b_nafy': ['لم', 'لن', 'ليس', 'الماضي'],
      'n_arabic_l4b_zarf': ['تحتَ', 'مساءً', 'فوقَ', 'صباحًا'],
      'm_arabic_l4b_istiara': [
        'المشبّه أو المشبّه به',
        'رجلٌ شجاع',
        'إنسانٍ يبتسم',
        'بكت السماءُ',
      ],
      'm_arabic_l4b_taajjub': [
        'الحديقةَ',
        'أوسعَ',
        'الثمرَ',
        'ما أحسنَ السماءَ!'
      ],
      'm_arabic_l4b_majhul': ['فُتِحَ', 'الزجاجُ', 'الدرسُ', 'يُكتَبُ'],
      'n_arabic_l4c_alif': ['رمى', 'دعا', 'مشى', 'علا'],
      'n_arabic_l4c_atf': [
        'جاء الاثنان',
        'بعد وصوله مباشرة',
        'ثمّ',
        'أو',
      ],
      'n_arabic_l4c_muradif': ['معناها واحد', 'القلب', 'الليث', 'المطر'],
      'n_arabic_l4c_tanween': ['تُنطق ولا تُكتب', 'قلمًا', 'شجرةً', 'سماءً'],
      'm_arabic_l4c_ajlihi': ['استعدادًا', 'لماذا؟', 'إكرامًا', 'مفعول لأجله'],
      'm_arabic_l4c_kinaya': [
        'الأمانة',
        'الكرم',
        'شهرته',
        'المعنى الحقيقي أيضًا',
      ],
      'm_arabic_l4c_nida': ['يا', 'خالدُ', 'طالبَ', 'يا أيّها الطالبُ'],
      'm_arabic_l4c_tamyiz': ['قماشًا', 'ماءً', 'طالبًا', 'حال'],
    };
    expect(waitingForVoice.difference(want.keys.toSet()), isEmpty);
    for (final e in want.entries) {
      final l = await repo.byId(e.key);
      expect(l.level, 4, reason: e.key);
      expect(l.section, 'arabic', reason: e.key);
      expect(l.sourceType, 'educational', reason: e.key);
      final qs = _chooses(l).toList();
      expect([for (final s in qs) s.options[s.answer]], e.value, reason: e.key);
      for (final s in qs) {
        expect(s.options.toSet().length, s.options.length, reason: e.key);
        if (waitingForVoice.contains(e.key)) {
          expect(s.audio, isNull, reason: '${e.key}: ${s.question}');
          expect(s.audioMarks, isNull, reason: '${e.key}: ${s.question}');
        } else {
          // السؤال وحده يُنطق (درس قراءة)، والتوقيت يطابق كلماته.
          expect(s.audio, isNotNull, reason: '${e.key}: ${s.question}');
          expect(s.audioMarks?.length, s.leadWords,
              reason: '${e.key}: ${s.question}');
        }
        // سطر القاعدة بعد الإجابة: قصير يتسع للوحة الرد على الهاتف.
        expect(s.tip, isNotNull, reason: '${e.key}: ${s.question}');
        expect(s.tip!.length, lessThanOrEqualTo(90), reason: s.tip);
      }
    }
    // الدروس الثلاثة الأولى ثم ما أضيف بعدها (l4b ثم l4c)، فتأتي الاستعارة
    // ثم الكناية بعد التشبيه الذي تُبنى عليه، في القسم وفي «الدرس التالي».
    final m4 = [
      for (final l in await repo.bySection('arabic', AgeBand.murahiqun))
        if (l.level == 4) l.id
    ];
    expect(m4, [
      'm_arabic_l4_idafa',
      'm_arabic_l4_khamsa',
      'm_arabic_l4_tashbih',
      'm_arabic_l4b_istiara',
      'm_arabic_l4b_majhul',
      'm_arabic_l4b_taajjub',
      'm_arabic_l4c_ajlihi',
      'm_arabic_l4c_kinaya',
      'm_arabic_l4c_nida',
      'm_arabic_l4c_tamyiz',
    ]);
    final n4 = [
      for (final l in await repo.bySection('arabic', AgeBand.nashia))
        if (l.level == 4) l.id
    ];
    expect(n4, [
      'n_arabic_l4_ishara',
      'n_arabic_l4_mawsul',
      'n_arabic_l4_taa',
      'n_arabic_l4b_hamza',
      'n_arabic_l4b_nafy',
      'n_arabic_l4b_zarf',
      'n_arabic_l4c_alif',
      'n_arabic_l4c_atf',
      'n_arabic_l4c_muradif',
      'n_arabic_l4c_tanween',
    ]);
  });

  test('atfal Arabic level 3: harakat and word building, correct answers',
      () async {
    final ls = (await repo.bySection('arabic', AgeBand.atfal))
        .where((l) => l.level == 3)
        .toList();
    expect(ls.map((l) => l.id), ['a_arabic_l3_build', 'a_arabic_l3_harakat']);
    final build = ls.first;
    for (final s in _chooses(build)) {
      // الحروف المركّبة (بلا علامة الوصل) تساوي الإجابة الصحيحة.
      final letters = s.question!
          .replaceAll('=', '')
          .split('+')
          .map((p) => p.replaceAll('ـ', '').trim())
          .join();
      expect(s.options[s.answer], letters, reason: s.question);
    }
  });

  test('every Arabic question explains its answer with a 💡 line', () async {
    var n = 0;
    for (final band in [AgeBand.atfal, AgeBand.nashia, AgeBand.murahiqun]) {
      for (final l in await repo.bySection('arabic', band)) {
        for (final s in _chooses(l)) {
          // سطر القاعدة بعد «أحسنت!»: قصير يتسع للوحة الرد، وأقصر للصغار.
          expect(s.tip, isNotNull, reason: '${l.id}: ${s.question}');
          expect(
              s.tip!.length, lessThanOrEqualTo(band == AgeBand.atfal ? 70 : 90),
              reason: s.tip);
          n++;
        }
      }
    }
    // المستويات الأربعة كلها: 56 سؤالًا للأطفال، و80 للناشئة، و79 للمراهقين.
    expect(n, 215);
  });

  test('a 💡 line names the right picture and spells the word', () async {
    final letters = await repo.byId('a_arabic_letters_1');
    expect([
      for (final s in _chooses(letters)) s.tip
    ], [
      '«أرنب» تبدأ بحرف «أ».',
      '«بطة» تبدأ بحرف «ب».',
      '«تفاحة» تبدأ بحرف «ت».',
      '«ثعلب» تبدأ بحرف «ث».',
    ]);
    for (final id in [
      'a_arabic_words_1',
      'a_arabic_words_2',
      'a_arabic_words_3',
      'a_arabic_words_4'
    ]) {
      for (final s in _chooses(await repo.byId(id))) {
        final word = RegExp('«(.+?)»').firstMatch(s.question!)!.group(1)!;
        // حروف الكلمة متفرقة، ثم الحرف المطلوب (الأول أو الأخير).
        expect(s.tip, contains(word.split('').join(' ')), reason: s.question);
        expect(s.tip, endsWith('«${s.options[s.answer]}».'),
            reason: s.question);
      }
    }
  });
}

void olderAkhlaqTests() {
  test('akhlaq for 8-11 and 12-14: general educational scenarios', () async {
    final repo = LessonRepository();
    for (final (band, prefix) in [
      (AgeBand.nashia, 'nx_'),
      (AgeBand.murahiqun, 'mx_'),
    ]) {
      final lessons = await repo.bySection('akhlaq', band);
      _expectGeneralPlusApproved(lessons, general: 4, prefix: prefix);
    }
  });
}

/// دروس الأخلاق العامة (تربوية) بعددها، والباقي دروس القسم اللي وافق عليها
/// المراجع (ورقة المراجعة 7) وكلها من أحاديث صحيحة.
void _expectGeneralPlusApproved(List<Lesson> lessons,
    {required int general, required String prefix}) {
  final educational = lessons.where((l) => l.sourceType == 'educational');
  expect(educational.length, general, reason: prefix);
  for (final l in educational) {
    expect(_chooses(l).length, greaterThanOrEqualTo(3), reason: l.id);
  }
  final others = lessons.where((l) => l.sourceType != 'educational');
  expect(others, isNotEmpty, reason: prefix);
  for (final l in others) {
    expect(l.id, startsWith(prefix));
    expect(l.sourceType, 'sahih_sunnah', reason: l.id);
    expect(l.contentVerified, isTrue, reason: l.id);
  }
}
