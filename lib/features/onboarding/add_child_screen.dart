import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/pick_list.dart';
import '../../core/widgets/said.dart';
import '../../core/widgets/side_by_side.dart';
import '../../core/widgets/text_fit.dart';
import '../../core/widgets/whole_words.dart';
import '../../data/models/child.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/arabic_digits.dart';
import 'onboarding_scaffold.dart';

const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// إضافة طفل: لقب (لا اسم حقيقي) + شهر وسنة الميلاد + أفاتار تجريدي.
class AddChildScreen extends ConsumerStatefulWidget {
  const AddChildScreen({super.key});

  @override
  ConsumerState<AddChildScreen> createState() => _AddChildScreenState();
}

class _AddChildScreenState extends ConsumerState<AddChildScreen> {
  late final TextEditingController _nick;

  /// كم مرة أراد أن يكمل قبل أن يكتب كل شيء، فيُقال له ما بقي.
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    _nick = TextEditingController(text: ref.read(childDraftProvider).nickname);
    final repo = ref.read(childRepositoryProvider);
    // هاتف جديد لم ينتظر أطفال الأسرة: إن وصلوا من حسابها فلا يُضافون مرة أخرى.
    final nobody =
        repo.all().then((kids) => kids.isEmpty, onError: (_) => false);
    ref.listenManual(familyNewsProvider, (_, __) async {
      if (await nobody && (await repo.all()).isNotEmpty && mounted) {
        context.go('/');
      }
    });
  }

  @override
  void dispose() {
    _nick.dispose();
    super.dispose();
  }

  void _update(ChildDraft Function(ChildDraft d) f) {
    _asked = 0;
    final n = ref.read(childDraftProvider.notifier);
    n.state = f(n.state);
  }

  void _next() => ref.read(childDraftProvider).isComplete
      ? context.push('/onboarding/band')
      : setState(() => _asked++);

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(childDraftProvider);
    final age = draft.ageYears();
    final unsupported = age != null && !isSupportedAge(age);
    final nameless = draft.nickname.trim().isEmpty;
    final thisYear = DateTime.now().year;

    String? ageMessage;
    if (age != null && age < kMinSupportedAge) {
      ageMessage = 'براق مناسب من سنتين فما فوق، نراك قريبًا إن شاء الله.';
    } else if (age != null && age > kMaxSupportedAge) {
      ageMessage = 'براق مخصص حتى 14 سنة.';
    } else if (_asked > 0 && !nameless && age == null) {
      ageMessage = 'اختر شهر الميلاد وسنته';
    }

    return OnboardingScaffold(
      step: 'الخطوة 2 من 3',
      title: 'أضف طفلك',
      // الزر ثابت تحت القائمة، فيراه الأهل على الهاتف الصغير بلا تمرير.
      child: Column(children: [
        Expanded(
            child: ListView(children: [
          // بطاقة معاينة: الطفل يشوف رمزه ولقبه بيتكوّنوا قدّامه.
          Center(
            child: Container(
              key: const Key('child_preview'),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              margin: const EdgeInsets.only(bottom: 18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF26346B), AppColors.navy],
                ),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.navy.withValues(alpha: 0.25),
                      blurRadius: 14,
                      offset: const Offset(0, 6)),
                ],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (c, a) =>
                      ScaleTransition(scale: a, child: c),
                  child: Container(
                    key: ValueKey(draft.avatar),
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.12),
                      border: Border.all(color: AppColors.gold, width: 2),
                    ),
                    child:
                        EmojiOrText(Avatars.all[draft.avatar] ?? '⭐', size: 34),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: WholeWords(
                    draft.nickname.trim().isEmpty
                        ? 'طفلك'
                        : draft.nickname.trim(),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ]),
            ),
          ),
          Text('اللقب (ليس الاسم الحقيقي)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SaidUnder(
            field: TextField(
              controller: _nick,
              maxLength: 12,
              onChanged: (v) => _update((d) => d.copyWith(nickname: v)),
              decoration: _fieldDecoration('اكتب لقبًا لطيفًا، مثل: نجمة'),
            ),
            said: _asked > 0 && nameless ? 'اكتب لقبًا لطفلك أولًا' : null,
            asked: _asked,
          ),
          const SizedBox(height: 8),
          Text('شهر الميلاد وسنته',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SaidUnder(
            field: SideBySide(
              // أعرض شهر، وسهم القائمة، وما على الجانبين (وفلاتر يزيد عليه).
              least: widestWord(context, _months,
                      Theme.of(context).textTheme.titleMedium) +
                  24 +
                  2 * (PickList.sides + const OutlineInputBorder().gapPadding),
              PickList(
                key: const ValueKey('birth_month'),
                value: draft.birthMonth,
                decoration: _fieldDecoration('الشهر'),
                names: {for (final (i, name) in _months.indexed) i + 1: name},
                onChanged: (v) => _update((d) => d.copyWith(birthMonth: v)),
              ),
              PickList(
                key: const ValueKey('birth_year'),
                value: draft.birthYear,
                decoration: _fieldDecoration('السنة'),
                names: {
                  for (var y = thisYear; y >= thisYear - 17; y--)
                    y: displayDigits(y),
                },
                onChanged: (v) => _update((d) => d.copyWith(birthYear: v)),
              ),
            ),
            said: ageMessage,
            asked: _asked,
          ),
          const SizedBox(height: 20),
          Text('اختر رمزًا لطفلك',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final e in Avatars.all.entries)
                _AvatarChip(
                  emoji: e.value,
                  selected: draft.avatar == e.key,
                  onTap: () => _update((d) => d.copyWith(avatar: e.key)),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ])),
        // ويترك مكانه لما يُكتب ما دام الكيبورد مفتوحًا.
        if (MediaQuery.viewInsetsOf(context).bottom == 0) ...[
          const SizedBox(height: 8),
          GoldButton(label: 'التالي', onPressed: unsupported ? null : _next),
        ],
      ]),
    );
  }

  InputDecoration _fieldDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintMaxLines: 3,
        counterText: '',
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      );
}

class _AvatarChip extends StatelessWidget {
  const _AvatarChip({
    required this.emoji,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(40),
      child: AnimatedScale(
        scale: selected ? 1.15 : 1,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF4DE) : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? AppColors.gold : Colors.transparent,
              width: 4,
            ),
            boxShadow: [
              BoxShadow(
                  color:
                      AppColors.navy.withValues(alpha: selected ? 0.18 : 0.06),
                  blurRadius: selected ? 12 : 6,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: EmojiOrText(emoji, size: 32),
        ),
      ),
    );
  }
}
