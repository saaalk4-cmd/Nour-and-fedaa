/// عناوين شاشات التطبيق كلها، ليفتحها اختبار واحد.
///
/// `test/system_bars_test.dart` يتأكد أن لكل مسار في `app_router.dart` عنوانًا
/// هنا، فلا تُنسى شاشة جديدة.
library;

/// ما يتغيّر شكله أو محتواه بعمر الطفل.
List<String> screensForAge(int age) => [
      '/home',
      '/session/1',
      '/hifz',
      '/hifz/112',
      '/listen',
      '/achievements',
      for (final id in switch (age) {
        < 5 => ['t_listen', 't_letters', 't_adab', 't_know', 't_salah'],
        < 8 => ['quran', 'prayer', 'aqeedah', 'arabic', 'adhkar', 'akhlaq'],
        _ => ['quran', 'arabic', 'tajweed', 'fiqh', 'tadabbur'],
      })
        '/section/$id',
      // درس من كل نوع خطوات.
      for (final id in switch (age) {
        < 5 => ['t_listen_112', 'bs_s010_t', 'bs_s001_q'],
        < 8 => [
            'a_akhlaq_clean',
            'a_arabic_letters_1',
            'a2_ar_01',
            'a2_ar_05',
            'a2_ar_08',
            'a2_ar_17',
            'a2_s001_q',
            'a2_s002_f',
          ],
        < 12 => ['n2_ar_01', 'n2_ar_04', 'n2_s024_f', 'fq_n_01', 'fq_n_03'],
        _ => ['m2_ar_01', 'm2_ar_02', 'm2_s036_f', 'fq_m_01', 'fq_m_03'],
      })
        '/lesson/$id',
    ];

/// ما لا يتغيّر بعمر الطفل ([child] رقمه).
List<String> screensForAll(int child) => [
      '/',
      '/welcome',
      '/onboarding/account',
      '/onboarding/pin',
      '/onboarding/child',
      '/onboarding/band',
      '/onboarding/level',
      '/onboarding/check',
      '/onboarding/ready',
      '/who',
      '/course',
      '/garden',
      '/coloring',
      '/coloring/mosque',
      '/stories',
      '/story/s_nuh',
      '/occasion/eid_fitr',
      '/ramadan',
      '/recite',
      '/recite/112',
      '/review',
      '/review/quiz/112',
      '/qaida',
      '/qaida/forms',
      '/trace',
      '/trace/0',
      '/memory',
      '/balloons',
      '/words',
      '/sentences',
      '/word-search',
      '/prayers',
      '/goal',
      '/tadabbur',
      '/ask',
      '/adhkar-cards',
      '/parent',
      '/forgot-pin',
      '/parent/dashboard',
      '/parent/about',
      '/parent/sources',
      '/parent/pin',
      '/parent/report/$child',
      '/parent/hifz/$child',
      '/parent/questions/$child',
      '/parent/stories',
      '/parent/occasions',
      '/parent/occasion/ashura',
    ];
