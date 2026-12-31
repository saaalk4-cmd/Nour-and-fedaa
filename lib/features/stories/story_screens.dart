import 'dart:async';
import 'dart:math';

import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/from_the_start.dart';
import '../../core/widgets/more_below.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/page_turner.dart';
import '../../core/widgets/paused_content.dart';
import '../../core/widgets/picture_and_words.dart';
import '../../core/widgets/read_along_text.dart';
import '../../core/widgets/sound_ring.dart';
import '../../core/widgets/speak_button.dart';
import '../../core/widgets/surah_missing.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/when_ready.dart';
import '../../core/widgets/whole_words.dart';
import '../../data/lesson_audio.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../data/quran/quran_player.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/halfway.dart';
import '../../domain/read_along.dart';
import '../../domain/story.dart';
import '../../domain/story_shelf.dart';
import '../listening/listening_tile.dart';
import 'story_cover.dart';

const _ink = Color(0xFF2C3E6B);

/// رفّ القصص في الرئيسية: لا يظهر إلا إن وُجدت قصص معتمدة لفئة الطفل.
/// لوحة من مشهد قصة مرسومة، وعليها أغلفة القصص كأنها كتب على رفّ.
class StoriesShelf extends ConsumerWidget {
  const StoriesShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final band = ref.watch(selectedChildProvider).valueOrNull?.band();
    if (band == null) return const SizedBox.shrink();
    final list = ref.watch(storiesProvider(band)).valueOrNull ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    final backdrop = [
      for (final s in list)
        if (s.scenes.length > 1 && s.scenes[1].image != null) s.scenes[1].image!
    ].firstOrNull;
    const blue = Color(0xFF2F5F9E);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Tactile(
        tapKey: const Key('open_stories'),
        color: blue,
        border: Colors.white.withValues(alpha: 0.85),
        gradient: false,
        padding: EdgeInsets.zero,
        onTap: () => context.push('/stories'),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 108),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (backdrop != null)
                  Positioned.fill(
                    child: Image.asset(backdrop,
                        fit: BoxFit.cover,
                        cacheWidth: 720,
                        excludeFromSemantics: true,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                  ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.centerStart,
                        end: AlignmentDirectional.centerEnd,
                        colors: [
                          blue.withValues(alpha: 0.95),
                          blue.withValues(alpha: 0.7),
                          blue.withValues(alpha: 0.05),
                        ],
                        stops: const [0, 0.5, 1],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('قصص مصوّرة (${displayDigits(list.length)})',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800)),
                            Text('نقرأ ونتعلّم العبرة',
                                style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      _CoverFan(stories: list),
                    ],
                  ),
                ),
              ],
            ),
          ),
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
    final kid = ref.watch(selectedChildProvider).valueOrNull;
    final band = kid?.band() ?? AgeBand.atfal;
    // ما أتمّه الطفل: علامة على غلافه (لا علامات في معاينة المراجع).
    final shelf = kid == null || drafts
        ? const StoryShelf()
        : ref.watch(storyShelfProvider(kid.id)).valueOrNull ??
            const StoryShelf();
    final stories = drafts
        ? ref.watch(allStoriesProvider)
        : ref.watch(storiesProvider(band));
    return Scaffold(
      appBar: AppBar(
          title: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(drafts ? 'القصص (معاينة المراجع)' : 'قصص مصوّرة'))),
      // باب «ركن الاستماع» فوق القصص فلا يأتي بعدها، ومعها علامات ما أتمّه.
      body: WhenReady(
          data: [
            if (!drafts) listeningShelfProvider,
            if (kid != null && !drafts) storyShelfProvider(kid.id),
          ],
          child: LayoutBuilder(
              builder: (context, box) => stories.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, __) => NotRead(forParents: drafts),
                    data: (list) {
                      // أقسام الرفّ بترتيبها، وكل قسم بقصصه بترتيبها فيه.
                      final groups = [
                        for (final c in StoryCollection.values)
                          (c, c.storiesOf(list)),
                      ].where((g) => g.$2.isNotEmpty);
                      const gap = 14.0;
                      final width = (box.maxWidth - 32 - gap) / 2;
                      return CustomScrollView(
                        slivers: [
                          if (drafts)
                            const SliverPadding(
                              padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                              sliver: SliverToBoxAdapter(
                                child: Text(
                                  'المسودات لا تظهر للأطفال حتى يوافق المراجع الشرعي عليها. '
                                  'نص الآيات يُعرض من المصحف بالمرجع، والسرد هو ما يحتاج المراجعة.',
                                  style: TextStyle(fontSize: 15, height: 1.6),
                                ),
                              ),
                            )
                          else
                            const SliverToBoxAdapter(
                                child: ListeningTile(
                                    margin:
                                        EdgeInsets.fromLTRB(16, 16, 16, 0))),
                          for (final (c, group) in groups) ...[
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                              sliver: SliverToBoxAdapter(
                                  child: _GroupHeader(
                                      collection: c, count: group.length)),
                            ),
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                              sliver: SliverGrid(
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 16,
                                  crossAxisSpacing: gap,
                                  mainAxisExtent: _StoryCard.heightFor(
                                      context, group, width),
                                ),
                                delegate: SliverChildListDelegate([
                                  for (final s in group)
                                    _StoryCard(story: s, read: shelf.has(s.id)),
                                ]),
                              ),
                            ),
                          ],
                          SliverPadding(
                              padding: const EdgeInsets.only(bottom: 24)
                                  .clearOfSystemBar(context)),
                        ],
                      );
                    },
                  ))),
    );
  }
}

