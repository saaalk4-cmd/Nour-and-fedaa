import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/name_chip.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/world_sky.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/whole_words.dart';
import '../../core/widgets/when_ready.dart';
import '../hifz/hifz_tile.dart';
import '../qaida/qaida_screens.dart' show qaidaKey;
import 'garden_screen.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_count.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/badges.dart';
import '../../domain/balloon_game.dart';
import '../../domain/game_report.dart';
import '../../domain/lesson.dart';
import '../../domain/letter_trace.dart';
import '../../domain/memory_game.dart';
import '../../domain/sentence_builder.dart';
import '../../domain/streak.dart';
import '../../domain/word_builder.dart';
import '../../domain/word_search.dart';

/// ما يفخر به الطفل بالكلمات لا بالأرقام فقط: السور والأحاديث والوحدات.
/// الهوية («أنا أعرف 12 سورة») أقوى من أي دافع لحظي على الاستمرار.
class Achievements {
  const Achievements({
    this.stars = 0,
    this.streak = 0,
    this.surahs = const [],
    this.hadiths = const [],
    this.units = const [],
    this.otherLessons = 0,
    this.earned = const {},
    this.games = const [],
    this.hifzChild,
  });

  final int stars;
  final int streak;

  /// عناوين دروس القرآن والأحاديث المكتملة، بلا تكرار.
  final List<String> surahs;
  final List<String> hadiths;

  /// أسماء وحدات المنهج المكتملة.
  final List<String> units;
  final int otherLessons;
  final Set<String> earned;

  /// الألعاب التي لعبها وأفضل نجومه فيها، من سجلاتها على الجهاز.
  final List<GameStat> games;

  /// الطفل الذي تُفتح له «سماء حفظي» من هنا (null للبراعم: لا يقرؤون).
  final int? hifzChild;
}

