import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/boot/boot_screen.dart';
import '../../features/home/garden_screen.dart';
import '../../features/coloring/coloring_screens.dart';
import '../../domain/coloring.dart';
import '../../features/adhkar/adhkar_cards_screen.dart';
import '../../features/stories/story_screens.dart';
import '../../features/trace/trace_screens.dart';
import '../../features/play/balloon_screen.dart';
import '../../features/play/sentence_screen.dart';
import '../../features/play/word_screen.dart';
import '../../features/play/word_search_screen.dart';
import '../../features/play/memory_screen.dart';
import '../../features/home/prayer_card.dart';
import '../../features/listening/listening_screen.dart';
import '../../features/hifz/hifz_seals_screen.dart';
import '../../features/hifz/hifz_sky_screen.dart';
import '../../features/hifz/surah_practice_screen.dart';
import '../../features/recite/recite_screen.dart';
import '../../features/ramadan/ramadan_screen.dart';
import '../../features/qaida/qaida_screens.dart';
import '../../domain/qaida.dart';
import '../../features/review/review_today_screen.dart';
import '../../features/parent/questions_screen.dart';
import '../../features/teen/ask_parent_screen.dart';
import '../../features/teen/goal_journal_screens.dart';
import '../../features/home/achievements_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/home/section_screen.dart';
import '../../features/home/who_learns_screen.dart';
import '../../features/lesson/lesson_screen.dart';
import '../../features/session/course_map_screen.dart';
import '../../features/session/session_screen.dart';
import '../../features/onboarding/account_screen.dart';
import '../../features/onboarding/add_child_screen.dart';
import '../../features/onboarding/band_confirm_screen.dart';
import '../../features/onboarding/level_check_screen.dart';
import '../../features/onboarding/level_intro_screen.dart';
import '../../features/onboarding/pin_setup_screen.dart';
import '../../features/onboarding/ready_screen.dart';
import '../../features/onboarding/welcome_screen.dart';
import '../../features/occasions/occasion_screens.dart';
import '../../features/parent/change_pin_screen.dart';
import '../../features/parent/child_report_screen.dart';
import '../../features/parent/content_sources_screen.dart';
import '../../features/parent/forgot_pin_screen.dart';
import '../../features/parent/parent_dashboard_screen.dart';
import '../../features/parent/parents_corner_screen.dart';
import '../../features/parent/parent_gate_screen.dart';

