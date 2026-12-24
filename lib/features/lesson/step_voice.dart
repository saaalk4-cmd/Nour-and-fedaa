import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/lesson_audio.dart';
import '../../domain/age_band.dart';
import '../../domain/lesson.dart';
import '../../domain/read_along.dart';

/// صوت الخطوة المعروضة والكلمة التي ينطقها، لتتلوّن أمام الطفل: للدرس،
/// ولـ«اختبار المستوى» الذي أسئلته من الدروس.
mixin StepVoice<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  late final LessonAudio audio;

  /// صوت الخطوة يُقرأ الآن، والكلمة التي ينطقها (-1 = لا شيء).
  bool saying = false;
  int word = -1;

  /// يزيد مع كل مقطع أو إسكات، فلا يُطفئ مقطعٌ قديم انتهى تلوينَ الجديد.
  int _run = 0;
  StreamSubscription<Duration>? _progress;

  /// الخطوة المعروضة الآن.
  LessonStep? get shownStep;

  @override
  void initState() {
    super.initState();
    audio = ref.read(lessonAudioProvider);
    if (audio case final AudioProgress p) {
      _progress = p.position.listen(_onPosition);
    }
  }

  @override
  void dispose() {
    _progress?.cancel();
    if (saying) audio.stop();
    super.dispose();
  }

  /// يقرأ صوت الخطوة، وتتلوّن الكلمة التي ينطقها والخيار الذي يقرؤه.
  Future<void> say(String clip) {
    final run = ++_run;
    setState(() {
      saying = true;
      word = -1;
    });
    return audio.playAsset(clip).then((_) {
      if (mounted && run == _run) _quiet();
    });
  }

  /// يسكت صوت الخطوة ويطفئ التلوين.
  void hush() {
    if (!saying) return;
    _run++;
    _quiet();
    audio.stop();
  }

  /// البراعم لا يقرؤون، والأطفال (5–7) يتعلمون القراءة: السؤال يُقرأ تلقائيًا
  /// عند ظهوره، وتتلوّن كلماته وخياراته مع الصوت ليتابعها الطفل بعينه.
  void readQuestionTo(AgeBand band) {
    final s = shownStep;
    final young = band == AgeBand.buraem || band == AgeBand.atfal;
    if (young && s?.type == StepType.choose && s?.audio != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(shownStep, s)) say(s!.audio!);
      });
    }
  }

  void _quiet() {
    if (!saying && word == -1) return;
    setState(() {
      saying = false;
      word = -1;
    });
  }

  void _onPosition(Duration d) {
    final marks = shownStep?.audioMarks;
    if (!mounted || !saying || marks == null) return;
    // سبق خفيف: تتلوّن الكلمة مع أول صوتها لا بعده.
    final w = wordAt(marks, d.inMilliseconds + 80);
    if (w != word) setState(() => word = w);
  }
}
