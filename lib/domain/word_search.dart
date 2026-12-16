import 'dart:convert';
import 'dart:math';

/// «الكلمات المخفية»: شبكة حروف فيها كلمات موضوع واحد (الطيور، البحر، المدرسة…)،
/// والطفل يجد كل كلمة ويسحب إصبعه عليها من أول حرف إلى آخره. محتوى لغوي بحت،
/// بلا نص ديني، لمن يقرأ من الناشئة والمراهقين.
///
/// الحروف منفصلة بلا تشكيل، والعمود 0 أقصى يمين الشبكة: الكلمة «إلى الأمام»
/// تُقرأ من اليمين إلى اليسار كما نكتب، ومن أعلى إلى أسفل.
class HiddenWord {
  const HiddenWord(this.emoji, this.word);

  final String emoji;

  /// الكلمة بلا تشكيل كما تُكتب في الشبكة.
  final String word;

  List<String> get letters => word.split('');
  int get length => word.length;
}

/// موضوع شبكة: اسمه ورمزه وكلماته بصورها.
class WordTheme {
  const WordTheme(this.id, this.emoji, this.title, this.words);

  final String id;
  final String emoji;
  final String title;
  final List<HiddenWord> words;
}

/// حروف الشبكة: الحروف الثمانية والعشرون، والتاء المربوطة، والهمزة على الألف.
/// بلا ى ولا ء ولا ؤ ولا ئ ولا آ ولا إ، فكل خانة حرف يعرفه الطفل بشكل واحد.
const searchLetters = 'ابتثجحخدذرزسشصضطظعغفقكلمنهويةأ';

