import 'dart:math';

import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/steady_list.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/when_ready.dart';
import '../../core/widgets/whole_words.dart';
import '../../data/providers.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/arabic_count.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/age_band.dart';
import '../../domain/lesson.dart';
import '../hifz/hifz_tile.dart';
import '../listening/listening_tile.dart';
import '../qaida/qaida_screens.dart';
import '../play/balloon_screen.dart';
import '../play/sentence_screen.dart';
import '../play/word_search_screen.dart';
import '../trace/trace_screens.dart';
import 'sections.dart';

/// شاشة القسم: تعرض دروسه للفئة الحالية، أو «قريبًا» إن لم توجد دروس بعد.
class SectionScreen extends ConsumerWidget {
  const SectionScreen({super.key, required this.sectionId});

  final String sectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = findSection(sectionId);
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final textFree = child?.band() == AgeBand.buraem;
    final lessons = child == null
        ? const AsyncValue<List<Lesson>>.data([])
        : ref.watch(
            sectionLessonsProvider((section: sectionId, band: child.band())));
    final color = s?.tile ?? AppColors.navy;
    // ألوان البراعم فاتحة: نغمّقها للرأس.
    final head = HSLColor.fromColor(color).lightness > 0.75
        ? shade(color, -0.35)
        : color;
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: head,
        foregroundColor: AppColors.cream,
        elevation: 0,
      ),
      body: Column(
        children: [
          _Header(section: s, color: head, textFree: textFree),
          Expanded(
            child: lessons.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const NotRead(),
              data: (list) => list.isEmpty
                  ? _soon(context)
                  : _LessonList(
                      lessons: list,
                      childId: child?.id,
                      color: head,
                      cards: sectionId == SectionIds.adhkar && !textFree,
                      recite: sectionId == SectionIds.quran && !textFree,
                      // الأقسام الفرعية للناشئة والمراهقين (8–14):
                      // «أحكام التجويد» و«وقفات تدبّر» في «قرآني»، و«فقه عباداتي» في «صلاتي»،
                      // و«أسماء الله الحسنى» في «ما لا يسع الطفل جهله».
                      subBand: child?.band() == AgeBand.nashia ||
                              child?.band() == AgeBand.murahiqun
                          ? child?.band()
                          : null,
                      subIds: [
                        for (final sub in subSectionsOf(sectionId)) sub.id
                      ],
                      qaida: sectionId == SectionIds.arabic &&
                          (child?.band() == AgeBand.atfal ||
                              child?.band() == AgeBand.nashia),
                      // «رتّب الجملة» لكل من يقرأ، والمراهقون معهم.
                      sentences: sectionId == SectionIds.arabic &&
                          !textFree &&
                          child != null,
                      // «الكلمات المخفية» للناشئة والمراهقين.
                      wordSearch: sectionId == SectionIds.arabic &&
                          (child?.band() == AgeBand.nashia ||
                              child?.band() == AgeBand.murahiqun),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _soon(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Mascot(size: 130, pose: MascotPose.sleep),
            const SizedBox(height: 16),
            Text('قريبًا إن شاء الله',
                style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      );
}

/// رأس القسم: لونه، وأيقونته المجسّمة كبيرة، واسمه (لغير البراعم).
class _Header extends StatelessWidget {
  const _Header(
      {required this.section, required this.color, required this.textFree});

  final AppSection? section;
  final Color color;
  final bool textFree;

  @override
  Widget build(BuildContext context) {
    final s = section;
    final icon = s?.iconAsset != null
        ? Image.asset(s!.iconAsset!,
            width: 120, height: 120, excludeFromSemantics: true)
        : EmojiOrText(s?.emoji ?? '🌙', size: 72);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, shade(color, -0.08)],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Semantics(
        label: s?.title,
        child: textFree
            ? Center(child: ExcludeSemantics(child: PopIn(child: icon)))
            : Row(
                children: [
                  ExcludeSemantics(child: PopIn(child: icon)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: ExcludeSemantics(
                      // همزة «أ» فوق سطرها، والشريط العلوي يغطي ما خرج من هنا.
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                            vertical: 6 * textGrowth(context)),
                        child: Text(s?.title ?? 'براق',
                            style: const TextStyle(
                                color: AppColors.cream,
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                height: 1.25)),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

final _doneProvider =
    screenDataFor<bool, ({int childId, String lessonId})>((ref, k) {
  ref.eachNews();
  return ref.watch(progressRepositoryProvider).isDone(k.childId, k.lessonId);
});

class _LessonList extends ConsumerWidget {
  const _LessonList({
    required this.lessons,
    required this.childId,
    this.color,
    this.cards = false,
    this.recite = false,
    this.subBand,
    this.subIds = const [],
    this.qaida = false,
    this.sentences = false,
    this.wordSearch = false,
  });

  final List<Lesson> lessons;
  final int? childId;
  final Color? color;

  /// قسم الأذكار: مدخل «بطاقات أذكاري» أعلى القائمة.
  final bool cards;

  /// قسم القرآن: مدخلا «سماء حفظي» و«سمّعني» أعلى القائمة.
  final bool recite;

  /// فئة الطفل (8–14) لمداخل الأقسام الفرعية [subIds]، وnull لغيرهم.
  final AgeBand? subBand;

  /// الأقسام الفرعية التي تُفتح من هذا القسم (انظر subSectionsOf).
  final List<String> subIds;

  /// قسم العربية (5–11): مدخل مسار «القاعدة».
  final bool qaida;

  /// قسم العربية لمن يقرأ (6–14): مدخل «رتّب الجملة».
  final bool sentences;

  /// قسم العربية للناشئة والمراهقين (8–14): مدخل «الكلمات المخفية».
  final bool wordSearch;

  bool _isDone(WidgetRef ref, Lesson l) =>
      childId != null &&
      (ref
              .watch(_doneProvider((childId: childId!, lessonId: l.id)))
              .valueOrNull ??
          false);

  Future<void> _open(BuildContext context, WidgetRef ref, Lesson l) async {
    await context.push('/lesson/${l.id}');
    if (childId != null && context.mounted) {
      ref.invalidate(_doneProvider((childId: childId!, lessonId: l.id)));
      if (recite) ref.invalidate(hifzSkyProvider(childId!));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return WhenReady(
        data: [
          if (childId case final id?) ...[
            for (final l in lessons)
              _doneProvider((childId: id, lessonId: l.id)),
          ],
          if (recite) listeningShelfProvider,
          if (subBand case final band?)
            for (final id in subIds)
              sectionLessonsProvider((section: id, band: band)),
        ],
        child: SteadyList(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32)
              .clearOfSystemBar(context),
          children: [
            if (recite && childId != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: HifzSkyTile(childId: childId!),
              ),
            if (recite)
              const ListeningTile(margin: EdgeInsets.only(bottom: 14)),
            if (recite)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Tactile(
                  tapKey: const Key('open_recite'),
                  color: const Color(0xFF2F6B55),
                  onTap: () => context.push('/recite'),
                  child: const Row(
                    children: [
                      Icon(Icons.mic_rounded, color: Colors.white, size: 44),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text('سمّعني',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800)),
                      ),
                      Icon(Icons.chevron_right_rounded,
                          color: Colors.white, size: 34),
                    ],
                  ),
                ),
              ),
            if (subBand != null)
              for (final id in subIds)
                SubSectionEntryTile(id: id, band: subBand!),
            if (qaida) const QaidaEntryTile(),
            // ألعاب العربية صفّ واحد من بطاقات صغيرة، فتظهر الدروس في أول الشاشة.
            if (qaida)
              _GamesRow(tiles: [
                const TraceEntryTile(compact: true),
                const BalloonEntryTile(compact: true),
                if (sentences) const SentenceEntryTile(compact: true),
                if (wordSearch) const WordSearchEntryTile(compact: true),
              ])
            else if (sentences && wordSearch)
              const _GamesRow(tiles: [
                SentenceEntryTile(compact: true),
                WordSearchEntryTile(compact: true),
              ])
            else if (sentences)
              const SentenceEntryTile()
            else if (wordSearch)
              const WordSearchEntryTile(),
            if (cards)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Tactile(
                  tapKey: const Key('open_adhkar_cards'),
                  color: color ?? AppColors.navy,
                  onTap: () => context.push('/adhkar-cards'),
                  child: const Row(
                    children: [
                      Icon3D('adhkar', size: 48),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text('بطاقات أذكاري',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800)),
                      ),
                      Icon(Icons.chevron_right_rounded,
                          color: Colors.white, size: 34),
                    ],
                  ),
                ),
              ),
            for (var i = 0; i < lessons.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: lessons[i].textFreeForChild
                    ? _IconTile(
                        lesson: lessons[i],
                        done: _isDone(ref, lessons[i]),
                        color: color,
                        onTap: () => _open(context, ref, lessons[i]),
                      )
                    : _TitleTile(
                        lesson: lessons[i],
                        number: i + 1,
                        done: _isDone(ref, lessons[i]),
                        color: color ?? AppColors.navy,
                        onTap: () => _open(context, ref, lessons[i]),
                      ),
              ),
          ],
        ));
  }
}

/// مدخل قسم فرعي داخل قسمه (8–14): «أحكام التجويد» و«وقفات تدبّر» في «قرآني»،
/// و«فقه عباداتي» في «صلاتي». لا يظهر إلا حين توجد دروسه في التطبيق، أي بعد أن
/// يعتمدها المراجع الشرعي، فيفتح قسمه.
class SubSectionEntryTile extends ConsumerWidget {
  const SubSectionEntryTile({super.key, required this.id, required this.band});

  final String id;
  final AgeBand band;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lessons = ref
            .watch(sectionLessonsProvider((section: id, band: band)))
            .valueOrNull ??
        const <Lesson>[];
    final s = findSection(id);
    if (lessons.isEmpty || s == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Tactile(
        tapKey: Key('open_$id'),
        color: s.color,
        onTap: () => context.push('/section/$id'),
        child: Row(
          children: [
            ExcludeSemantics(child: EmojiOrText(s.emoji, size: 40)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                  Text(lessonCount(lessons.length),
                      key: Key('${id}_count'),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: Colors.white, size: 34),
          ],
        ),
      ),
    );
  }
}

/// درس بعنوان مكتوب: رقمه في دائرة بلون القسم، ونجمة إن اكتمل.
class _TitleTile extends StatelessWidget {
  const _TitleTile({
    required this.lesson,
    required this.number,
    required this.done,
    required this.color,
    required this.onTap,
  });

  final Lesson lesson;
  final int number;
  final bool done;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tactile(
        tapKey: Key('lesson_${lesson.id}'),
        color: Colors.white,
        gradient: false,
        radius: 24,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: done ? AppColors.gold : null,
        onTap: onTap,
        child: Row(
          children: [
            IconBubble(
              color: color,
              size: 48,
              shine: 0,
              child: Text(displayDigits(number),
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WholeWords(lesson.title,
                      style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                  if (lesson.subtitle != null)
                    Text(lesson.subtitle!,
                        style: TextStyle(
                            color: AppColors.navy.withValues(alpha: 0.72),
                            fontSize: 16,
                            fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            done
                ? const Icon3D('star', size: 38)
                : Icon(Icons.play_circle_fill_rounded, size: 40, color: color),
          ],
        ),
      );
}

/// بلاطة أيقونة كبيرة بلا نص مكتوب (للبراعم). الاسم متاح لقارئ الشاشة فقط.
class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.lesson,
    required this.done,
    required this.onTap,
    this.color,
  });

  final Lesson lesson;
  final bool done;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: lesson.title,
      child: Tactile(
        tapKey: Key('lesson_${lesson.id}'),
        color: Colors.white,
        gradient: false,
        radius: 28,
        padding: EdgeInsets.zero,
        border: done ? AppColors.gold : color,
        onTap: onTap,
        child: SizedBox(
          width: double.infinity,
          height: 120,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(
                child: EmojiOrText(lesson.icon ?? '🎧', size: 64),
              ),
              if (done)
                const PositionedDirectional(
                  end: 16,
                  child: Icon3D('star', size: 44),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// مداخل ألعاب العربية صفًّا واحدًا من بطاقات صغيرة. أربع بطاقات تضيق على
/// الهاتف الصغير جدًّا (أقل من 72 لكل بطاقة) وعلى الخط الكبير، فتصير صفّين من
/// اثنتين.
class _GamesRow extends StatelessWidget {
  const _GamesRow({required this.tiles});

  final List<Widget> tiles;

  static const _gap = 10.0;

  Widget _row(List<Widget> ws) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < ws.length; i++) ...[
            if (i > 0) const SizedBox(width: _gap),
            Expanded(child: ws[i]),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: LayoutBuilder(builder: (context, box) {
          final n = tiles.length;
          final each = (box.maxWidth - _gap * (n - 1)) / n;
          if (n < 4 || each >= max(72, 54 * textGrowth(context))) {
            return _row(tiles);
          }
          return Column(
            children: [
              _row(tiles.sublist(0, 2)),
              const SizedBox(height: _gap),
              _row(tiles.sublist(2)),
            ],
          );
        }),
      );
}