final achievementsProvider = screenData<Achievements>((ref) async {
  final child = await ref.watch(selectedChildProvider.future);
  if (child == null) return const Achievements();
  final done = await ref.watch(progressRepositoryProvider).completed(child.id);
  final lessons = ref.watch(lessonRepositoryProvider);
  final index = await ref.watch(hifzRepositoryProvider).index();
  // السورة أو الحديث في أكثر من درس (تعليم ثم مراجعة) يُعدّ مرة واحدة.
  final surahs = <String>{}, hadiths = <String>{}, told = <String>{};
  var other = 0;
  for (final (id, _) in done) {
    if (index.names[index.of(id)] case final surah?) {
      surahs.add(surah);
      continue;
    }
    try {
      final l = await lessons.byId(id);
      final inLesson = [
        for (final s in l.steps)
          if (s.type == StepType.hadith) s.hadith!
      ];
      if (inLesson.isEmpty) {
        other++;
      } else if (!told.containsAll(inLesson)) {
        hadiths.add(l.title);
        told.addAll(inLesson);
      }
    } catch (_) {/* درس لم يعد موجودًا */}
  }
  final ids = {for (final (id, _) in done) id};
  final course = await ref.watch(sessionRepositoryProvider).forChild(child);
  final units = <String>[];
  final byUnit = <int, List<bool>>{};
  final titles = <int, String>{};
  for (final s in course) {
    byUnit.putIfAbsent(s.unit, () => []).add(s.isDone(ids));
    titles[s.unit] = s.unitTitle;
  }
  for (final e in byUnit.entries) {
    if (e.value.every((d) => d)) units.add(titles[e.key]!);
  }
  final dates = [
    for (final (_, at) in done)
      if (at != null) at
  ];
  final settings = ref.watch(settingsRepositoryProvider);
  final id = child.id;
  final games = playedGames(
    trace: await settings.read(TraceBook.key(id)),
    balloons: await settings.read(BalloonBook.key(id)),
    words: await settings.read(WordBook.key(id)),
    sentences: await settings.read(SentenceBook.key(id)),
    wordSearch: await settings.read(WordSearchBook.key(id)),
    qaida: await settings.read(qaidaKey(id)),
    memory: await settings.read(MemoryBook.key(id)),
  );
  return Achievements(
    stars: child.stars,
    streak: streakDays(dates, DateTime.now()),
    surahs: surahs.toList(),
    hadiths: hadiths.toList(),
    units: units,
    otherLessons: other,
    earned: (await ref.watch(badgeRepositoryProvider).earned(child.id)).toSet(),
    games: games,
    hifzChild: child.band() == AgeBand.buraem ? null : id,
  );
});

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(achievementsProvider);
    final kid = ref.watch(selectedChildIdProvider);
    // نفس سماء الرئيسية: الشاشة تكمّل عالم الطفل ولا تقطعه.
    final part = DayPart.now;
    final ink = WorldSky.ink(part);
    return Scaffold(
      backgroundColor: WorldSky.base(part),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: ink,
          title: const Text('إنجازاتي')),
      body: WorldSky(
        part: part,
        // العنوان في الوسط: الشمس على الجانب.
        sunX: 0.13,
        // ومعها عدد فوانيس «سماء حفظي».
        child: WhenReady(
            data: [if (kid != null) hifzSkyProvider(kid)],
            child: a.when(
              skipLoadingOnReload: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Center(
                  child: Text('تعذّر التحميل', style: TextStyle(color: ink))),
              data: (a) => _body(context, a),
            )),
      ),
    );
  }

  Widget _body(BuildContext context, Achievements a) {
    final nothing =
        a.surahs.isEmpty && a.hadiths.isEmpty && a.otherLessons == 0;
    return SafeArea(
      child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 44, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                  child: Mascot(
                      size: 120, pose: MascotPose.cheer, interactive: true)),
              const SizedBox(height: 8),
              _Stats([
                _Stat(
                    icon: const Icon3D('star', size: 40),
                    value: displayDigits(a.stars),
                    label: 'نجوم',
                    color: AppColors.gold,
                    dark: true),
                _Stat(
                    icon: const Icon3D('flame', size: 40),
                    value: displayDigits(a.streak),
                    label: 'أيام متتالية',
                    color: const Color(0xFFF08A3C)),
                _Stat(
                    icon: const Icon3D('trophy', size: 40),
                    value:
                        '${displayDigits(a.earned.length)}/${displayDigits(badgeDefs.length)}',
                    label: 'شارات',
                    color: const Color(0xFF8662CF)),
              ]),
              const SizedBox(height: 16),
              Tactile(
                tapKey: const Key('open_garden'),
                color: const Color(0xFF6FB24F),
                border: Colors.white.withValues(alpha: 0.85),
                gradient: false,
                radius: 24,
                padding: EdgeInsets.zero,
                onTap: () => context.push('/garden'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(23),
                  child: SizedBox(
                    height: 92,
                    child: Stack(fit: StackFit.expand, children: [
                      Image.asset('assets/brand/garden/lawn.webp',
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.75),
                          cacheWidth: 720,
                          excludeFromSemantics: true,
                          errorBuilder: (_, __, ___) =>
                              const SizedBox.shrink()),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Row(children: [
                          GardenPeek(size: 46),
                          SizedBox(width: 12),
                          Expanded(
                            child: WholeWords('حديقتي',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    shadows: [
                                      Shadow(
                                          color: Color(0x99000000),
                                          blurRadius: 8,
                                          offset: Offset(0, 2)),
                                    ])),
                          ),
                          Icon(Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              textDirection: TextDirection.ltr),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              if (a.hifzChild != null) ...[
                const SizedBox(height: 12),
                HifzSkyTile(childId: a.hifzChild!),
              ],
              const SizedBox(height: 16),
              if (nothing)
                const _Card(
                  key: Key('achievements_empty'),
                  title: 'رحلتك تبدأ الآن',
                  accent: AppColors.gold,
                  child: Text('أكمل أول درس لتظهر إنجازاتك هنا',
                      style: TextStyle(color: AppColors.navy, fontSize: 16)),
                ),
              if (a.surahs.isNotEmpty)
                _Card(
                  key: const Key('achievements_quran'),
                  title: '📖 من القرآن (${displayDigits(a.surahs.length)})',
                  accent: const Color(0xFF14A08F),
                  child: _Chips(a.surahs, color: const Color(0xFFD5F1EC)),
                ),
              if (a.hadiths.isNotEmpty)
                _Card(
                  key: const Key('achievements_hadith'),
                  title:
                      '📜 أحاديث تعلّمتها (${displayDigits(a.hadiths.length)})',
                  accent: const Color(0xFFD29A3A),
                  child: _Chips(a.hadiths, color: const Color(0xFFFBEBCB)),
                ),
              if (a.units.isNotEmpty)
                _Card(
                  key: const Key('achievements_units'),
                  title: '🏅 وحدات أتممتها',
                  accent: const Color(0xFF55AE3F),
                  child: _Chips(a.units, color: const Color(0xFFDDF1D3)),
                ),
              if (a.otherLessons > 0)
                _Card(
                  title: '✏️ دروس أخرى',
                  accent: const Color(0xFF3B8BDB),
                  child: Text(
                      '${lessonCount(a.otherLessons)} في العربية والصلاة والأخلاق',
                      style:
                          const TextStyle(color: AppColors.navy, fontSize: 16)),
                ),
              if (a.games.isNotEmpty)
                _Card(
                  key: const Key('achievements_games'),
                  title: '🧩 ألعابي (${displayDigits(a.games.length)})',
                  accent: const Color(0xFFEE9530),
                  child: Column(
                    children: [for (final g in a.games) _GameRow(g)],
                  ),
                ),
              _Card(
                title: 'الشارات',
                accent: const Color(0xFF8662CF),
                child: LayoutBuilder(builder: (context, c) {
                  const gap = 8.0;
                  double width(int inRow) =>
                      (c.maxWidth - (inRow - 1) * gap) / inRow;
                  // أربع في الصف، أو أقل إن كبر الكلام حتى تظهر أسماؤها كاملة.
                  final word = widestWord(
                      context, badgeDefs.map((b) => b.title), _Medal.nameStyle);
                  final w = width([4, 3]
                      .firstWhere((n) => width(n) >= word, orElse: () => 2));
                  return Wrap(
                    spacing: gap,
                    runSpacing: 12,
                    children: [
                      for (final b in badgeDefs)
                        SizedBox(
                          width: w,
                          child:
                              _Medal(badge: b, earned: a.earned.contains(b.id)),
                        ),
                    ],
                  );
                }),
              ),
            ],
          )),
    );
  }
}

