import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/paused_content.dart';
import '../../core/widgets/tactile.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/story.dart';

const _ink = Color(0xFF2C3E6B);

/// رفّ القصص في الرئيسية: لا يظهر إلا إن وُجدت قصص معتمدة لفئة الطفل.
class StoriesShelf extends ConsumerWidget {
  const StoriesShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final band = ref.watch(selectedChildProvider).valueOrNull?.band();
    if (band == null) return const SizedBox.shrink();
    final list = ref.watch(storiesProvider(band)).valueOrNull ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Tactile(
        tapKey: const Key('open_stories'),
        color: const Color(0xFF3C6E9E),
        onTap: () => context.push('/stories'),
        child: Row(
          children: [
            _CoverFan(stories: list),
            const SizedBox(width: 12),
            Expanded(
              child: Text('قصص مصوّرة (${displayDigits(list.length)})',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800)),
            ),
            const Icon(Icons.chevron_left_rounded,
                color: Colors.white, size: 34),
          ],
        ),
      ),
    );
  }
}

/// قائمة القصص. [drafts] للمراجع: تعرض المسودات أيضًا مع علامة «مسودة».
class StoriesScreen extends ConsumerWidget {
  const StoriesScreen({super.key, this.drafts = false});

  final bool drafts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final band =
        ref.watch(selectedChildProvider).valueOrNull?.band() ?? AgeBand.atfal;
    final stories = drafts
        ? ref.watch(allStoriesProvider)
        : ref.watch(storiesProvider(band));
    return Scaffold(
      appBar:
          AppBar(title: Text(drafts ? 'القصص (معاينة المراجع)' : 'قصص مصوّرة')),
      body: stories.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذّر تحميل القصص\n$e')),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            if (drafts)
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: Text(
                  'المسودات لا تظهر للأطفال حتى يوافق المراجع الشرعي عليها. '
                  'نص الآيات يُعرض من المصحف بالمرجع، والسرد هو ما يحتاج المراجعة.',
                  style: TextStyle(fontSize: 15, height: 1.6),
                ),
              ),
            for (final s in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Tactile(
                  tapKey: Key('story_${s.id}'),
                  color: Colors.white,
                  border: const Color(0xFFE3DCCB),
                  gradient: false,
                  onTap: () => context.push('/story/${s.id}'),
                  child: Row(
                    children: [
                      _Cover(story: s),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.title,
                                style: const TextStyle(
                                    color: AppColors.navy,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800)),
                            Text('${displayDigits(s.scenes.length)} مشاهد',
                                style: TextStyle(
                                    color:
                                        AppColors.navy.withValues(alpha: 0.6),
                                    fontSize: 14)),
                          ],
                        ),
                      ),
                      if (!s.contentVerified) const _DraftChip(),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// أغلفة أول تلات قصص مرسومة فوق بعض على رفّ الرئيسية (أو 📚 لو مفيش رسوم).
class _CoverFan extends StatelessWidget {
  const _CoverFan({required this.stories});

  final List<Story> stories;