const wordThemes = <WordTheme>[
  WordTheme('wild', '🐾', 'حيوانات برية', [
    HiddenWord('🦁', 'أسد'),
    HiddenWord('🐅', 'نمر'),
    HiddenWord('🐆', 'فهد'),
    HiddenWord('🐘', 'فيل'),
    HiddenWord('🦒', 'زرافة'),
    HiddenWord('🐒', 'قرد'),
    HiddenWord('🦍', 'غوريلا'),
    HiddenWord('🦊', 'ثعلب'),
    HiddenWord('🐊', 'تمساح'),
    HiddenWord('🦘', 'كنغر'),
    HiddenWord('🐿️', 'سنجاب'),
    HiddenWord('🦔', 'قنفذ'),
    HiddenWord('🐼', 'باندا'),
    HiddenWord('🦇', 'خفاش'),
  ]),
  WordTheme('farm', '🏡', 'حيوانات المزرعة', [
    HiddenWord('🐄', 'بقرة'),
    HiddenWord('🐑', 'خروف'),
    HiddenWord('🐎', 'حصان'),
    HiddenWord('🐪', 'جمل'),
    HiddenWord('🐇', 'أرنب'),
    HiddenWord('🐐', 'ماعز'),
    HiddenWord('🐃', 'جاموس'),
    HiddenWord('🐈', 'قطة'),
    HiddenWord('🐕', 'كلب'),
    HiddenWord('🐁', 'فأر'),
  ]),
  WordTheme('birds', '🪶', 'الطيور', [
    HiddenWord('🕊️', 'حمامة'),
    HiddenWord('🦅', 'نسر'),
    HiddenWord('🦉', 'بومة'),
    HiddenWord('🐧', 'بطريق'),
    HiddenWord('🦚', 'طاووس'),
    HiddenWord('🦢', 'بجعة'),
    HiddenWord('🐦', 'عصفور'),
    HiddenWord('🦩', 'فلامنجو'),
    HiddenWord('🦆', 'بطة'),
    HiddenWord('🐓', 'ديك'),
    HiddenWord('🐔', 'دجاجة'),
    HiddenWord('🐤', 'كتكوت'),
  ]),
  WordTheme('bugs', '🍃', 'مخلوقات صغيرة', [
    HiddenWord('🐝', 'نحلة'),
    HiddenWord('🐜', 'نملة'),
    HiddenWord('🦋', 'فراشة'),
    HiddenWord('🐞', 'دعسوقة'),
    HiddenWord('🐛', 'يرقة'),
    HiddenWord('🕷️', 'عنكبوت'),
    HiddenWord('🦟', 'بعوضة'),
    HiddenWord('🐌', 'حلزون'),
    HiddenWord('🦂', 'عقرب'),
    HiddenWord('🪰', 'ذبابة'),
    HiddenWord('🪱', 'دودة'),
  ]),
  WordTheme('fruits', '🧺', 'الفواكه', [
    HiddenWord('🍎', 'تفاح'),
    HiddenWord('🍌', 'موز'),
    HiddenWord('🍇', 'عنب'),
    HiddenWord('🍊', 'برتقال'),
    HiddenWord('🍓', 'فراولة'),
    HiddenWord('🍉', 'بطيخ'),
    HiddenWord('🍒', 'كرز'),
    HiddenWord('🍑', 'خوخ'),
    HiddenWord('🍍', 'أناناس'),
    HiddenWord('🍋', 'ليمون'),
    HiddenWord('🥭', 'مانجو'),
    HiddenWord('🥝', 'كيوي'),
  ]),
  WordTheme('veggies', '🥗', 'الخضراوات', [
    HiddenWord('🥕', 'جزر'),
    HiddenWord('🍅', 'طماطم'),
    HiddenWord('🥒', 'خيار'),
    HiddenWord('🧅', 'بصل'),
    HiddenWord('🧄', 'ثوم'),
    HiddenWord('🥔', 'بطاطس'),
    HiddenWord('🫑', 'فلفل'),
    HiddenWord('🌽', 'ذرة'),
    HiddenWord('🍆', 'باذنجان'),
    HiddenWord('🥦', 'بروكلي'),
    HiddenWord('🫘', 'فاصوليا'),
  ]),
  WordTheme('sea', '🏖️', 'في البحر', [
    HiddenWord('🐟', 'سمكة'),
    HiddenWord('🐳', 'حوت'),
    HiddenWord('🐬', 'دلفين'),
    HiddenWord('🐙', 'أخطبوط'),
    HiddenWord('🦀', 'سلطعون'),
    HiddenWord('🦈', 'قرش'),
    HiddenWord('🐚', 'صدفة'),
    HiddenWord('🪸', 'مرجان'),
    HiddenWord('⚓', 'مرساة'),
    HiddenWord('⛵', 'قارب'),
    HiddenWord('🏝️', 'جزيرة'),
    HiddenWord('🌊', 'موجة'),
    HiddenWord('🦪', 'محار'),
    HiddenWord('🦑', 'حبار'),
  ]),
  WordTheme('ride', '🚦', 'المواصلات', [
    HiddenWord('🚗', 'سيارة'),
    HiddenWord('🚌', 'حافلة'),
    HiddenWord('🚆', 'قطار'),
    HiddenWord('🚢', 'سفينة'),
    HiddenWord('🚲', 'دراجة'),
    HiddenWord('🚀', 'صاروخ'),
    HiddenWord('🚚', 'شاحنة'),
    HiddenWord('🚁', 'مروحية'),
    HiddenWord('🚜', 'جرار'),
    HiddenWord('🚤', 'زورق'),
  ]),
  WordTheme('sky', '⛅', 'السماء والطقس', [
    HiddenWord('☀️', 'شمس'),
    HiddenWord('🌕', 'قمر'),
    HiddenWord('🌙', 'هلال'),
    HiddenWord('⭐', 'نجمة'),
    HiddenWord('☁️', 'سحابة'),
    HiddenWord('🌧️', 'مطر'),
    HiddenWord('❄️', 'ثلج'),
    HiddenWord('⚡', 'برق'),
    HiddenWord('🪐', 'كوكب'),
    HiddenWord('☄️', 'مذنب'),
    HiddenWord('🌫️', 'ضباب'),
    HiddenWord('💨', 'رياح'),
    HiddenWord('🌌', 'مجرة'),
    HiddenWord('🌠', 'شهاب'),
  ]),
  WordTheme('plants', '🪴', 'النبات', [
    HiddenWord('🌳', 'شجرة'),
    HiddenWord('🌼', 'زهرة'),
    HiddenWord('🌹', 'وردة'),
    HiddenWord('🌴', 'نخلة'),
    HiddenWord('🌵', 'صبار'),
    HiddenWord('🍁', 'ورقة'),
    HiddenWord('🌿', 'عشب'),
    HiddenWord('🌲', 'صنوبر'),
    HiddenWord('🌱', 'نبتة'),
    HiddenWord('🌾', 'سنبلة'),
    HiddenWord('🌷', 'توليب'),
    HiddenWord('🍀', 'برسيم'),
  ]),
  WordTheme('home', '🏠', 'في البيت', [
    HiddenWord('🚪', 'باب'),
    HiddenWord('🪟', 'نافذة'),
    HiddenWord('🛏️', 'سرير'),
    HiddenWord('🪑', 'كرسي'),
    HiddenWord('🔑', 'مفتاح'),
    HiddenWord('💡', 'مصباح'),
    HiddenWord('🕰️', 'ساعة'),
    HiddenWord('🧹', 'مكنسة'),
    HiddenWord('🧼', 'صابون'),
    HiddenWord('🥄', 'ملعقة'),
    HiddenWord('☂️', 'مظلة'),
    HiddenWord('🕯️', 'شمعة'),
    HiddenWord('🧺', 'سلة'),
    HiddenWord('☎️', 'هاتف'),
    HiddenWord('📺', 'تلفاز'),
    HiddenWord('☕', 'فنجان'),
    HiddenWord('🪣', 'دلو'),
    HiddenWord('🛋️', 'أريكة'),
  ]),
  WordTheme('school', '🏫', 'في المدرسة', [
    HiddenWord('📖', 'كتاب'),
    HiddenWord('✏️', 'قلم'),
    HiddenWord('📓', 'دفتر'),
    HiddenWord('📏', 'مسطرة'),
    HiddenWord('🎒', 'حقيبة'),
    HiddenWord('✂️', 'مقص'),
    HiddenWord('🖍️', 'ألوان'),
    HiddenWord('🔔', 'جرس'),
    HiddenWord('💻', 'حاسوب'),
    HiddenWord('📌', 'دبوس'),
    HiddenWord('📎', 'مشبك'),
    HiddenWord('🔬', 'مجهر'),
    HiddenWord('🗺️', 'خريطة'),
    HiddenWord('🧮', 'معداد'),
    HiddenWord('🖌️', 'فرشاة'),
  ]),
  WordTheme('food', '🍽️', 'الطعام', [
    HiddenWord('🍞', 'خبز'),
    HiddenWord('🧀', 'جبن'),
    HiddenWord('🥛', 'حليب'),
    HiddenWord('🥚', 'بيضة'),
    HiddenWord('🍯', 'عسل'),
    HiddenWord('🍚', 'أرز'),
    HiddenWord('🍰', 'كعكة'),
    HiddenWord('🍪', 'بسكويت'),
    HiddenWord('🍵', 'شاي'),
    HiddenWord('🧃', 'عصير'),
    HiddenWord('🥗', 'سلطة'),
    HiddenWord('🧂', 'ملح'),
    HiddenWord('🫒', 'زيتون'),
    HiddenWord('🥧', 'فطيرة'),
    HiddenWord('🍿', 'فشار'),
    HiddenWord('🥪', 'شطيرة'),
    HiddenWord('🍝', 'معكرونة'),
    HiddenWord('🍨', 'مثلجات'),
    HiddenWord('🍕', 'بيتزا'),
  ]),
  WordTheme('colors', '🎨', 'الألوان', [
    HiddenWord('🔴', 'أحمر'),
    HiddenWord('🟢', 'أخضر'),
    HiddenWord('🔵', 'أزرق'),
    HiddenWord('🟡', 'أصفر'),
    HiddenWord('⚫', 'أسود'),
    HiddenWord('⚪', 'أبيض'),
    HiddenWord('🟤', 'بني'),
    HiddenWord('🟠', 'برتقالي'),
    HiddenWord('🟣', 'بنفسجي'),
  ]),
  WordTheme('games', '🎯', 'ألعاب ورياضة', [
    HiddenWord('⚽', 'كرة'),
    HiddenWord('🏓', 'مضرب'),
    HiddenWord('🏆', 'كأس'),
    HiddenWord('🏅', 'ميدالية'),
    HiddenWord('🧸', 'دمية'),
    HiddenWord('🎈', 'بالون'),
    HiddenWord('⛺', 'خيمة'),
    HiddenWord('🛷', 'زلاجة'),
    HiddenWord('🥅', 'شبكة'),
    HiddenWord('🪢', 'حبل'),
    HiddenWord('🏟️', 'ملعب'),
    HiddenWord('🧤', 'قفاز'),
  ]),
];

