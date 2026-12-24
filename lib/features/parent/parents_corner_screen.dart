import '../../core/widgets/emoji3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/account_deletion.dart';
import '../../data/models/parent_account.dart';
import '../../data/providers.dart';
import '../../data/recitation/voice.dart';
import '../../domain/arabic_digits.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/hijri.dart';
import '../../domain/lesson.dart';
import '../../domain/occasions.dart';
import '../../domain/ramadan.dart';
import '../occasions/occasion_screens.dart';
import '../ramadan/ramadan_screen.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/content_catalog.dart';
import '../../domain/age_band.dart';

final contentCatalogProvider = FutureProvider.autoDispose<List<SourceEntry>>(
  (ref) => ContentCatalog().entries(),
);

/// قسم الوالدين: المنهج، المصادر وحالة المراجعة، الخصوصية، والأمان.
class ParentsCornerScreen extends ConsumerWidget {
  const ParentsCornerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final catalog = ref.watch(contentCatalogProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('قسم الوالدين')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('منهج براق', style: t.titleLarge),
          const SizedBox(height: 8),
          const Text(
              'مسار واحد من سنتين إلى 14 سنة. العمر يحدد شكل التطبيق، واختبار قصير يحدد نقطة البداية، ويمكنك تغيير الفئة من لوحتك في أي وقت.'),
          const SizedBox(height: 8),
          for (final b in AgeBand.values)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(b.label),
              subtitle: Text(b.rangeLabel),
            ),
          const Divider(height: 32),
          Text('المصادر وحالة المراجعة', style: t.titleLarge),
          const SizedBox(height: 8),
          const Text(
              'لكل محتوى ديني مصدر معلن. «قيد المراجعة» يعني أنه لم يُعتمد بعد من مراجع شرعي. لا نكتب نص القرآن يدويًا، بل نستورده من مصدر مرخّص ونتحقق منه.'),
          const SizedBox(height: 8),
          catalog.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Text('تعذّر تحميل سجل المصادر'),
            data: (list) => Column(
              children: [for (final e in list) _SourceTile(entry: e)],
            ),
          ),
          const ListTile(
            key: Key('tafsir_source'),
            contentPadding: EdgeInsets.zero,
            leading: EmojiOrText('📘', size: 24),
            title: Text('معاني الآيات (للناشئة والمراهقين)'),
            subtitle: Text(
                'التفسير الميسّر، مجمع الملك فهد لطباعة المصحف الشريف، منقول حرفيًا عبر AlQuran Cloud لسور المنهج.'),
          ),
          const Divider(height: 32),
          Text('الخلاف الفقهي', style: t.titleLarge),
          const SizedBox(height: 8),
          const Text(
              'نقتصر على ما اتُّفق عليه وما ثبت بمصدره، ولا ندخل في المسائل الخلافية مع الصغار. وكل الدروس الدينية راجعها مراجع شرعي قبل نشرها.'),
          const Divider(height: 32),
          Text('الأصوات', style: t.titleLarge),
          const SizedBox(height: 8),
          const Text(
              'تلاوة القرآن بصوت الشيخ محمد أيوب. أصوات الدروس والأسئلة وراوي القصص مولّدة بتقنية ElevenLabs.',
              key: Key('voices_credit')),
          const Divider(height: 32),
          Text('الخصوصية', style: t.titleLarge),
          const SizedBox(height: 8),
          const Text(
              '• لا إعلانات ولا تتبّع ولا أدوات تحليل.\n'
              '• نحفظ لقب الطفل (لا اسمه الحقيقي) وشهر وسنة الميلاد وتقدّمه في الدروس فقط.\n'
              '• تسجيلات «سمّعني» وما يكتبه الطفل في دفتره تبقى على هذا الهاتف فقط ولا تُرفع لأي مكان، وتُحذف مع ملف الطفل.\n'
              '• لا موقع دقيق ولا صور ولا كاميرا ولا معرّفات جهاز.\n'
              '• حساب ولي الأمر هو الأساس، وإعدادات الطفل خلف رمزك السري.',
              key: Key('privacy_summary')),
          const Divider(height: 32),
          Text('الحساب', style: t.titleLarge),
          const SizedBox(height: 8),
          ref.watch(accountProvider).maybeWhen(
                data: (a) => Text(a == null
                    ? 'لا يوجد حساب'
                    : a.isLocal
                        ? 'وضع تجريبي على هذا الجهاز: ${a.email ?? ''}'
                        : 'مسجّل الدخول: ${a.email ?? ''}'),
                orElse: () => const SizedBox.shrink(),
              ),
          TextButton.icon(
            key: const Key('sign_out'),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('تسجيل الخروج؟'),
                  content:
                      const Text('ملفات الأطفال وتقدّمهم تبقى على هذا الجهاز.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('تراجع')),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('خروج')),
                  ],
                ),
              );
              if (ok != true) return;
              await ref.read(accountRepositoryProvider).signOut();
              ref.invalidate(accountProvider);
              if (context.mounted) context.go('/');
            },
            icon: const Icon(Icons.logout),
            label: const Text('تسجيل الخروج'),
          ),
          TextButton.icon(
            key: const Key('delete_account'),
            onPressed: () => _deleteAccount(context, ref),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('حذف الحساب وكل البيانات'),
          ),
          const Divider(height: 32),
          ListTile(
            key: const Key('change_pin_tile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.lock_outline),
            title: const Text('تغيير الرمز السري'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/parent/pin'),
          ),
          ListTile(
            key: const Key('offline_quran_tile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.download_for_offline_outlined),
            title: const Text('تحميل تلاوات المنهج'),
            subtitle: const Text(
                'لتعمل سور الحفظ بلا إنترنت (مرة واحدة على الواي فاي)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _downloadQuran(context, ref),
          ),
          ListTile(
            key: const Key('ramadan_start_tile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.nightlight_round),
            title: const Text('أول أيام رمضان'),
            subtitle: Text(_ramadanLabel(
                ref.watch(ramadanStartProvider).valueOrNull ??
                    Ramadan.expectedStart)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickRamadanStart(context, ref),
          ),
          ListTile(
            key: const Key('hijri_offset_tile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_note_outlined),
            title: const Text('التاريخ الهجري للمناسبات'),
            subtitle: Text(
                'اليوم: ${OccasionCalendar.today(ref.watch(hijriOffsetProvider).valueOrNull ?? 0)?.label ?? '—'}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => pickHijriOffset(context, ref),
          ),
          ListTile(
            key: const Key('story_drafts_tile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('القصص ومسوداتها (للمراجع الشرعي)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/parent/stories'),
          ),
          ListTile(
            key: const Key('occasion_drafts_tile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.celebration_outlined),
            title: const Text('المناسبات ومسوداتها (للمراجع الشرعي)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/parent/occasions'),
          ),
        ],
      ),
    );
  }
}

Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
  final password = TextEditingController();
  // حساب جوجل يتأكد باختيار حساب جوجل من جديد بدل كلمة المرور.
  final isGoogle =
      ref.read(accountProvider).valueOrNull?.method == SignInMethod.google;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('حذف الحساب نهائيًا؟'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
              'سيُحذف حساب ولي الأمر، وملفات كل الأطفال وتقدّمهم من السحابة ومن هذا الجهاز. لا يمكن التراجع.'),
          const SizedBox(height: 12),
          if (isGoogle)
            const Text('هنطلب منك تختار حساب جوجل بتاعك للتأكيد.')
          else
            TextField(
              key: const Key('delete_password'),
              controller: password,
              obscureText: true,
              textDirection: TextDirection.ltr,
              decoration:
                  const InputDecoration(labelText: 'كلمة المرور للتأكيد'),
            ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('تراجع')),
        TextButton(
            key: const Key('confirm_delete_account'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف نهائي')),
      ],
    ),
  );
  final pw = password.text;
  password.dispose();
  if (ok != true || !context.mounted) return;
  try {
    final accounts = ref.read(accountRepositoryProvider);
    await deleteFamilyAccount(
      accounts: accounts,
      store: accounts.isReal ? ref.read(cloudStoreProvider) : null,
      password: pw,
    );
    // تسجيلات «سمّعني» على الجهاز تُحذف مع الحساب.
    try {
      await ref.read(recitationStoreProvider).deleteAll();
    } catch (_) {/* لا نوقف حذف الحساب بسبب ملفات محلية */}
    ref.read(selectedChildIdProvider.notifier).state = null;
    ref.invalidate(accountProvider);
    ref.invalidate(childrenProvider);
    if (context.mounted) context.go('/');
  } on AccountException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.entry});

  final SourceEntry entry;

  @override
  Widget build(BuildContext context) {
    final types =
        entry.sourceTypes.map((s) => sourceTypeLabels[s] ?? s).join('، ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(entry.title,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Chip(
                  label: Text(entry.verified ? 'تمت المراجعة' : 'قيد المراجعة'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text(
                'النوع: $types${entry.note == null ? '' : ' • ${entry.note}'}'),
            if (entry.sources.isNotEmpty)
              Text('المصدر: ${entry.sources.join('، ')}'),
            if (entry.audioStatus != null) Text('الصوت: ${entry.audioStatus}'),
          ],
        ),
      ),
    );
  }
}