/// ثلاثة أرقام متجاورة، وطولها واحد ولو أخذ اسم أحدها سطرين.
class _Stats extends StatelessWidget {
  const _Stats(this.stats);

  final List<_Stat> stats;

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final width = (box.maxWidth - (stats.length - 1) * _gap) / stats.length;
        final inside = width - 2 * (_Stat._padding + _Stat._border);
        final names = [
          for (final s in stats)
            nameStyle(context, s.label, _Stat._name, inside),
        ];
        final tallest = [
          for (final (i, s) in stats.indexed)
            textHeight(context, s.label, names[i], inside),
        ].reduce(max);
        return Row(children: [
          for (final (i, s) in stats.indexed) ...[
            if (i > 0) const SizedBox(width: _gap),
            Expanded(child: s._build(names[i], tallest)),
          ],
        ]);
      });
}

/// رقم كبير على بلاطة ملوّنة بحافة: نجوم، أيام، شارات.
class _Stat {
  const _Stat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    this.dark = false,
  });

  final Widget icon;
  final String value, label;
  final Color color;

  /// نص كحلي (على الذهبي) بدل الأبيض.
  final bool dark;

  static const _padding = 8.0;
  static const _border = 1.5;
  static const _name = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);

  Widget _build(TextStyle name, double nameHeight) {
    final fg = dark ? AppColors.navy : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: _padding, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [shade(color, 0.08), color]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: shade(color, 0.14), width: _border),
        boxShadow: [
          BoxShadow(color: shade(color, -0.18), offset: const Offset(0, 5)),
        ],
      ),
      child: Column(children: [
        icon,
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value,
              style: TextStyle(
                  color: fg, fontSize: 28, fontWeight: FontWeight.w800)),
        ),
        SizedBox(
          height: nameHeight,
          child: Center(
            child: Text(label,
                textAlign: TextAlign.center, style: name.copyWith(color: fg)),
          ),
        ),
      ]),
    );
  }
}

/// بطاقة بيضاء بشريط لون القسم فوق: تُقرأ فوق سماء النهار والليل معًا.
class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.title,
    required this.child,
    required this.accent,
  });
  final String title;
  final Widget child;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(22),
          border: Border(top: BorderSide(color: accent, width: 5)),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.12),
                blurRadius: 12,
                offset: const Offset(0, 5)),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EmojiText(title,
                style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

class _Chips extends StatefulWidget {
  const _Chips(this.items, {required this.color});

  /// الأحدث أولًا.
  final List<String> items;
  final Color color;

  @override
  State<_Chips> createState() => _ChipsState();
}

class _ChipsState extends State<_Chips> {
  static const _name =
      TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700);

  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.items.length;
    // القائمة الطويلة أحدثها والباقي بضغطة، فلا تُبعد ما تحتها. ولا يُطوى اسم
    // أو اسمان.
    final shown = _all || n <= 10 ? n : 8;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in widget.items.take(shown))
          NameChip(t, style: _name, color: widget.color, side: BorderSide.none),
        if (shown < n)
          NameChip('و${displayDigits(n - shown)} غيرها',
              style: _name,
              icon: Icons.expand_more_rounded,
              side: BorderSide(color: widget.color, width: 2),
              onTap: () => setState(() => _all = true)),
      ],
    );
  }
}

/// لعبة لعبها الطفل: رمزها واسمها، ثم أفضل نجومه في كل مستوى بعلامات
/// المستويات نفسها في الألعاب (🌱 🌿 🌳)، أو شريط ما أتمّه في الألعاب بلا
/// مستويات.
class _GameRow extends StatelessWidget {
  const _GameRow(this.game);

  final GameStat game;