/// خانة في الشبكة: صفّها (من أعلى) وعمودها (من اليمين).
typedef SearchCell = (int, int);

/// الاتجاهات الثمانية: (تغيّر الصف، تغيّر العمود). العمود يزيد نحو اليسار.
const _forward = <SearchCell>[(0, 1), (1, 0), (1, 1)];
const _all = <SearchCell>[
  (0, 1),
  (1, 0),
  (1, 1),
  (1, -1),
  (0, -1),
  (-1, 0),
  (-1, -1),
  (-1, 1),
];

enum SearchLevel {
  /// شبكة 6×6 وأربع كلمات قصيرة، من اليمين إلى اليسار أو من أعلى إلى أسفل.
  easy(size: 6, count: 4, maxLength: 5, ways: [(0, 1), (1, 0)]),

  /// شبكة 8×8 وست كلمات، ومعها المائل نحو اليسار وأسفل.
  medium(size: 8, count: 6, maxLength: 7, ways: _forward),

  /// شبكة 10×10 وثماني كلمات في الاتجاهات الثمانية، ومنها المقلوبة.
  hard(size: 10, count: 8, maxLength: 9, ways: _all);

  const SearchLevel({
    required this.size,
    required this.count,
    required this.maxLength,
    required this.ways,
  });

  final int size;

