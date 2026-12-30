import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/email_line.dart';
import '../../core/widgets/said.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/account_deletion.dart';
import '../../data/models/parent_account.dart';
import '../../data/providers.dart';
import '../../data/quran/quran_download.dart';
import '../../data/recitation/voice.dart';
import '../../data/repositories/account_repository.dart';
import '../../domain/age_band.dart';
import '../../domain/hijri.dart';
import '../../domain/occasions.dart';
import '../../domain/ramadan.dart';
import '../occasions/occasion_screens.dart';
import '../ramadan/ramadan_screen.dart';
import 'parent_card.dart';
import 'quran_download_tile.dart';

/// قسم الوالدين: ما يضبطه ولي الأمر أولًا، ثم المنهج ومصادره، والخصوصية،
/// والحساب.
class ParentsCornerScreen extends ConsumerWidget {
  const ParentsCornerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4EEE2),
      appBar: AppBar(title: const Text('قسم الوالدين')),
      body: WhenReady(
          data: [
            quranCountProvider,
            ramadanStartProvider,
            hijriOffsetProvider,
            accountProvider,
            appVersionProvider,
          ],
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32)
                .clearOfSystemBar(context),
            children: [
              const ParentHeading('⚙️', 'الإعدادات'),
              ParentCard(
                child: Column(
                  children: [
                    const QuranDownloadTile(),
                    _Tile(
                      key: const Key('change_pin_tile'),
                      icon: Icons.lock_outline,
                      title: 'تغيير الرمز السري',
                      onTap: () => context.push('/parent/pin'),
                    ),
                    _Tile(
                      key: const Key('ramadan_start_tile'),
                      icon: Icons.nightlight_round,
                      title: 'أول أيام رمضان',
                      subtitle: gregorianLabel(
                          ref.watch(ramadanStartProvider).valueOrNull ??
                              Ramadan.expectedStart),
                      onTap: () => _pickRamadanStart(context, ref),
                    ),
                    _Tile(
                      key: const Key('hijri_offset_tile'),
                      icon: Icons.event_note_outlined,
                      title: 'التاريخ الهجري للمناسبات',
                      subtitle:
                          'اليوم: ${OccasionCalendar.today(ref.watch(hijriOffsetProvider).valueOrNull ?? 0)?.label ?? '—'}',
                      onTap: () => pickHijriOffset(context, ref),
                    ),
                  ],
                ),
              ),
              const ParentHeading('📚', 'المنهج ومصادره'),
              ParentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                        'مسار واحد من سنتين إلى 14 سنة. العمر يحدد شكل التطبيق، واختبار قصير يحدد نقطة البداية، ويمكنك تغيير الفئة من لوحتك في أي وقت.'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final b in AgeBand.values) _BandPill(band: b),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _Tile(
                      key: const Key('sources_tile'),
                      icon: Icons.fact_check_outlined,
                      title: 'سجل المصادر وحالة المراجعة',
                      subtitle: 'مصدر كل درس، وهل راجعه المراجع الشرعي',
                      onTap: () => context.push('/parent/sources'),
                    ),
                    const _Tile(
                      key: Key('tafsir_source'),
                      icon: Icons.auto_stories_outlined,
                      title: 'معاني الآيات (للناشئة والمراهقين)',
                      subtitle:
                          'التفسير الميسّر، مجمع الملك فهد لطباعة المصحف الشريف، منقول حرفيًا عبر AlQuran Cloud لسور المنهج.',
                    ),
                    const _Tile(
                      icon: Icons.balance_outlined,
                      title: 'الخلاف الفقهي',
                      subtitle:
                          'نقتصر على ما اتُّفق عليه وما ثبت بمصدره، ولا ندخل في المسائل الخلافية مع الصغار. وكل الدروس الدينية راجعها مراجع شرعي قبل نشرها.',
                    ),
                    const _Tile(
                      key: Key('voices_credit'),
                      icon: Icons.record_voice_over_outlined,
                      title: 'الأصوات',
                      subtitle:
                          'تلاوة القرآن بصوت الشيخ محمد أيوب. أصوات الدروس والأسئلة وراوي القصص مولّدة بتقنية ElevenLabs.',
                    ),
                  ],
                ),
              ),
              const ParentHeading('🔒', 'الخصوصية'),
              const ParentCard(
                child: Text(
                    '• لا إعلانات ولا تتبّع ولا أدوات تحليل.\n'
                    '• نحفظ لقب الطفل (لا اسمه الحقيقي) وشهر ميلاده وسنته وتقدّمه في الدروس فقط.\n'
                    '• تسجيلات «سمّعني» وما يكتبه الطفل في دفتره وأسئلته لك وردودك عليها تبقى على هذا الهاتف فقط ولا تُرفع لأي مكان، وتُحذف مع ملف الطفل.\n'
                    '• لا موقع دقيق ولا صور ولا كاميرا ولا معرّفات جهاز.\n'
                    '• حساب ولي الأمر هو الأساس، وإعدادات الطفل خلف رمزك السري.',
                    key: Key('privacy_summary')),
              ),
              const ParentHeading('👤', 'الحساب'),
              ParentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ref.watch(accountProvider).maybeWhen(
                          data: (a) => ListTile(
                            leading: const Icon(Icons.account_circle_outlined),
                            title: Text(a == null
                                ? 'لا يوجد حساب'
                                : a.isLocal
                                    ? 'وضع تجريبي على هذا الجهاز'
                                    : 'مسجّل الدخول'),
                            subtitle:
                                a?.email == null ? null : EmailLine(a!.email!),
                          ),
                          orElse: () => const SizedBox.shrink(),
                        ),
                    _Tile(
                      key: const Key('sign_out'),
                      icon: Icons.logout,
                      title: 'تسجيل الخروج',
                      onTap: () => _signOut(context, ref),
                    ),
                    _Tile(
                      key: const Key('delete_account'),
                      icon: Icons.delete_forever_outlined,
                      title: 'حذف الحساب وكل البيانات',
                      onTap: () => _deleteAccount(context, ref),
                    ),
                  ],
                ),
              ),
              const ParentHeading('📝', 'للمراجع الشرعي'),
              ParentCard(
                child: Column(
                  children: [
                    _Tile(
                      key: const Key('story_drafts_tile'),
                      icon: Icons.menu_book_outlined,
                      title: 'القصص ومسوداتها',
                      onTap: () => context.push('/parent/stories'),
                    ),
                    _Tile(
                      key: const Key('occasion_drafts_tile'),
                      icon: Icons.celebration_outlined,
                      title: 'المناسبات ومسوداتها',
                      onTap: () => context.push('/parent/occasions'),
                    ),
                  ],
                ),
              ),
              if (ref.watch(appVersionProvider).valueOrNull case final version?)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text('الإصدار $version',
                      key: const Key('app_version'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall),
                ),
            ],
          )),
    );
  }
}

