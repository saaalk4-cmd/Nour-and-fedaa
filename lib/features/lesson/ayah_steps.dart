import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/more_below.dart';
import '../../core/widgets/sound_ring.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/providers.dart';
import '../../data/quran/quran_player.dart';
import '../../data/quran/quran_source.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/ayah_words.dart';
import '../../domain/lesson.dart';
import 'meanings_view.dart';
import 'quran_credit.dart';

/// لون كلمات المثال في دروس التجويد: أخضر غامق على خلفية نعناعية.
const kAyahMarkColor = Color(0xFF17694A);
const kAyahMarkBackground = Color(0xFFCFEFDD);

/// الكلمات الملوّنة كما تظهر في الآية (لقارئ الشاشة والاختبارات).
List<String> markedWords(String ayah, List<int> words) => [
      for (final t in ayahTokens(ayah))
        if (t.word != null && words.contains(t.word)) t.text
    ];

/// بطاقة آية بالمرجع: اسم السورة ورقم الآية، ونصها من المصدر بخط المصحف،
/// وكلمات المثال ملوّنة، وزر يسمّع تلاوتها. في خطوة الآية وفوق سؤال الاختيار.
class AyahCard extends ConsumerStatefulWidget {
  const AyahCard({super.key, required this.step});

  final LessonStep step;

  @override
  ConsumerState<AyahCard> createState() => _AyahCardState();
}

class _AyahCardState extends ConsumerState<AyahCard> {
  bool _playing = false;

  /// بدأ صوت الآية فعلًا.
  bool _sounding = false;
  late final QuranPlayer _player;

  @override
  void initState() {
    super.initState();
    _player = ref.read(quranPlayerProvider);
  }

  @override
  void dispose() {
    if (_playing) _player.stop();
    super.dispose();
  }