  /// عدد الكلمات المخفية.
  final int count;
  final int maxLength;

  /// الاتجاهات التي تُخفى بها الكلمات.
  final List<SearchCell> ways;

  bool fits(HiddenWord w) => w.length >= 3 && w.length <= maxLength;
}

/// مكان كلمة في الشبكة: أول حرف فيها واتجاهها وطولها.
class WordPlace {
  const WordPlace(this.row, this.col, this.dr, this.dc, this.length);

  final int row;
  final int col;
  final int dr;
  final int dc;
  final int length;

  SearchCell get first => (row, col);
  SearchCell get last => (row + dr * (length - 1), col + dc * (length - 1));

  List<SearchCell> get cells => [
        for (var k = 0; k < length; k++) (row + dr * k, col + dc * k),
      ];
}

/// شبكة جاهزة: كلماتها وأماكنها وحروفها.
class WordSearchPuzzle {
  WordSearchPuzzle({
    required this.level,
    required this.theme,
    required List<HiddenWord> words,
    required List<WordPlace> places,
    required List<List<String>> grid,
  })  : words = List.unmodifiable(words),
        places = List.unmodifiable(places),
        grid = List<List<String>>.unmodifiable(
            [for (final r in grid) List<String>.unmodifiable(r)]);

  /// شبكة جديدة للمستوى بموضوع غير مواضيع [avoid] قدر الإمكان.
  factory WordSearchPuzzle.start(SearchLevel level,
      {Set<String> avoid = const {}, Random? random}) {
    final rnd = random ?? Random();
    final fits = [
      for (final t in wordThemes)
        if (t.words.where(level.fits).length >= level.count) t,
    ];
    final fresh = [
      for (final t in fits)
        if (!avoid.contains(t.id)) t,
    ];
    final from = fresh.isEmpty ? fits : fresh;
    return WordSearchPuzzle.build(level, from[rnd.nextInt(from.length)], rnd);
  }

  /// يخفي [SearchLevel.count] كلمة من [theme] ويملأ الباقي بحروف، بحيث لا تظهر
  /// أي كلمة منها في الشبكة إلا في مكانها (ولا مقلوبة في مكان آخر).
  factory WordSearchPuzzle.build(
      SearchLevel level, WordTheme theme, Random rnd) {
    for (var tries = 0; tries < 500; tries++) {
      final words = _pick(level, theme, rnd);
      if (words == null) continue;
      final placed = _place(level, words, rnd);
      if (placed == null) continue;
      for (var f = 0; f < 40; f++) {
        final grid = _fill(level.size, placed.$2, rnd);
        if (words.every((w) => occurrences(grid, w.word) == 1)) {
          return WordSearchPuzzle(
              level: level,
              theme: theme,
              words: words,
              places: placed.$1,
              grid: grid);
        }
      }
    }
    throw StateError('تعذّر بناء شبكة «${theme.title}»');
  }

  final SearchLevel level;
  final WordTheme theme;
  final List<HiddenWord> words;

  /// مكان كل كلمة بترتيب [words].
  final List<WordPlace> places;

  /// الحروف صفًّا صفًّا، وأول كل صف أقصى اليمين.
  final List<List<String>> grid;

  int get size => grid.length;

  String letterAt(SearchCell c) => grid[c.$1][c.$2];