/// سطر في «قسم الوالدين»: يفتح شيئًا، أو يشرح فقط.
class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      );
}

/// فئة عمرية وأعمارها.
class _BandPill extends StatelessWidget {
  const _BandPill({required this.band});

  final AgeBand band;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF4EEE2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text('${band.label}: ${band.rangeLabel}'),
      );
}

Future<void> _signOut(BuildContext context, WidgetRef ref) async {
  final app = ref.app, router = GoRouter.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('تسجيل الخروج؟'),
      content: const Text('ملفات الأطفال وتقدّمهم تبقى على هذا الجهاز.'),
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
  await app.read(accountRepositoryProvider).signOut();
  app.invalidate(accountProvider);
  router.go('/');
}

Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
  // الحذف من الشبكة قد يطول، ومن خرج من الصفحة قبله يصله ما جرى.
  final app = ref.app, router = GoRouter.of(context);
  final messages = ScaffoldMessenger.of(context);
  final password = TextEditingController();
  // حساب جوجل يتأكد باختيار حساب جوجل من جديد بدل كلمة المرور.
  final isGoogle =
      ref.read(accountProvider).valueOrNull?.method == SignInMethod.google;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: const Text('حذف الحساب نهائيًا؟'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
              'سيُحذف حساب ولي الأمر، وملفات كل الأطفال وتقدّمهم من السحابة ومن هذا الجهاز. لا يمكن التراجع.'),
          const SizedBox(height: 12),
          if (isGoogle)
            const Text('سنطلب منك اختيار حساب جوجل للتأكيد.')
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
  if (ok != true) return;
  try {
    final accounts = app.read(accountRepositoryProvider);
    await deleteFamilyAccount(
      accounts: accounts,
      store: accounts.isReal ? app.read(cloudStoreProvider) : null,
      password: password.text,
    );
    // تسجيلات «سمّعني» على الجهاز تُحذف مع الحساب.
    try {
      await app.read(recitationStoreProvider).deleteAll();
    } catch (_) {/* لا نوقف حذف الحساب بسبب ملفات محلية */}
    app.read(selectedChildIdProvider.notifier).state = null;
    app.invalidate(accountProvider);
    app.invalidate(childrenProvider);
    router.go('/');
  } on AccountException catch (e) {
    say(messages, e.message);
  }
}

/// الموعد المتوقع حسابيًا، ويعدّله الأهل يومًا قبله أو بعده حسب رؤية الهلال في بلدهم.
Future<void> _pickRamadanStart(BuildContext context, WidgetRef ref) async {
  final app = ref.app;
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
            child: Text(gregorianLabel(d) + (d == e ? ' (المتوقع)' : '')),
          ),
      ],
    ),
  );
  if (picked == null) return;
  await app
      .read(settingsRepositoryProvider)
      .write('ramadan_start', picked.toIso8601String().substring(0, 10));
  app.invalidate(ramadanStartProvider);
}
