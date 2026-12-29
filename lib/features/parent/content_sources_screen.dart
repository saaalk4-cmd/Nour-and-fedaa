import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/chip_wrap.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/text_fit.dart';
import '../../data/providers.dart';
import '../../data/repositories/content_catalog.dart';
import '../../domain/arabic_digits.dart';
import '../../domain/arabic_fold.dart';

final contentCatalogProvider = screenData<List<SourceEntry>>(
  (ref) => ContentCatalog().entries(),
);

/// ما يعرضه السجل: كله، أو ما روجع، أو ما بقي.
enum SourceFilter {
  all('الكل'),
  reviewed('تمت المراجعة'),
  waiting('قيد المراجعة');

  const SourceFilter(this.label);
  final String label;

  bool accepts(SourceEntry e) => switch (this) {
        all => true,
        reviewed => e.verified,
        waiting => !e.verified,
      };
}

/// سجل المصادر: مصدر كل درس وحالة مراجعته، ببحث وتصفية.
///
/// أكثر من ألف سطر، فلا يُبنى منها إلا ما على الشاشة.
class ContentSourcesScreen extends ConsumerStatefulWidget {
  const ContentSourcesScreen({super.key});

  @override
  ConsumerState<ContentSourcesScreen> createState() =>
      _ContentSourcesScreenState();
}

class _ContentSourcesScreenState extends ConsumerState<ContentSourcesScreen> {
  SourceFilter _filter = SourceFilter.all;
  List<String> _words = const [];

  bool _shown(SourceEntry e) =>
      _filter.accepts(e) && _words.every(e.searchText.contains);

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(contentCatalogProvider);
    return Scaffold(
      backgroundColor: const Color(0xFFF4EEE2),
      appBar: AppBar(title: const Text('سجل المصادر')),
      body: catalog.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const NotRead(forParents: true),
        data: (all) {
          final shown = [
            for (final e in all)
              if (_shown(e)) e
          ];
          return CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                sliver: SliverToBoxAdapter(child: _top(all, shown.length)),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24)
                    .clearOfSystemBar(context),
                sliver: SliverList.builder(
                  itemCount: shown.length,
                  itemBuilder: (_, i) => _SourceTile(entry: shown[i]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _top(List<SourceEntry> all, int shown) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(reviewSummary(all),
              key: const Key('sources_summary'),
              style: const TextStyle(
                  fontSize: 16, height: 1.6, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text(
              'لكل محتوى ديني مصدر معلن. «قيد المراجعة» يعني أنه لم يُعتمد بعد '
              'من مراجع. لا نكتب نص القرآن يدويًا، بل نستورده من مصدر مرخّص '
              'ونتحقق منه.'),
          const SizedBox(height: 12),
          TextField(
            key: const Key('sources_search'),
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _words = [
                  for (final w in foldArabic(v).split(RegExp(r'\s+')))
                    if (w.isNotEmpty) w
                ]),
            decoration: InputDecoration(
              hintText: 'ابحث باسم الدرس أو المصدر',
              hintMaxLines: 3,
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 10),
          ChipWrap(
            children: [
              for (final f in SourceFilter.values)
                ChoiceChip(
                  key: Key('sources_${f.name}'),
                  label: Text(f.label),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(shown == 0 ? 'لا نتائج' : 'المعروض: ${displayDigits(shown)}',
              key: const Key('sources_count'),
              style: const TextStyle(color: AppColors.navy)),
        ],
      );
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.entry});

  final SourceEntry entry;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(builder: (context, line) {
                const style = TextStyle(fontWeight: FontWeight.w700);
                const gap = 8.0;
                final name = Text(entry.title, style: style);
                final badge = _ReviewBadge(done: entry.verified);
                final room = line.maxWidth - gap - badge.width(context);
                // مع الخط الكبير لا يبقى للاسم بجانب العلامة مكان، فتنزل تحته.
                if (room < widestWord(context, [entry.title], style)) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [name, badge, const SizedBox(height: gap)],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: name),
                    const SizedBox(width: gap),
                    badge,
                  ],
                );
              }),
              Text('النوع: ${entry.typesLabel}'
                  '${entry.note == null ? '' : ' • ${entry.note}'}'),
              if (entry.sources.isNotEmpty)
                Text('المصدر: ${entry.sources.join('، ')}'),
              if (entry.audioStatus != null)
                Text('الصوت: ${entry.audioStatus}'),
            ],
          ),
        ),
      );
}

/// حالة المراجعة: علامة ملوّنة لا زر.
class _ReviewBadge extends StatelessWidget {
  const _ReviewBadge({required this.done});

  final bool done;

  static const _sides = 10.0;
  static const _style = TextStyle(fontSize: 13, fontWeight: FontWeight.w700);

  String get _label =>
      (done ? SourceFilter.reviewed : SourceFilter.waiting).label;

  double width(BuildContext context) =>
      textWidth(context, _label, _style) + 2 * _sides;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: _sides, vertical: 3),
        decoration: BoxDecoration(
          color: done ? const Color(0xFFDDF3E6) : const Color(0xFFFFF0C2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          _label,
          style: _style.copyWith(
              color: done ? const Color(0xFF14603F) : const Color(0xFF6B4A00)),
        ),
      );
}