/// عنوان قسم على رفّ القصص: رمزه واسمه وعدد قصصه.
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.collection, required this.count});

  final StoryCollection collection;
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Row(
          key: Key('story_group_${collection.name}'),
          children: [
            EmojiOrText(collection.icon, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Text(collection.label,
                  style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 21,
                      fontWeight: FontWeight.w800)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.navy.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(displayDigits(count),
                  key: Key('story_group_count_${collection.name}'),
                  semanticsLabel: 'عدد القصص ${displayDigits(count)}',
                  style: TextStyle(
                      color: AppColors.navy.withValues(alpha: 0.75),
                      fontSize: 15,
                      fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
}

/// بطاقة قصة على الرفّ: غلاف كبير فوق، والعنوان وعدد المشاهد تحته.
class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.story, this.read = false});

  final Story story;

  /// أتمّها الطفل من قبل.
  final bool read;

  static const _padding = 8.0;
  static const _titleSize = 17.0;
  static const _titleLine = 1.25;
  static const _title = TextStyle(
      color: AppColors.navy,
      fontSize: _titleSize,
      height: _titleLine,
      fontWeight: FontWeight.w800);
  static const _count = TextStyle(fontSize: 13);

  /// ارتفاع بطاقات [stories] بعرض [width]: الغلاف كما هو مهما كبر الخط، وتحته
  /// أطول أسمائها كاملًا.
  static double heightFor(
      BuildContext context, List<Story> stories, double width) {
    final inside = width - 2 * (_padding + Tactile.borderWidth);
    final title = stories
        .map((s) => textHeight(context, s.title, _title, inside))
        .reduce(max);
    final count = textHeight(context, '0', _count, inside);
    // في الحجم العادي: سطران للاسم وسطر لعدد المشاهد.
    final usual = 2 * _titleSize * _titleLine +
        textHeight(context, '0', _count, inside, scaler: TextScaler.noScaling);
    return width / 0.8 + max(0, title + count - usual);
  }

  @override
  Widget build(BuildContext context) => Tactile(
        tapKey: Key('story_${story.id}'),
        color: Colors.white,
        border: const Color(0xFFE3DCCB),
        gradient: false,
        padding: const EdgeInsets.all(_padding),
        onTap: () => context.push('/story/${story.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  StoryCover(story: story),
                  if (!story.contentVerified)
                    const PositionedDirectional(
                        top: 6, start: 6, child: _DraftChip()),
                  if (read)
                    PositionedDirectional(
                        top: 6,
                        end: 6,
                        child: _ReadMark(key: Key('story_read_${story.id}'))),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(story.title, style: _title),
            Text('${displayDigits(story.scenes.length)} مشاهد',
                style: _count.copyWith(
                    color: AppColors.navy.withValues(alpha: 0.7))),
          ],
        ),
      );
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

/// علامة القصة التي أتمّها الطفل: دائرة خضراء فيها ✓.
class _ReadMark extends StatelessWidget {
  const _ReadMark({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'قرأتها',
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AppColors.leaf,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: [
              BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.2),
                  blurRadius: 4,
                  offset: const Offset(0, 2)),
            ],
          ),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 18),
        ),
      );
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
  int _page = 0;
  late final _pages = PageController(initialPage: _page);

  /// فُتحت القصة من حيث خرج منها الطفل اليوم، ولم يقلّب بعد: له أن يبدأها من
  /// أولها.
  bool _resumed = false;

  /// «اقرأ لي»: الراوي يقرأ كل صفحة حين تُفتح. يبدأ مفعّلًا لمن هم دون
  /// الثامنة؛ والأكبر يقرأ بنفسه، ومعه زر في الأعلى وسماعة على كل رسمة.
  bool? _readAloud;
  bool _started = false;

  /// طال انتظار آية الصفحة الأولى: تفتح القصة بدونها.
  bool _verseIsLate = false;
  Timer? _patience;

  /// الطفل الذي يقرأ (null = لا طفل مختار، كمعاينة المراجع).
  Child? _kid;
  late final LessonAudio _audio;
  late final QuranPlayer _quran;

  /// القراءة مع الراوي: الصفحة التي يقرؤها الآن، والكلمة التي ينطقها فيها.
  Story? _story;
  int? _speaking;
  int _word = -1;

  /// يزيد مع كل مقطع أو إسكات، فلا يُطفئ مقطعٌ قديم انتهى تلوينَ الجديد.
  int _clipRun = 0;
  StreamSubscription<Duration>? _progress;

  @override
  void initState() {
    super.initState();
    _audio = ref.read(lessonAudioProvider);
    _quran = ref.read(quranPlayerProvider);
    if (_audio case final AudioProgress p) {
      _progress = p.position.listen(_onPosition);
    }
  }

  @override
  void dispose() {
    _patience?.cancel();
    _progress?.cancel();
    _audio.stop();
    _quran.stop();
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) => _pages.animateToPage(i,
      duration: const Duration(milliseconds: 350), curve: Curves.easeOut);

  /// صوت الصفحة: مشهد، أو صفحة النهاية بعبرتها.
  String? _clip(Story s, int page) =>
      page < s.scenes.length ? s.scenes[page].audio : s.endAudio;

  /// توقيت كلمات الصفحة في صوتها.
  List<int>? _marks(Story s, int page) =>
      page < s.scenes.length ? s.scenes[page].audioMarks : s.endAudioMarks;

  void _say(Story s, int page) {
    _quran.stop();
    final clip = _clip(s, page);
    if (clip == null) {
      _hush();
      return;
    }
    final run = ++_clipRun;
    setState(() {
      _story = s;
      _speaking = page;
      _word = -1;
    });
    _audio.playAsset(clip).then((_) {
      if (mounted && run == _clipRun) _clearWord();
    });
  }

  /// يسكت الراوي ويطفئ تلوين الكلمات.
  Future<void> _hush() {
    _clipRun++;
    _clearWord();
    return _audio.stop();
  }

  void _clearWord() {
    if (_speaking == null && _word == -1) return;
    setState(() {
      _speaking = null;
      _word = -1;
    });
  }

  /// تتلوّن الكلمة التي ينطقها الراوي الآن.
  void _onPosition(Duration d) {
    final s = _story, page = _speaking;
    if (!mounted || s == null || page == null) return;
    final marks = _marks(s, page);
    if (marks == null) return;
    // سبق خفيف: تتلوّن الكلمة مع أول صوتها لا بعده.
    final w = wordAt(marks, d.inMilliseconds + 80);
    if (w != _word) setState(() => _word = w);
  }

  /// الكلمة الملوّنة في صفحة [page] (-1 = لا شيء).
  int _wordOn(int page) => _speaking == page ? _word : -1;

  /// وصل الطفل لصفحة النهاية: القصة على رفّ «قرأتها» (المعتمدة فقط).
  Future<void> _finish(Story s) async {
    final kid = _kid;
    if (kid == null || !s.contentVerified) return;
    final settings = ref.read(settingsRepositoryProvider);
    final key = StoryShelf.key(kid.id);
    final shelf = StoryShelf.decode(await settings.read(key));
    await settings.write(key, shelf.add(s.id).encode());
    if (mounted) ref.invalidate(storyShelfProvider(kid.id));
  }

  void _onPage(Story s, int i) {
    setState(() {
      _page = i;
      _resumed = false;
    });
    _askForVerses(s);
    final end = i == s.scenes.length;
    if (end) _finish(s);
    if (s.contentVerified) {
      keepPlace(ref.app, Halfway.story(s.id), i == 0 || end ? null : Stop(i));
    }
    if (_readAloud ?? false) {
      _say(s, i);
    } else {
      _hush();
      _quran.stop();
    }
  }

  void _toggleReadAloud(Story s) {
    final on = !(_readAloud ?? false);
    setState(() => _readAloud = on);
    if (on) {
      _say(s, _page);
    } else {
      _hush();
    }
  }

  /// آيات القصة كلها تُطلب من أولها، فلا تنتظر صفحةٌ آيتها، وتبقى لمن انقطع عنه
  /// الإنترنت بعدها. وما لم يصل يُطلب من جديد مع كل صفحة.
  void _askForVerses(Story s) {
    final surahs = {
      for (final scene in s.scenes)
        if (scene.ayah case final at?) at.surah,
    };
    for (final n in surahs) {
      final surah = surahProvider(n);
      if (ref.read(surah) case AsyncValue(hasError: true, isLoading: false)) {
        ref.invalidate(surah);
      }
      ref.read(surah);
    }
  }

  /// أول مرة تتوفر فيها القصة وفئة الطفل وموضعه منها: نقرر «اقرأ لي» ونقرأ له
  /// الصفحة.
  void _startOnce(Story s, AsyncValue<Child?> child) {
    if (_started) return;
    if (_patience == null) {
      _patience =
          Timer(WhenReady.usual, () => setState(() => _verseIsLate = true));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _askForVerses(s);
      });
    }
    final kept = ref.watch(savedForChildProvider(Halfway.key));
    if (child.isLoading || kept.isLoading) return;
    final left = Halfway.decode(kept.valueOrNull?.$2, DateTime.now())
        .of(Halfway.story(s.id));
    final resumed = left != null && left.step < s.scenes.length;
    final page = resumed ? left.step : 0;
    // آيتها محفوظة على الهاتف غالبًا، وتُقرأ في لحظة: تفتح الصفحة وهي فيها،
    // وتنتظر الآتية من الإنترنت قليلًا كما تنتظر كل صفحة.
    if (s.scenes[page].ayah case final at?
        when !_verseIsLate && ref.watch(surahProvider(at.surah)).isLoading) {
      return;
    }
    _patience?.cancel();
    _started = true;
    _page = page;
    _resumed = resumed;
    final band = child.valueOrNull?.band();
    _readAloud =
        s.narrated && (band == null || band.index <= AgeBand.atfal.index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _readAloud!) _say(s, _page);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(pausedStoriesProvider).contains(widget.storyId)) {
      return const PausedContentScreen.story();
    }
    final story = ref.watch(storyProvider(widget.storyId));
    final child = ref.watch(selectedChildProvider);
    _kid = child.valueOrNull;
    final loaded = story.valueOrNull;
    if (loaded != null) _startOnce(loaded, child);
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8EA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        toolbarHeight: twoLineBar(context),
        title: _BarTitle(loaded?.title ?? ''),
        actions: [
          if (loaded != null && loaded.narrated)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(0, 4, 12, 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _ReadAloudToggle(
                  on: _readAloud ?? false,
                  onTap: () => _toggleReadAloud(loaded),
                ),
              ),
            ),
        ],
      ),
      body: story.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const NotRead(),
        data: (s) {
          if (!_started) {
            return const Center(child: CircularProgressIndicator());
          }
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
                  onPageChanged: (i) => _onPage(s, i),
                  children: [
                    for (var i = 0; i < s.scenes.length; i++)
                      _SceneView(
                        scene: s.scenes[i],
                        index: i,
                        palette: StoryCover.paletteFor(s),
                        word: _wordOn(i),
                        onSpeak:
                            s.scenes[i].audio == null ? null : () => _say(s, i),
                        beforeAyah: _hush,
                      ),
                    // «القصة التالية» فوق زر «تم»، فلا تأتي بعده.
                    WhenReady(
                        data: [
                          if (_kid case final kid? when s.contentVerified) ...[
                            storyShelfProvider(kid.id),
                            storiesProvider(kid.band()),
                          ],
                        ],
                        child: _EndView(
                          story: s,
                          word: _wordOn(s.scenes.length),
                          onSpeak: s.endAudio == null
                              ? null
                              : () => _say(s, s.scenes.length),
                        )),
                  ],
                ),
              ),
              _PageDots(count: total, current: _page),
              PageTurner(
                name: 'story',
                page: _page,
                count: total,
                label: '${displayDigits(_page + 1)} من ${displayDigits(total)}',
                onGo: _go,
                child: _resumed
                    ? FromTheStart(onTap: () => _pages.jumpToPage(0))
                    : null,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// اسم القصة في الشريط: كاملًا ولو في سطرين، بأكبر خط يتسع له الشريط.
class _BarTitle extends StatelessWidget {
  const _BarTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Container(
        height: twoLineBar(context),
        padding: const EdgeInsets.only(bottom: 2),
        child: Center(
          widthFactor: 1,
          // السطران متقاربان، وفوق أولهما مكان همزة «أ»، وتحت آخرهما ذيل «ي».
          child: DefaultTextStyle.merge(
            textHeightBehavior:
                const TextHeightBehavior(applyHeightToFirstAscent: false),
            child: LayoutBuilder(
                builder: (context, box) => Text(title,
                    textAlign: TextAlign.center,
                    softWrap: true,
                    overflow: TextOverflow.visible,
                    style: styleToFill(context, title,
                        const TextStyle(fontSize: 22, height: 1.2), box))),
          ),
        ),
      );
}

/// مفتاح «اقرأ لي» في أعلى القصة: ذهبي حين يقرأ الراوي.
class _ReadAloudToggle extends StatelessWidget {
  const _ReadAloudToggle({required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        toggled: on,
        label: 'اقرأ لي',
        excludeSemantics: true,
        // excludeSemantics يحذف نقرة Tactile، فنعيدها لقارئ الشاشة.
        onTap: onTap,
        child: Center(
          child: Tactile(
            tapKey: const Key('story_read_aloud'),
            color: on ? AppColors.gold : Colors.white,
            border: on ? null : const Color(0xFFE8D9B5),
            radius: 22,
            depth: 3,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            onTap: onTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                    size: 20, color: _ink),
                const SizedBox(width: 6),
                Text('اقرأ لي',
                    style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      );
}

Widget _glow(double size, double alpha) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: alpha),
      ),
    );

/// نقاط الصفحات: الحالية كبسولة ذهبية، وكل صفحة مقروءة نقطة ملوّنة.
class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == current ? 26 : 10,
                height: 10,
                decoration: BoxDecoration(
                  color: i == current
                      ? AppColors.gold
                      : i < current
                          ? AppColors.gold.withValues(alpha: 0.45)
                          : const Color(0xFFE3DCCB),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
          ],
        ),
      );
}

