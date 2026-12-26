import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../occasions/occasion_screens.dart';
import '../ramadan/ramadan_screen.dart';
import '../review/review_today_screen.dart';
import '../teen/goal_journal_screens.dart';
import 'daily_routine.dart';
import 'graduation_screen.dart';
import 'next_lesson.dart';
import 'prayer_card.dart';
import 'track_progress.dart';
import 'tween_home.dart';

/// ما تنتظره بطاقات رئيسية [c] قبل أن تظهر معًا. و«ركن الاستماع» بابه فيها حين
/// يكون الوقت [evening]، وعند البراعم قمر آخر اليوم في كل وقت.
List<ProviderListenable<AsyncValue<Object?>>> homeData(Child c,
    {required bool evening}) {
  final band = c.band();
  return [
    dailyLimitProvider,
    graduationProvider((c.id, band)),
    levelUpProvider,
    todaySessionProvider,
    if (band == AgeBand.buraem) ...[
      dueReviewProvider,
      dailyRoutineProvider,
      listeningShelfProvider,
    ] else ...[
      courseDoneProvider,
      if (evening) listeningShelfProvider,
      childActivityProvider,
      ramadanLengthProvider,
      todayOccasionProvider,
      occasionLogProvider(c.id),
      nextLessonProvider,
      prayerLogProvider(c.id),
      familyChallengeProvider,
    ],
    if (band == AgeBand.atfal || band == AgeBand.nashia) storiesProvider(band),
    if (band == AgeBand.nashia || band == AgeBand.murahiqun)
      reviewTodayProvider,
    if (band == AgeBand.murahiqun) ...[
      questionBoxProvider(c.id),
      myGoalProgressProvider,
      tadabburProvider,
      trackProgressProvider,
    ],
  ];
}