  /// الكلمات بالترتيب الذي تظهر به للطفل: الأقصر أولًا.
  static List<HiddenWord>? _pick(
      SearchLevel level, WordTheme theme, Random rnd) {
    final pool = [
      for (final w in theme.words)
        if (level.fits(w)) w,
    ]..shuffle(rnd);
    final out = <HiddenWord>[];
    for (final w in pool) {
      if (out.length == level.count) break;
      // كلمة داخل أخرى (أو مقلوبها) تظهر مرتين في الشبكة.
      if (out.any((o) => _inside(o.word, w.word) || _inside(w.word, o.word))) {
        continue;
      }
      out.add(w);
    }
    if (out.length < level.count) return null;
    return out..sort((a, b) => a.length.compareTo(b.length));
  }

  static bool _inside(String a, String b) =>
      b.contains(a) || b.contains(a.split('').reversed.join());

  /// أماكن الكلمات وشبكة فيها حروفها فقط، أو null إن لم تتسع.
  static (List<WordPlace>, List<List<String?>>)? _place(
      SearchLevel level, List<HiddenWord> words, Random rnd) {
    final n = level.size;
    final grid = List.generate(n, (_) => List<String?>.filled(n, null));
    final places = List<WordPlace?>.filled(words.length, null);
    // الأطول أولًا، فالقصيرة تجد مكانًا بينها.
    final order = List.generate(words.length, (i) => i)
      ..shuffle(rnd)
      ..sort((a, b) => words[b].length.compareTo(words[a].length));
    for (final i in order) {
      final w = words[i].letters;
      final len = w.length;
      // اتجاه أولًا ثم مكان، فلا يغلب الأفقي (أماكنه أكثر) على المائل.
      final byWay = <List<WordPlace>>[];
      final crossing = <WordPlace>[];
      for (final (dr, dc) in level.ways) {
        final here = <WordPlace>[];
        for (var r = 0; r < n; r++) {
          for (var c = 0; c < n; c++) {
            final er = r + dr * (len - 1), ec = c + dc * (len - 1);
            if (er < 0 || er >= n || ec < 0 || ec >= n) continue;
            var ok = true, shared = 0;
            for (var k = 0; k < len && ok; k++) {
              final have = grid[r + dr * k][c + dc * k];
              if (have == null) continue;
              if (have == w[k]) {
                shared++;
              } else {
                ok = false;
              }
            }
            if (!ok || shared == len) continue;
            final p = WordPlace(r, c, dr, dc, len);
            here.add(p);
            if (shared > 0) crossing.add(p);
          }
        }
        if (here.isNotEmpty) byWay.add(here);
      }
      if (byWay.isEmpty) return null;
      // في المتوسط والصعب تتقاطع الكلمات أحيانًا كما في الألغاز الحقيقية.
      final WordPlace p;
      if (level != SearchLevel.easy &&
          crossing.isNotEmpty &&
          rnd.nextInt(3) == 0) {
        p = crossing[rnd.nextInt(crossing.length)];
      } else {
        final way = byWay[rnd.nextInt(byWay.length)];
        p = way[rnd.nextInt(way.length)];
      }
      for (var k = 0; k < len; k++) {
        grid[p.row + p.dr * k][p.col + p.dc * k] = w[k];
      }
      places[i] = p;
    }
    return ([for (final p in places) p!], grid);
  }

  static List<List<String>> _fill(
          int n, List<List<String?>> letters, Random rnd) =>
      [
        for (final row in letters)
          [
            for (final l in row)
              l ?? searchLetters[rnd.nextInt(searchLetters.length)],
          ],
      ];

  /// كم مرة تظهر [word] في [grid] في أي اتجاه (المقلوبة في مكانها نفسه مرة واحدة).
  static int occurrences(List<List<String>> grid, String word) {
    final w = word.split('');
    final n = grid.length;
    final seen = <String>{};
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (grid[r][c] != w.first) continue;
        for (final (dr, dc) in _all) {
          final er = r + dr * (w.length - 1), ec = c + dc * (w.length - 1);
          if (er < 0 || er >= n || ec < 0 || ec >= n) continue;
          var ok = true;
          for (var k = 1; k < w.length && ok; k++) {
            ok = grid[r + dr * k][c + dc * k] == w[k];
          }
          if (!ok) continue;
          // الطرفان بترتيب ثابت: «خوخ» تُقرأ من الجهتين وهي مكان واحد.
          final a = '$r,$c', b = '$er,$ec';
          seen.add(a.compareTo(b) < 0 ? '$a|$b' : '$b|$a');
        }
      }
    }
    return seen.length;
  }
}