class _SceneView extends ConsumerStatefulWidget {
  const _SceneView({
    required this.scene,
    required this.index,
    required this.palette,
    this.word = -1,
    this.onSpeak,
    required this.beforeAyah,
  });

  final StoryScene scene;
  final int index;

  /// الكلمة التي ينطقها الراوي الآن من السرد (-1 = لا شيء).
  final int word;

  /// ألوان لوحة المشهد حين لا رسمة له (نفس ألوان غلاف القصة).
  final List<Color> palette;

  /// يعيد صوت الراوي لهذا المشهد (null = لا صوت له).
  final VoidCallback? onSpeak;

  /// يسكت الراوي قبل تلاوة آيات المشهد.
  final Future<void> Function() beforeAyah;

  @override
  ConsumerState<_SceneView> createState() => _SceneViewState();
}

class _SceneViewState extends ConsumerState<_SceneView> {
  /// ارتفاع اللوحة حين لا يزاحمها الكلام، وأصغر ما تبقى به واضحة.
  static const _most = 230.0, _least = 120.0;

  /// كلام الصفحة كله معروف حين فُتحت. والآية التي تصل بعدها لا تحرّك ما يقرؤه
  /// الطفل: تبقى اللوحة صغيرة من أول لحظة.
  bool? _known;