/// صفحات التطبيق كلها. وما كان عنوانه تحت `/parent/` للأهل وحدهم: من ترك التطبيق
/// وهو مفتوح طُلب منه الرمز حين يعود، فقد يكون الطفل.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/',
    // صفحة غير موجودة: نرجع إلى البداية، فصفحة الخطأ في المكتبة إنجليزية.
    onException: (_, __, router) => router.go('/'),
    routes: [
      GoRoute(path: '/', builder: (_, __) => const BootScreen()),
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomeScreen()),
      GoRoute(
        path: '/onboarding/account',
        builder: (_, __) => const AccountScreen(),
      ),
      GoRoute(
        path: '/onboarding/pin',
        builder: (_, __) => const PinSetupScreen(),
      ),
      GoRoute(
        path: '/onboarding/child',
        builder: (_, __) => const AddChildScreen(),
      ),
      GoRoute(
        path: '/onboarding/band',
        builder: (_, __) => const BandConfirmScreen(),
      ),
      GoRoute(
        path: '/onboarding/level',
        builder: (_, __) => const LevelIntroScreen(),
      ),
      GoRoute(
        path: '/onboarding/check',
        builder: (_, state) =>
            LevelCheckScreen(returnTo: state.uri.queryParameters['return']),
      ),
      GoRoute(
        path: '/onboarding/ready',
        builder: (_, __) => const ReadyScreen(),
      ),
      GoRoute(path: '/who', builder: (_, __) => const WhoLearnsScreen()),
      GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
      GoRoute(
        path: '/section/:id',
        builder: (_, state) =>
            SectionScreen(sectionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/lesson/:id',
        builder: (_, state) => LessonScreen(
          lessonId: state.pathParameters['id']!,
          review: state.uri.queryParameters['review'] == '1',
        ),
      ),
      GoRoute(
        path: '/session/:n',
        builder: (_, state) =>
            SessionScreen(number: int.parse(state.pathParameters['n']!)),
      ),
      GoRoute(
          path: '/achievements',
          builder: (_, __) => const AchievementsScreen()),
      GoRoute(path: '/course', builder: (_, __) => const CourseMapScreen()),
      GoRoute(path: '/garden', builder: (_, __) => const GardenScreen()),
      GoRoute(
          path: '/coloring', builder: (_, __) => const ColoringBookScreen()),
      GoRoute(
          path: '/coloring/:id',
          redirect: (_, state) =>
              coloringPageById(state.pathParameters['id']!) == null
                  ? '/coloring'
                  : null,
          builder: (_, state) =>
              ColoringPageScreen(pageId: state.pathParameters['id']!)),
      GoRoute(path: '/stories', builder: (_, __) => const StoriesScreen()),
      GoRoute(
          path: '/parent/stories',
          builder: (_, __) => const StoriesScreen(drafts: true)),
      GoRoute(
          path: '/occasion/:id',
          builder: (_, state) =>
              OccasionScreen(id: state.pathParameters['id']!)),
      GoRoute(
          path: '/parent/occasions',
          builder: (_, __) => const OccasionsReviewScreen()),
      GoRoute(
          path: '/parent/occasion/:id',
          builder: (_, state) =>
              OccasionScreen(id: state.pathParameters['id']!, preview: true)),
      GoRoute(
          path: '/story/:id',
          // مفتاح لكل قصة: «القصة التالية» تبدأ من أولها ولو فُتحت برابط مباشر.
          builder: (_, state) => StoryScreen(
              key: ValueKey('story_${state.pathParameters['id']}'),
              storyId: state.pathParameters['id']!)),
      GoRoute(path: '/recite', builder: (_, __) => const ReciteSurahsScreen()),
      GoRoute(path: '/listen', builder: (_, __) => const ListeningScreen()),
      GoRoute(path: '/hifz', builder: (_, __) => const HifzSkyScreen()),
      GoRoute(
          path: '/hifz/:surah',
          builder: (_, state) => SurahPracticeScreen(
              surah: int.parse(state.pathParameters['surah']!))),
      GoRoute(
          path: '/parent/hifz/:id',
          builder: (_, state) =>
              HifzSealsScreen(childId: int.parse(state.pathParameters['id']!))),
      GoRoute(path: '/ramadan', builder: (_, __) => const RamadanScreen()),
      GoRoute(path: '/review', builder: (_, __) => const ReviewTodayScreen()),
      GoRoute(path: '/qaida', builder: (_, __) => const QaidaScreen()),
      GoRoute(path: '/trace', builder: (_, __) => const TraceLettersScreen()),
      GoRoute(path: '/memory', builder: (_, __) => const MemoryGameScreen()),
      GoRoute(path: '/balloons', builder: (_, __) => const BalloonGameScreen()),
      GoRoute(path: '/words', builder: (_, __) => const WordGameScreen()),
      GoRoute(
          path: '/sentences', builder: (_, __) => const SentenceGameScreen()),
      GoRoute(
          path: '/word-search', builder: (_, __) => const WordSearchScreen()),
      GoRoute(path: '/prayers', builder: (_, __) => const PrayerWeekScreen()),
      GoRoute(
          path: '/trace/:i',
          builder: (_, s) => TraceLetterScreen(
              index: int.tryParse(s.pathParameters['i'] ?? '') ?? 0)),
      GoRoute(
          path: '/qaida/:stage',
          builder: (_, state) => QaidaRoundScreen(
              stage: QaidaStage.values.byName(state.pathParameters['stage']!))),
      GoRoute(path: '/goal', builder: (_, __) => const GoalScreen()),
      GoRoute(path: '/tadabbur', builder: (_, __) => const TadabburScreen()),
      GoRoute(path: '/ask', builder: (_, __) => const AskParentScreen()),
      GoRoute(
          path: '/parent/questions/:id',
          builder: (_, state) =>
              QuestionsScreen(childId: int.parse(state.pathParameters['id']!))),
      GoRoute(
          path: '/review/quiz/:surah',
          builder: (_, state) => NextAyahQuizScreen(
              surah: int.parse(state.pathParameters['surah']!),
              due: state.uri.queryParameters['due'] == '1')),
      GoRoute(
          path: '/recite/:surah',
          builder: (_, state) =>
              ReciteScreen(surah: int.parse(state.pathParameters['surah']!))),
      GoRoute(
          path: '/adhkar-cards', builder: (_, __) => const AdhkarCardsScreen()),
      GoRoute(
          path: '/parent',
          builder: (_, state) => ParentGateScreen(
              again: state.uri.queryParameters['again'] == '1')),
      GoRoute(path: '/forgot-pin', builder: (_, __) => const ForgotPinScreen()),
      GoRoute(
        path: '/parent/about',
        builder: (_, __) => const ParentsCornerScreen(),
      ),
      GoRoute(
        path: '/parent/sources',
        builder: (_, __) => const ContentSourcesScreen(),
      ),
      GoRoute(
        path: '/parent/pin',
        builder: (_, state) => ChangePinScreen(
            confirmed: state.uri.queryParameters['confirmed'] == '1'),
      ),
      GoRoute(
        path: '/parent/report/:id',
        builder: (_, state) =>
            ChildReportScreen(childId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/parent/dashboard',
        builder: (_, __) => const ParentDashboardScreen(),
      ),
    ],
  );
  final phone = AppLifecycleListener(onShow: () {
    final open = [
      for (final page in router.routerDelegate.currentConfiguration.matches)
        page.matchedLocation
    ];
    final theirs = open.lastIndexWhere((p) => p.startsWith('/parent/'));
    // ولا يُسأل من هو عند الباب، أو نسي الرمز فذهب يؤكد حسابه.
    if (theirs > open.lastIndexOf('/parent')) {
      router.push('/parent?again=1');
    }
  });
  ref.onDispose(phone.dispose);
  return router;
});