/// الخانات على خط مستقيم من [a] إلى [b] (أفقي أو رأسي أو مائل تمامًا)، أو null.
List<SearchCell>? searchLine(SearchCell a, SearchCell b) {
  final dr = b.$1 - a.$1, dc = b.$2 - a.$2;
  if (dr != 0 && dc != 0 && dr.abs() != dc.abs()) return null;
  final n = max(dr.abs(), dc.abs());
  final sr = dr.sign, sc = dc.sign;
  return [for (var k = 0; k <= n; k++) (a.$1 + sr * k, a.$2 + sc * k)];
}

enum SearchPick {
  /// خط من حرف واحد، أو كلمة وجدها من قبل.
  ignored,
  found,
  miss,
}

/// اللعب على شبكة واحدة: ما وجده الطفل، والتلميحات.
class WordSearchGame {
  WordSearchGame(this.puzzle);

  final WordSearchPuzzle puzzle;

  /// الكلمات التي وجدها، والخط الذي سحبه على كل واحدة.
  final Map<int, List<SearchCell>> found = {};

  /// الكلمات التي لمع أول حرف فيها بالتلميح.
  final Set<int> hinted = {};

  int get hints => hinted.length;
  bool get done => found.length == puzzle.words.length;
  int get stars => starsFor(hints);

  /// بلا تلميح ثلاث نجوم، وبتلميح أو اثنين نجمتان، وبأكثر نجمة.
  static int starsFor(int hints) => hints == 0
      ? 3
      : hints <= 2
          ? 2
          : 1;

  /// سحب الطفل على [line]: كلمة لم يجدها بعد تُقرأ منه من أي طرف؟
  (SearchPick, int?) select(List<SearchCell> line) {
    if (line.length < 2) return (SearchPick.ignored, null);
    final s = [for (final c in line) puzzle.letterAt(c)].join();
    final back = s.split('').reversed.join();
    for (var i = 0; i < puzzle.words.length; i++) {
      final w = puzzle.words[i].word;
      if (w != s && w != back) continue;
      if (found.containsKey(i)) return (SearchPick.ignored, i);
      found[i] = List.unmodifiable(line);
      return (SearchPick.found, i);
    }
    return (SearchPick.miss, null);
  }

  /// تلميح: أول كلمة لم يجدها ولم يُلمَّح لها؛ يلمع أول حرف فيها.
  int? hint() {
    for (var i = 0; i < puzzle.words.length; i++) {
      if (found.containsKey(i) || hinted.contains(i)) continue;
      hinted.add(i);
      return i;
    }
    return null;
  }

  /// يبقى ما يُلمَّح له.
  bool get canHint =>
      !done &&
      Iterable<int>.generate(puzzle.words.length)
          .any((i) => !found.containsKey(i) && !hinted.contains(i));
}

/// أفضل نجوم الطفل في كل مستوى. يُحفظ على الجهاز فقط ويُحذف مع الطفل.
class WordSearchBook {
  const WordSearchBook([this.best = const {}]);

  final Map<SearchLevel, int> best;

  static String key(int childId) => 'wordsearch_$childId';

  int starsOf(SearchLevel l) => best[l] ?? 0;

  WordSearchBook record(SearchLevel l, int stars) {
    if (stars < 1 || stars <= starsOf(l)) return this;
    return WordSearchBook({...best, l: min(stars, 3)});
  }

  String encode() => jsonEncode({
        'v': 1,
        's': {for (final e in best.entries) e.key.name: e.value},
      });

  static WordSearchBook decode(String? raw) {
    if (raw == null) return const WordSearchBook();
    try {
      final j = jsonDecode(raw);
      final s = j is Map ? j['s'] : null;
      if (s is! Map) return const WordSearchBook();
      final out = <SearchLevel, int>{};
      for (final e in s.entries) {
        final l = SearchLevel.values.where((x) => x.name == e.key).firstOrNull;
        final v = e.value;
        if (l != null && v is int && v >= 1 && v <= 3) out[l] = v;
      }
      return WordSearchBook(out);
    } catch (_) {
      return const WordSearchBook();
    }
  }
}