  @override
  Widget build(BuildContext context) {
    final scene = widget.scene, index = widget.index;
    final known = _known ??= switch (scene.ayah) {
      final at? => ref.watch(surahProvider(at.surah)).hasValue,
      null => true,
    };
    final drawn = scene.image != null;
    final picture = Stack(
      // passthrough: اللوحة تملأ ما يُعطى لها (لا تنكمش على محتواها).
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        drawn ? _drawing() : _panel(),
        if (widget.onSpeak != null)
          PositionedDirectional(
            end: 10,
            bottom: 10,
            child: SpeakButton(
              key: Key('story_speak_$index'),
              label: 'اسمع الراوي',
              size: 26,
              onTap: widget.onSpeak!,
            ),
          ),
      ],
    );
    final words =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (scene.narration != null)
        // السرد على ورقة بيضاء كصفحة كتاب.
        Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFEFE4CC)),
            boxShadow: [
              BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: ReadAlongText(scene.narration!,
              key: Key('story_text_$index'),
              word: widget.word,
              style: const TextStyle(
                  color: _ink,
                  fontSize: 22,
                  height: 1.7,
                  fontWeight: FontWeight.w700)),
        ),
      if (scene.narration != null && scene.ayah != null)
        const SizedBox(height: 16),
      if (scene.ayah != null)
        _AyahBox(at: scene.ayah!, before: widget.beforeAyah),
    ]);
    return LayoutBuilder(builder: (context, box) {
      // تابلت صغير بالعرض: الصورة بجانب الكلام كصفحتي كتاب، فلا يختفي تحتها.
      if (box.maxWidth > 520 && box.maxHeight < 460) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child:
                        SizedBox(height: drawn ? null : _most, child: picture)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: MoreBelow(
                  child: SingleChildScrollView(
                    key: Key('story_scene_$index'),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: words,
                  ),
                ),
              ),
            ],
          ),
        );
      }
      const padding = EdgeInsets.fromLTRB(20, 8, 20, 8);
      // الرسمة من القصة نفسها، فلا تصغر.
      final whole = drawn ? (box.maxWidth - padding.horizontal) * 3 / 4 : _most;
      return PictureAndWords(
        page: Key('story_scene_$index'),
        padding: padding,
        least: drawn ? whole : _least,
        most: drawn || known ? whole : _least,
        picture: picture,
        words: words,
      );
    });
  }

  Widget _drawing() => AspectRatio(
        aspectRatio: 4 / 3,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xFFE8D9B5), width: 3),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(29),
            child: Image.asset(widget.scene.image!,
                key: Key('story_image_${widget.index}'), fit: BoxFit.cover),
          ),
        ),
      );

  Widget _panel() {
    final palette = widget.palette;
    return Container(
      key: Key('story_panel_${widget.index}'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette,
        ),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
              color: shade(palette.last, -0.15).withValues(alpha: 0.4),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(top: -30, right: -20, child: _glow(130, 0.16)),
          Positioned(bottom: -40, left: -30, child: _glow(150, 0.12)),
          // الرمز يصغر مع لوحته.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  Colors.white.withValues(alpha: 0.55),
                  Colors.white.withValues(alpha: 0),
                ]),
              ),
              child: PopIn(child: EmojiOrText(widget.scene.emoji, size: 110)),
            ),
          ),
        ],
      ),
    );
  }
}