  Future<void> _play(Ayah a) async {
    // لمسة ثانية توقف التلاوة، ويكتمل بها [QuranPlayer.playAll] الجاري.
    if (_playing) return _player.stop();
    setState(() {
      _playing = true;
      _sounding = false;
    });
    await _player.playAll([a.audioUrl], repeatEach: widget.step.repeatEach,
        onAyah: (_) {
      if (mounted && !_sounding) setState(() => _sounding = true);
    });
    if (mounted) setState(() => _playing = false);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(surahProvider(widget.step.surah));
    return async.when(
      loading: () => const SizedBox(
          height: 140, child: Center(child: CircularProgressIndicator())),
      error: (_, __) => _box(
        Column(
          key: const Key('ayah_error'),
          children: [
            const EmojiOrText('📶', size: 48),
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('تعذّر تحميل الآية، تأكد من الاتصال بالإنترنت',
                  textAlign: TextAlign.center),
            ),
            IconButton.filled(
              key: const Key('ayah_retry'),
              tooltip: 'حاول مرة أخرى',
              iconSize: 32,
              onPressed: () => ref.invalidate(surahProvider(widget.step.surah)),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
      data: (s) {
        final n = widget.step.ayah;
        if (n < 1 || n > s.ayahs.length) {
          return _box(const Text('تعذّر عرض الآية',
              key: Key('ayah_error'), textAlign: TextAlign.center));
        }
        return _card(context, s, s.ayahs[n - 1]);
      },
    );
  }

  static const _below = 14.0;

  Widget _box(Widget child) => Container(
        key: const Key('ayah_card'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, _below),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.gold, width: 2),
          boxShadow: [
            BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: child,
      );

  Widget _card(BuildContext context, Surah s, Ayah a) {
    final marked = markedWords(a.text, widget.step.words);
    return _box(Column(
      children: [
        Row(
          children: [
            Expanded(
              // المقطع يُذكر «من الآية» كما في كتب الفقه.
              child: Text(
                  '${s.name} · ${widget.step.span == null ? '' : 'من '}'
                  'الآية ${displayDigits(a.numberInSurah)}',
                  key: const Key('ayah_ref'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.navy, fontWeight: FontWeight.w700)),
            ),
            SoundRing(
              waiting: _playing && !_sounding,
              child: Material(
                color: _playing ? AppColors.gold : AppColors.terracotta,
                shape: const CircleBorder(),
                child: InkWell(
                  key: const Key('ayah_play'),
                  customBorder: const CircleBorder(),
                  onTap: () => _play(a),
                  child: Tooltip(
                    message: _playing ? 'أوقف التلاوة' : 'اسمع الآية',
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: Icon(
                          _playing
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                          size: 36,
                          color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Semantics(
          hint: 'الكلمات الملوّنة: ${marked.join(' ')}',
          child: LayoutBuilder(
            builder: (context, room) => Text.rich(
              ayahSpan(a, widget.step.words,
                  span: widget.step.span,
                  numberApart: textWidth(
                          context,
                          '${ayahTokens(a.text).last.text}\u00A0${_number(a)}',
                          _ayahStyle) >
                      room.maxWidth),
              key: const Key('ayah_text'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        // ما يزيد على حشوة البطاقة لتبقى فيها أنزل علامات الآية.
        SizedBox(
            height: roomForMarks(context, [a.text], _ayahStyle, _below).bottom -
                _below),
      ],
    ));
  }
}

const _ayahStyle = TextStyle(
    fontFamily: 'AmiriQuran', fontSize: 30, height: 2.1, color: AppColors.navy);

String _number(Ayah a) => '﴿${displayDigits(a.numberInSurah)}﴾';

/// نص الآية بخط المصحف ورقمها، وكلمات [words] ملوّنة. المسافة بين كلمتين
/// ملوّنتين متتاليتين تتلوّن معهما فيظهر المثال قطعة واحدة.
///
/// [span]: مقطع من الآية (أول كلمة وآخرها) يُعرض وحده، و«…» مكان المحذوف،
/// ولا يُكتب رقم الآية إلا إذا وصل المقطع إلى آخرها. علامات الوقف بعد آخر
/// كلمة في المقطع تبقى معها.
///
/// [numberApart]: السطر أضيق من آخر كلمة ورقم الآية معًا (بأكبر خط)، فينزل الرقم
/// وحده كاملًا بدل أن ينكسر من وسطه.
TextSpan ayahSpan(Ayah a, List<int> words,
    {(int, int)? span, bool numberApart = false}) {
  const mark =
      TextStyle(color: kAyahMarkColor, backgroundColor: kAyahMarkBackground);
  final all = ayahTokens(a.text);
  var tokens = all;
  var cutStart = false, cutEnd = false;
  if (span != null) {
    final (from, to) = span;
    final start = all.indexWhere((t) => t.word == from);
    final stop = all.indexWhere((t) => t.word == to);
    if (start >= 0 && stop >= start) {
      var end = stop + 1;
      while (end < all.length && all[end].word == null) {
        end++;
      }
      tokens = all.sublist(from == 0 ? 0 : start, end);
      cutStart = from > 0;
      cutEnd = all.skip(end).any((t) => t.word != null);
    }
  }
  bool on(int i) =>
      i >= 0 &&
      i < tokens.length &&
      tokens[i].word != null &&
      words.contains(tokens[i].word);
  // مسافات لا تنكسر: «…» ورقم الآية لا ينزل أيٌّ منهما وحده في سطر.
  return TextSpan(style: _ayahStyle, children: [
    if (cutStart) const TextSpan(text: '…\u00A0'),
    for (var i = 0; i < tokens.length; i++) ...[
      if (i > 0) TextSpan(text: ' ', style: on(i - 1) && on(i) ? mark : null),
      TextSpan(text: tokens[i].text, style: on(i) ? mark : null),
    ],
    if (cutEnd)
      const TextSpan(text: '\u00A0…')
    else
      TextSpan(text: '${numberApart ? ' ' : '\u00A0'}${_number(a)}'),
  ]);
}

/// خطوة آية: البطاقة، وتحتها شرح الحكم مع الفانوس، ومعنى الآية من التفسير
/// الميسّر في دروس التدبّر ([LessonStep.meaning])، ومصدر النص والتلاوة.
/// «التالي» ظاهر من الأول: الطفل يقدر يقرأ الشرح من غير ما يسمع (أو بلا إنترنت).
class AyahStepView extends StatelessWidget {
  const AyahStepView({super.key, required this.step, required this.next});

  final LessonStep step;
  final Widget next;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            // الشرح يظهر مع آيته، فلا تدفعه حين تصل.
            child: WhenReady(
                patience: null,
                data: [
                  surahProvider(step.surah),
                  if (step.meaning) meaningsProvider(step.surah),
                ],
                child: MoreBelow(
                    child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  children: [
                    AyahCard(step: step),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Mascot(size: 64, pose: MascotPose.explain),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: const BorderRadiusDirectional.only(
                                topStart: Radius.circular(22),
                                topEnd: Radius.circular(22),
                                bottomEnd: Radius.circular(22),
                                bottomStart: Radius.circular(6),
                              ).resolve(Directionality.of(context)),
                              boxShadow: [
                                BoxShadow(
                                    color:
                                        AppColors.navy.withValues(alpha: 0.08),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4)),
                              ],
                            ),
                            child: Text(step.prompt!,
                                key: const Key('ayah_explain'),
                                style: t.titleLarge?.copyWith(
                                    color: AppColors.navy, height: 1.6)),
                          ),
                        ),
                      ],
                    ),
                    if (step.meaning) ...[
                      const SizedBox(height: 14),
                      TafsirMeaningCard(surah: step.surah, ayah: step.ayah),
                    ],
                    const SizedBox(height: 16),
                    const QuranCredit(),
                  ],
                ))),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Center(child: SizedBox(height: 72, child: next)),
          ),
        ],
      ),
    );
  }
}