  static const _icons = ['🌱', '🌿', '🌳'];
  static const _names = ['السهل', 'المتوسط', 'الصعب'];

  List<int> get _levels => game.levels.take(_icons.length).toList();

  /// ما يقرؤه قارئ الشاشة عن اللعبة كلها في جملة واحدة.
  String get _spoken {
    if (_levels.isNotEmpty) {
      final parts = [
        for (var i = 0; i < _levels.length; i++)
          'المستوى ${_names[i]} ${_starsWords(_levels[i])}',
      ];
      return '${game.title}: ${parts.join('، ')}';
    }
    if (game case GameStat(:final done?, :final total?)) {
      return '${game.title}: ${displayDigits(done)} من ${displayDigits(total)}';
    }
    return game.title;
  }

  static String _starsWords(int n) => switch (n) {
        <= 0 => 'لم تلعبه بعد',
        1 => 'نجمة واحدة',
        2 => 'نجمتان',
        _ => '${displayDigits(n)} نجوم',
      };

  @override
  Widget build(BuildContext context) => Semantics(
        label: _spoken,
        excludeSemantics: true,
        child: Padding(
          key: Key('my_game_${game.id}'),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              EmojiOrText(game.emoji, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(game.title,
                        style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 16,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    // المستويات الثلاثة في سطر واحد دائمًا، تصغر قليلًا على
                    // أضيق الهواتف بدل أن ينزل مستوى وحده لسطر ثانٍ.
                    if (_levels.isNotEmpty)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < _levels.length; i++) ...[
                              if (i > 0) const SizedBox(width: 10),
                              _LevelStars(icon: _icons[i], stars: _levels[i]),
                            ],
                          ],
                        ),
                      )
                    else if (game case GameStat(:final done?, :final total?)
                        when total > 0)
                      _Progress(done: done, total: total),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// علامة المستوى وثلاث نجوم: الذهبية ما ناله، والباهتة ما بقي.
class _LevelStars extends StatelessWidget {
  const _LevelStars({required this.icon, required this.stars});

  final String icon;
  final int stars;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Opacity(
              opacity: stars > 0 ? 1 : 0.45,
              child: EmojiOrText(icon, size: 16)),
          const SizedBox(width: 2),
          for (var k = 0; k < 3; k++)
            Icon(Icons.star_rounded,
                size: 17,
                color: k < stars ? AppColors.gold : const Color(0xFFE2DCCF)),
        ],
      );
}

/// شريط ما أتمّه («12/28») في الألعاب بلا مستويات.
class _Progress extends StatelessWidget {
  const _Progress({required this.done, required this.total});

  final int done, total;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (done / total).clamp(0.0, 1.0),
                minHeight: 10,
                color: const Color(0xFF55AE3F),
                backgroundColor: const Color(0xFFE9E4DA),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text('${displayDigits(done)}/${displayDigits(total)}',
              style: const TextStyle(
                  color: AppColors.navy, fontWeight: FontWeight.w800)),
        ],
      );
}

/// شارة على الرفّ: ميدالية ذهبية برمزها لما يستحقها الطفل، ورمادية بقفل قبلها.
class _Medal extends StatelessWidget {
  const _Medal({required this.badge, required this.earned});

  final BadgeDef badge;
  final bool earned;

  static const nameStyle =
      TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w700);

  @override
  Widget build(BuildContext context) => Semantics(
        label: earned
            ? '${badge.title}، حصلت عليها'
            : '${badge.title}، لم تُفتح بعد',
        excludeSemantics: true,
        child: Column(
          key: Key('achievement_badge_${badge.id}'),
          children: [
            Container(
              key: Key(earned
                  ? 'badge_earned_${badge.id}'
                  : 'badge_locked_${badge.id}'),
              width: 62,
              height: 62,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: earned
                    ? const RadialGradient(
                        center: Alignment(-0.3, -0.4),
                        colors: [Color(0xFFFFF0C2), AppColors.gold])
                    : null,
                color: earned ? null : const Color(0xFFE9E4DA),
                border: Border.all(
                    color: earned ? Colors.white : const Color(0xFFD5CEC1),
                    width: 3),
                boxShadow: earned
                    ? [
                        BoxShadow(
                            color: shade(AppColors.gold, -0.2),
                            offset: const Offset(0, 4)),
                      ]
                    : null,
              ),
              child: earned
                  ? EmojiOrText(badge.emoji, size: 28)
                  : const Icon(Icons.lock_rounded,
                      color: Color(0xFFB0A898), size: 26),
            ),
            const SizedBox(height: 4),
            Text(badge.title,
                textAlign: TextAlign.center,
                style: nameStyle.copyWith(
                    color: AppColors.navy.withValues(alpha: earned ? 1 : 0.5))),
          ],
        ),
      );
}