/// الآيات تُجلب من مصدر القرآن بالمرجع، ولا تُكتب في ملف القصة. وتُتلى بصوت
/// القارئ (تسجيل الشيخ محمد أيوب)، ولمسة ثانية توقفه.
class _AyahBox extends ConsumerStatefulWidget {
  const _AyahBox({required this.at, required this.before});

  final AyahRef at;

  /// يسكت الراوي أولًا.
  final Future<void> Function() before;

  @override
  ConsumerState<_AyahBox> createState() => _AyahBoxState();
}

class _AyahBoxState extends ConsumerState<_AyahBox> {
  /// التلاوة جارية، ثم سُمع صوتها.
  bool _playing = false;
  bool _sounding = false;
  int _run = 0;

  static const _verse = TextStyle(
      fontFamily: 'AmiriQuran', fontSize: 23, height: 2.1, color: _ink);

  Future<void> _tap(List<String> urls) async {
    final quran = ref.read(quranPlayerProvider);
    final run = ++_run;
    if (_playing) {
      setState(() => _playing = false);
      return quran.stop();
    }
    setState(() {
      _playing = true;
      _sounding = false;
    });
    await widget.before();
    if (!mounted || run != _run) return;
    await quran.playAll(urls, onAyah: (_) {
      if (mounted && run == _run && !_sounding) {
        setState(() => _sounding = true);
      }
    });
    if (mounted && run == _run) setState(() => _playing = false);
  }