  @override
  Widget build(BuildContext context) {
    final covers = [
      for (final s in stories)
        if (s.scenes.first.image case final image?) image,
    ].take(3).toList();
    if (covers.isEmpty) return const EmojiOrText('📚', size: 40);
    return SizedBox(
      key: const Key('stories_fan'),
      width: 56 + 18.0 * (covers.length - 1),
      height: 50,
      child: Stack(
        children: [
          // الأولى فوق الكل وأقرب للبداية.
          for (var i = covers.length - 1; i >= 0; i--)
            PositionedDirectional(
              start: 18.0 * i,
              top: 5,
              child: Transform.rotate(
                angle: (i - 1) * 0.09,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 6,
                          offset: const Offset(0, 2)),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(covers[i],
                        width: 52,
                        height: 39,
                        cacheWidth: 156,
                        fit: BoxFit.cover),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// غلاف القصة في القائمة: أول مشهد مرسوم، أو أيقونتها لو بلا رسوم.
class _Cover extends StatelessWidget {
  const _Cover({required this.story});

  final Story story;

  @override
  Widget build(BuildContext context) {
    final image = story.scenes.first.image;
    if (image == null) return EmojiOrText(story.icon, size: 40);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.asset(image,
          key: Key('story_cover_${story.id}'),
          width: 88,
          height: 66,
          cacheWidth: 264,
          fit: BoxFit.cover),
    );
  }
}

class _DraftChip extends StatelessWidget {
  const _DraftChip();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFE3B3),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text('مسودة',
            style: TextStyle(
                color: Color(0xFF8A5A00),
                fontSize: 13,
                fontWeight: FontWeight.w800)),
      );
}

/// القصة: مشهد في كل صفحة، والعبرة في الصفحة الأخيرة.
class StoryScreen extends ConsumerStatefulWidget {
  const StoryScreen({super.key, required this.storyId});

  final String storyId;

  @override
  ConsumerState<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends ConsumerState<StoryScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) => _pages.animateToPage(i,
      duration: const Duration(milliseconds: 350), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    if (ref.watch(pausedStoriesProvider).contains(widget.storyId)) {
      return const PausedContentScreen();
    }
    final story = ref.watch(storyProvider(widget.storyId));
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8EA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(story.valueOrNull?.title ?? ''),
      ),
      body: story.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('تعذّر تحميل القصة\n$e')),
        data: (s) {
          final total = s.scenes.length + 1;
          return Column(
            children: [
              if (!s.contentVerified)
                Container(
                  key: const Key('story_draft_banner'),
                  width: double.infinity,
                  color: const Color(0xFFFFE3B3),
                  padding: const EdgeInsets.all(8),
                  child: const Text('مسودة بانتظار المراجع الشرعي',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Color(0xFF8A5A00),
                          fontWeight: FontWeight.w800)),
                ),
              Expanded(
                child: PageView(
                  key: const Key('story_pages'),
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [
                    for (var i = 0; i < s.scenes.length; i++)
                      _SceneView(scene: s.scenes[i], index: i),
                    _EndView(story: s),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                child: Row(
                  children: [
                    _NavButton(
                      key: const Key('story_prev'),
                      icon: Icons.arrow_back_rounded,
                      onTap: _page > 0 ? () => _go(_page - 1) : null,
                    ),
                    Expanded(
                      child: Text(
                        '${displayDigits(_page + 1)} من ${displayDigits(total)}',
                        key: const Key('story_counter'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: _ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w800),
                      ),
                    ),
                    _NavButton(
                      key: const Key('story_next'),
                      icon: Icons.arrow_forward_rounded,
                      onTap: _page < total - 1 ? () => _go(_page + 1) : null,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({super.key, required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        opacity: onTap == null ? 0.3 : 1,
        duration: const Duration(milliseconds: 200),
        child: Tactile(
          color: AppColors.gold,
          radius: 30,
          padding: const EdgeInsets.all(14),
          onTap: onTap,
          child: Icon(icon, color: Colors.white, size: 32),
        ),
      );
}

class _SceneView extends StatelessWidget {
  const _SceneView({required this.scene, required this.index});

  final StoryScene scene;
  final int index;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: Key('story_scene_$index'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (scene.image != null)
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: const Color(0xFFE8D9B5), width: 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(29),
                  child: Image.asset(scene.image!,
                      key: Key('story_image_$index'), fit: BoxFit.cover),
                ),
              ),
            )
          else
            Container(
              height: 220,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFBFE3F5), Color(0xFFFDF1D8)],
                ),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: const Color(0xFFE8D9B5), width: 3),
              ),
              alignment: Alignment.center,
              child: PopIn(child: EmojiOrText(scene.emoji, size: 110)),
            ),
          if (scene.narration != null) ...[
            const SizedBox(height: 18),
            Text(scene.narration!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: _ink,
                    fontSize: 22,
                    height: 1.7,
                    fontWeight: FontWeight.w700)),
          ],
          if (scene.ayah != null) ...[
            const SizedBox(height: 16),
            _AyahBox(ref: scene.ayah!),
          ],
        ],
      ),
    );
  }
}

/// الآيات تُجلب من مصدر القرآن بالمرجع، ولا تُكتب في ملف القصة.
class _AyahBox extends ConsumerWidget {
  const _AyahBox({required this.ref});

  final AyahRef ref;

  @override
  Widget build(BuildContext context, WidgetRef wref) {
    final surah = wref.watch(surahProvider(ref.surah));
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF3ECDC),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: surah.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Text('تعذّر تحميل الآيات، تحقق من الاتصال',
            textAlign: TextAlign.center),
        data: (s) {
          final ayahs = [
            for (final a in s.ayahs)
              if (a.numberInSurah >= ref.from && a.numberInSurah <= ref.to) a,
          ];
          return Column(
            children: [
              Text(
                ayahs
                    .map((a) => '${a.text} ﴿${displayDigits(a.numberInSurah)}﴾')
                    .join(' '),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: const TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: 23,
                    height: 2.1,
                    color: _ink),
              ),
              const SizedBox(height: 6),
              Text(
                '${s.name} '
                '${displayDigits(ref.from)}${ref.to > ref.from ? '–${displayDigits(ref.to)}' : ''}',
                style: TextStyle(
                    color: _ink.withValues(alpha: 0.6),
                    fontSize: 14,
                    fontWeight: FontWeight.w700),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EndView extends StatelessWidget {
  const _EndView({required this.story});

  final Story story;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const Key('story_end'),
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const ConfettiBurst(child: Mascot(size: 170, pose: MascotPose.clap)),
          const SizedBox(height: 12),
          const Text('انتهت القصة',
              style: TextStyle(
                  color: _ink, fontSize: 26, fontWeight: FontWeight.w800)),
          if (story.lesson != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text(story.lesson!,
                  key: const Key('story_lesson'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: _ink,
                      fontSize: 20,
                      height: 1.7,
                      fontWeight: FontWeight.w700)),
            ),
          ],
          const SizedBox(height: 10),
          Text(story.sourceNote,
              textAlign: TextAlign.center,
              style:
                  TextStyle(color: _ink.withValues(alpha: 0.55), fontSize: 13)),
          const SizedBox(height: 18),
          Tactile(
            tapKey: const Key('story_done'),
            color: AppColors.leaf,
            onTap: () => Navigator.of(context).maybePop(),
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 14),
            child: const Text('تمام',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
