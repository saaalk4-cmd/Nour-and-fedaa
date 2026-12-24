import 'dart:async';

import 'package:buraq/core/feedback/sfx.dart';
import 'package:buraq/core/widgets/celebration.dart';
import 'package:buraq/core/widgets/stay_awake.dart';
import 'package:buraq/core/widgets/tactile.dart';
import 'package:buraq/core/widgets/world_sky.dart';
import 'package:buraq/data/lesson_audio.dart';
import 'package:buraq/domain/friday.dart';
import 'package:buraq/features/lesson/game_steps.dart';
import 'package:buraq/features/lesson/lesson_backdrop.dart';
import 'package:sqflite/utils/utils.dart';

/// إعداد مشترك لكل الاختبارات: حركة الفانوس المتكررة لا تنتهي فتعطّل pumpAndSettle.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Mascot.animate = false;
  StepTransition.animate = false;
  NightSky.animate = false;
  WorldSky.animate = false;
  Breathing.animate = false;
  Sfx.silent = true;
  AssetLessonAudio.silent = true;
  StayAwake.lamp = (_) async {};
  GameShuffle.enabled = false;
  // يوم ثابت غير الجمعة، فلا تتغيّر الرئيسية حسب يوم تشغيل الاختبارات.
  FridayChallenge.now = () => DateTime(2026, 12, 5);
  // والساعة ثابتة صباحًا، فلا يتغيّر وضع الفانوس حسب وقت التشغيل.
  DayPart.clock = () => DateTime(2026, 12, 5, 9);
  // sqflite ينبّه إن انتظر سؤال دوره عشر ثوانٍ، ومؤقته يعمل بساعة الاختبار: شاشة
  // أُغلقت وجواب القاعدة في الطريق تفشل به مصادفةً، حسب سرعة الجهاز.
  // ignore: deprecated_member_use
  lockWarningDuration = null;
  await testMain();
}