  @override
  Widget build(BuildContext context) {
    final at = widget.at;
    final surah = ref.watch(surahProvider(at.surah));
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF3ECDC),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: surah.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => SurahMissing(at.surah,
            what: at.to > at.from ? 'الآيات' : 'الآية', inCard: true),
        data: (s) {
          final ayahs = [
            for (final a in s.ayahs)
              if (a.numberInSurah >= at.from && a.numberInSurah <= at.to) a,
          ];
          final urls = [for (final a in ayahs) a.audioUrl];
          return Column(
            children: [
              Text(
                ayahs
                    .map((a) => '${a.text} ﴿${displayDigits(a.numberInSurah)}﴾')
                    .join(' '),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: _verse,
              ),
              SizedBox(
                  height: roomForMarks(
                          context, [for (final a in ayahs) a.text], _verse, 6)
                      .bottom),
              Text(
                '${s.name} '
                '${displayDigits(at.from)}${at.to > at.from ? '–${displayDigits(at.to)}' : ''}',
                style: TextStyle(
                    color: _ink.withValues(alpha: 0.6),
                    fontSize: 14,
                    fontWeight: FontWeight.w700),
              ),
              if (ayahs.isNotEmpty) ...[
                const SizedBox(height: 10),
                Semantics(
                  container: true,
                  button: true,
                  label: _playing ? 'أوقف التلاوة' : 'استمع للآية بصوت القارئ',
                  excludeSemantics: true,
                  onTap: () => _tap(urls),
                  child: Tactile(
                    tapKey: const Key('story_ayah_play'),
                    color: AppColors.leaf,
                    radius: 22,
                    depth: 3,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    onTap: () => _tap(urls),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SoundRing(
                          waiting: _playing && !_sounding,
                          color: Colors.white,
                          stroke: 3,
                          child: Icon(
                              _playing
                                  ? Icons.stop_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 24),
                        ),
                        const SizedBox(width: 6),
                        Text(_playing ? 'أوقف التلاوة' : 'استمع للآية',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _EndView extends StatelessWidget {
  const _EndView({required this.story, this.word = -1, this.onSpeak});

  final Story story;

  /// الكلمة التي ينطقها الراوي الآن من العبرة (-1 = لا شيء).
  final int word;

  /// يعيد صوت العبرة (null = لا صوت لها).
  final VoidCallback? onSpeak;

  @override
  Widget build(BuildContext context) {
    return PictureAndWords(
      page: const Key('story_end'),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      least: 96,
      most: 170,
      gap: 12,
      picture: const Center(
        child: ConfettiBurst(
            child: FittedBox(child: Mascot(size: 170, pose: MascotPose.clap))),
      ),
      words: Column(
        children: [
          const Text('انتهت القصة',
              style: TextStyle(
                  color: _ink, fontSize: 26, fontWeight: FontWeight.w800)),
          if (onSpeak != null) ...[
            const SizedBox(height: 10),
            SpeakButton(
              key: const Key('story_lesson_speak'),
              label: 'اسمع العبرة',
              size: 26,
              onTap: onSpeak!,
            ),
          ],
          if (story.lesson != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: ReadAlongText(story.lesson!,
                  key: const Key('story_lesson'),
                  word: word,
                  style: const TextStyle(
                      color: _ink,
                      fontSize: 20,
                      height: 1.7,
                      fontWeight: FontWeight.w700)),
            ),
          ],
          const SizedBox(height: 10),
          Text(story.source,
              textAlign: TextAlign.center,
              style:
                  TextStyle(color: _ink.withValues(alpha: 0.75), fontSize: 13)),
          _NextStory(story: story),
          const SizedBox(height: 18),
          Tactile(
            tapKey: const Key('story_done'),
            color: AppColors.leaf,
            onTap: () => Navigator.of(context).maybePop(),
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 14),
            child: const Text('تم',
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

/// «القصة التالية» في صفحة النهاية: أول قصة بعدها على الرفّ لم يقرأها الطفل.
/// لا تظهر في معاينة المسودات، ولا لمن قرأ القصص كلها.
class _NextStory extends ConsumerWidget {
  const _NextStory({required this.story});

  final Story story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kid = ref.watch(selectedChildProvider).valueOrNull;
    final band = kid?.band();
    if (kid == null || band == null || !story.contentVerified) {
      return const SizedBox.shrink();
    }
    final shelf = ref.watch(storyShelfProvider(kid.id)).valueOrNull;
    final stories = ref.watch(storiesProvider(band)).valueOrNull;
    if (shelf == null || stories == null) return const SizedBox.shrink();
    final next = shelf.nextAfter(story.id, StoryCollection.onShelf(stories));
    if (next == null) return const SizedBox.shrink();
    void open() => context.pushReplacement('/story/${next.id}');
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Semantics(
        container: true,
        button: true,
        label: 'القصة التالية، ${next.title}',
        excludeSemantics: true,
        // excludeSemantics يحذف نقرة Tactile، فنعيدها لقارئ الشاشة.
        onTap: open,
        child: Tactile(
          tapKey: const Key('story_next_up'),
          color: Colors.white,
          border: const Color(0xFFE3DCCB),
          gradient: false,
          padding: const EdgeInsets.all(10),
          onTap: open,
          child: Row(
            children: [
              SizedBox(width: 62, height: 62, child: _miniCover(next)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('القصة التالية',
                        style: TextStyle(
                            color: _ink.withValues(alpha: 0.65),
                            fontSize: 14,
                            fontWeight: FontWeight.w700)),
                    WholeWords(next.title,
                        key: const Key('story_next_up_title'),
                        style: const TextStyle(
                            color: _ink,
                            fontSize: 18,
                            height: 1.3,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded,
                  color: AppColors.deepGold, size: 28),
            ],
          ),
        ),
      ),
    );
  }

  /// غلاف صغير: رسمة أول مشهد، أو رمز القصة على ألوانها.
  Widget _miniCover(Story s) {
    final image = s.scenes.first.image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: image != null
          ? Image.asset(image, cacheWidth: 186, fit: BoxFit.cover)
          : DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: StoryCover.paletteFor(s),
                ),
              ),
              child: Center(child: EmojiOrText(s.icon, size: 38)),
            ),
    );
  }
}