String _ramadanLabel(DateTime d) => gregorianLabel(d);

/// الموعد المتوقع حسابيًا، ويعدّله الأهل يومًا قبله أو بعده حسب رؤية الهلال في بلدهم.
Future<void> _pickRamadanStart(BuildContext context, WidgetRef ref) async {
  final e = Ramadan.expectedStart;
  final options = [
    for (final d in [-1, 0, 1]) DateTime(e.year, e.month, e.day + d),
  ];
  final picked = await showDialog<DateTime>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('أول أيام رمضان في بلدكم'),
      children: [
        for (final d in options)
          SimpleDialogOption(
            key: Key('ramadan_start_${d.day}'),
            onPressed: () => Navigator.pop(ctx, d),
            child: Text(_ramadanLabel(d) + (d == e ? ' (المتوقع)' : '')),
          ),
      ],
    ),
  );
  if (picked == null) return;
  await ref
      .read(settingsRepositoryProvider)
      .write('ramadan_start', picked.toIso8601String().substring(0, 10));
  ref.invalidate(ramadanStartProvider);
}

/// يحمّل تلاوة كل سور منهج أطفال الأسرة، لتعمل الدروس بلا إنترنت.
Future<void> _downloadQuran(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(const SnackBar(
      content: Text('جارٍ تحميل التلاوات... يمكنك متابعة الاستخدام')));
  var got = 0;
  var failed = false;
  try {
    final kids = await ref.read(childrenProvider.future);
    final surahs = <int>{};
    for (final band in {for (final k in kids) k.band()}) {
      final lessons = await ref
          .read(lessonRepositoryProvider)
          .bySection(SectionIds.quran, band);
      for (final l in lessons) {
        for (final st in l.steps) {
          if (st.type == StepType.surah && st.surah > 0) surahs.add(st.surah);
        }
      }
    }
    for (final n in surahs) {
      final s = await ref.read(quranSourceProvider).surah(n);
      got += await ref.read(ayahAudioCacheProvider).prefetch([
        if (s.basmala != null) s.basmala!.audioUrl,
        ...s.ayahs.map((a) => a.audioUrl),
      ]);
    }
  } catch (_) {
    failed = true;
  }
  messenger.showSnackBar(SnackBar(
      content: Text(failed
          ? 'انقطع الاتصال. حُمّلت ${displayDigits(got)} آية، وسيكمل التحميل لاحقًا.'
          : got == 0
              ? 'كل التلاوات محمّلة بالفعل'
              : 'تم تحميل ${displayDigits(got)} آية')));
}
