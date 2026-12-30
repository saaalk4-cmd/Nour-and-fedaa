import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/feedback/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/celebration.dart';
import '../../core/widgets/emoji3d.dart';
import '../../core/widgets/not_read.dart';
import '../../core/widgets/system_bar.dart';
import '../../core/widgets/tactile.dart';
import '../../core/widgets/when_ready.dart';
import '../../data/providers.dart';
import '../../domain/age_band.dart';
import '../../domain/coloring.dart';

/// خريطة مناطق الصفحة، تُقرأ مرة وتبقى (8 صفحات × نصف ميجا تقريبًا).
final regionMapProvider =
    FutureProvider.family<RegionMap, String>((ref, pageId) async {
  final page = coloringPageById(pageId)!;
  final data = await rootBundle.load(page.regions);
  return RegionMap.parse(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
});

/// كتاب التلوين: صفحات بحالتها الحالية، يختار الطفل واحدة ويلوّنها.
class ColoringBookScreen extends ConsumerWidget {
  const ColoringBookScreen({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, String id) async {
    await context.push('/coloring/$id');
    // رجع من الصفحة: نقرأ آخر ما حُفظ، وما على الشاشة يبقى حتى يصل فلا تومض.
    if (context.mounted) {
      ref.invalidate(savedForChildProvider(ColoringBook.key));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final saved = savedForChildProvider(ColoringBook.key);
    final textFree = child?.band() == AgeBand.buraem;
    final kept = ref.watch(saved);
    final b = ColoringBook.decode(kept.valueOrNull?.$2);
    return Scaffold(
      backgroundColor: const Color(0xFFFFF6E6),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: textFree ? null : const Text('لوّن'),
      ),
      // تفتح الصفحات بألوان الطفل، لا بيضاء ثم تتلوّن، ولا بيضاء إن لم تُقرأ.
      body: kept.hasError
          ? const NotRead()
          : WhenReady(
              data: [
                  saved,
                  for (final p in coloringPages) regionMapProvider(p.id)
                ],
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24)
                    .clearOfSystemBar(context),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: textFree ? 1 : 0.84,
                ),
                itemCount: coloringPages.length,
                itemBuilder: (context, i) {
                  final p = coloringPages[i];
                  final fills = b.page(p.id);
                  return Semantics(
                    label: p.name,
                    button: true,
                    excludeSemantics: true,
                    onTap:
                        child == null ? null : () => _open(context, ref, p.id),
                    child: Tactile(
                      tapKey: Key('coloring_page_${p.id}'),
                      color: Colors.white,
                      gradient: false,
                      radius: 24,
                      depth: 5,
                      padding: const EdgeInsets.all(8),
                      onTap: child == null
                          ? null
                          : () => _open(context, ref, p.id),
                      child: Column(
                        children: [
                          Expanded(
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: PageArt(
                                        page: p, fills: fills.fills, stride: 4),
                                  ),
                                ),
                                if (fills.done)
                                  const PositionedDirectional(
                                    top: 4,
                                    end: 4,
                                    child: Icon3D('star', size: 30),
                                  ),
                              ],
                            ),
                          ),
                          if (!textFree)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(p.name,
                                  style: const TextStyle(
                                      color: AppColors.navy,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800)),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              )),
    );
  }
}

/// الرسمة بألوانها: الألوان تحت، والخطوط فوقها.
class PageArt extends ConsumerWidget {
  const PageArt(
      {super.key, required this.page, required this.fills, this.stride = 1});

  final ColoringPage page;
  final Map<int, int> fills;
  final int stride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final map = ref.watch(regionMapProvider(page.id)).valueOrNull;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (map == null)
          const ColoredBox(color: Colors.white)
        else
          FillLayer(map: map, fills: fills, stride: stride),
        Image.asset(page.lines,
            // في شبكة الكتاب الصفحة صغيرة: نفك الخطوط بنص حجمها بدل 1024
            // كاملة (8 صفحات = 8 ميجا بدل 32 على الموبايلات الضعيفة).
            cacheWidth: stride > 1 ? 512 : null,
            fit: BoxFit.fill,
            excludeFromSemantics: true,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true),
      ],
    );
  }
}

/// طبقة الألوان: تُرسم بكسلاتها من خريطة المناطق كلما تغيّر لون.
class FillLayer extends StatefulWidget {
  const FillLayer(
      {super.key, required this.map, required this.fills, this.stride = 1});

  final RegionMap map;
  final Map<int, int> fills;
  final int stride;

  @override
  State<FillLayer> createState() => _FillLayerState();
}

class _FillLayerState extends State<FillLayer> {
  ui.Image? _image;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _render();
  }

  @override
  void didUpdateWidget(FillLayer old) {
    super.didUpdateWidget(old);
    if (!identical(old.fills, widget.fills) ||
        old.map != widget.map ||
        old.stride != widget.stride) {
      _render();
    }
  }

  void _render() {
    final gen = ++_generation;
    final m = widget.map, s = widget.stride;
    ui.decodeImageFromPixels(m.render(widget.fills, stride: s), m.width ~/ s,
        m.height ~/ s, ui.PixelFormat.rgba8888, (img) {
      if (!mounted || gen != _generation) {
        img.dispose();
        return;
      }
      setState(() {
        _image?.dispose();
        _image = img;
      });
    });
  }

  @override
  void dispose() {
    _generation++;
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _image == null
      ? const ColoredBox(color: Colors.white)
      : RawImage(
          image: _image, fit: BoxFit.fill, filterQuality: FilterQuality.low);
}

/// صفحة التلوين: يختار الطفل لونًا ويلمس أي جزء فيتلوّن كله.
/// يقدر يكبّر بإصبعين، ويرجع خطوة، ويبدأ الصفحة من جديد.
class ColoringPageScreen extends ConsumerStatefulWidget {
  const ColoringPageScreen({super.key, required this.pageId});

  final String pageId;

  @override
  ConsumerState<ColoringPageScreen> createState() => _ColoringPageState();
}

class _ColoringPageState extends ConsumerState<ColoringPageScreen> {
  /// null حتى يُقرأ ما لوّنه.
  ColoringBook? _book;
  int _color = 0;

  /// للرجوع خطوة: (المنطقة، لونها قبل اللمسة أو null لو كانت بيضاء).
  final _undo = <(int, int?)>[];
  bool _celebrate = false;

  ColoringPage get _page => coloringPageById(widget.pageId)!;

  void _save(int childId, ColoringBook b) {
    ref
        .read(settingsRepositoryProvider)
        .write(ColoringBook.key(childId), b.encode())
        .catchError((Object _) {});
  }

  void _paint(RegionMap map, Offset local, double side, int childId) {
    final b = _book;
    if (b == null) return;
    final region = map.at(local.dx / side, local.dy / side);
    final page = b.page(_page.id);
    final before = page.fills[region];
    final after = _color == coloringEraser ? null : _color;
    if (before == after) return;
    var next = page.paint(region, _color);
    var celebrate = false;
    if (!next.done && map.completion(next.fills) >= 0.85) {
      next = next.copyWith(done: true);
      celebrate = true;
    }
    Sfx.play(celebrate ? SfxSound.cheer : SfxSound.tap);
    final nb = b.withPage(_page.id, next);
    setState(() {
      _book = nb;
      _undo.add((region, before));
      if (celebrate) _celebrate = true;
    });
    _save(childId, nb);
  }

  void _stepBack(int childId) {
    final b = _book;
    if (b == null || _undo.isEmpty) return;
    final (region, prev) = _undo.removeLast();
    final page = b.page(_page.id);
    final nb = b.withPage(_page.id, page.paint(region, prev ?? coloringEraser));
    Sfx.play(SfxSound.step);
    setState(() {
      _book = nb;
      _celebrate = false;
    });
    _save(childId, nb);
  }

  Future<void> _startOver(int childId, bool textFree) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: textFree ? null : const Text('نبدأ الصفحة من جديد؟'),
        content: textFree
            ? const Align(heightFactor: 1, child: EmojiOrText('🧽', size: 48))
            : const Text('ستعود الرسمة بيضاء لتلوّنها كما تحب.'),
        actions: [
          TextButton(
              key: const Key('coloring_keep'),
              onPressed: () => Navigator.pop(context, false),
              child: textFree
                  ? const Icon(Icons.close_rounded, semanticLabel: 'لا')
                  : const Text('لا', style: TextStyle(fontSize: 22))),
          FilledButton(
              key: const Key('coloring_clear_yes'),
              onPressed: () => Navigator.pop(context, true),
              child: textFree
                  ? const Icon(Icons.check_rounded, semanticLabel: 'نعم')
                  : const Text('نعم', style: TextStyle(fontSize: 22))),
        ],
      ),
    );
    final b = _book;
    if (ok != true || b == null || !mounted) return;
    final nb = b.withPage(_page.id, const PageFills());
    setState(() {
      _book = nb;
      _undo.clear();
      _celebrate = false;
    });
    _save(childId, nb);
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider).valueOrNull;
    final kept = ref.watch(savedForChildProvider(ColoringBook.key));
    if (!kept.unread) _book ??= ColoringBook.decode(kept.valueOrNull?.$2);
    final textFree = child?.band() == AgeBand.buraem;
    final map = ref.watch(regionMapProvider(_page.id)).valueOrNull;
    final fills = (_book ?? const ColoringBook()).page(_page.id).fills;
    final ready = child != null && map != null && _book != null;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF6E6),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        title: textFree ? null : Text(_page.name),
        actions: [
          IconButton(
            key: const Key('coloring_undo'),
            tooltip: 'رجوع خطوة',
            iconSize: 30,
            onPressed:
                ready && _undo.isNotEmpty ? () => _stepBack(child.id) : null,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            key: const Key('coloring_clear'),
            tooltip: 'صفحة جديدة',
            iconSize: 30,
            onPressed: ready && fills.isNotEmpty
                ? () => _startOver(child.id, textFree)
                : null,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _book == null && kept.hasError
          ? const NotRead()
          : Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                  color: AppColors.navy.withValues(alpha: 0.12),
                                  blurRadius: 14,
                                  offset: const Offset(0, 5)),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          // تظهر بألوان الطفل، لا بيضاء ثم تتلوّن.
                          child: !ready
                              ? const Center(child: CircularProgressIndicator())
                              : InteractiveViewer(
                                  maxScale: 4,
                                  child: LayoutBuilder(
                                    builder: (context, box) => GestureDetector(
                                      key: const Key('coloring_canvas'),
                                      behavior: HitTestBehavior.opaque,
                                      onTapUp: (d) => _paint(
                                          map,
                                          d.localPosition,
                                          box.maxWidth,
                                          child.id),
                                      child: PageArt(page: _page, fills: fills),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                _Palette(
                  selected: _color,
                  celebrate: _celebrate,
                  textFree: textFree,
                  onPick: (c) {
                    Sfx.play(SfxSound.tap);
                    setState(() {
                      _color = c;
                      _celebrate = false;
                    });
                  },
                ),
              ],
            ),
    );
  }
}

/// علبة الألوان: صفّان كبيران، والمختار عليه علامة. الأخير ممحاة.
class _Palette extends StatelessWidget {
  const _Palette({
    required this.selected,
    required this.celebrate,
    required this.textFree,
    required this.onPick,
  });

  final int selected;
  final bool celebrate;
  final bool textFree;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + bottom),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, -4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (celebrate)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PopIn(
                child: Row(
                  key: const Key('coloring_done'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Mascot(size: 48, pose: MascotPose.cheer),
                    const SizedBox(width: 8),
                    if (textFree)
                      const Icon3D('star', size: 40)
                    else
                      const Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('لوحة رائعة! أحسنت',
                              style: TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          LayoutBuilder(builder: (context, box) {
            const perRow = 8;
            final cell = box.maxWidth / perRow;
            return Wrap(
              children: [
                for (var i = 0; i < coloringPalette.length; i++)
                  SizedBox(
                    width: cell,
                    height: cell,
                    child: Center(
                      child: _Swatch(
                        index: i,
                        size: cell - 8,
                        selected: i == selected,
                        onTap: () => onPick(i),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.index,
    required this.size,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color(coloringPalette[index]);
    final eraser = index == coloringEraser;
    return Semantics(
      label: eraser ? 'ممحاة' : 'لون ${index + 1}',
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: Key('coloring_color_$index'),
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1.08 : 0.9,
          duration: const Duration(milliseconds: 120),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                  color: selected ? AppColors.navy : const Color(0xFFE3DCCB),
                  width: selected ? 3.5 : 1.5),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 4,
                    offset: const Offset(0, 2)),
              ],
            ),
            child: eraser
                ? Icon(Icons.format_color_reset_rounded,
                    color: AppColors.navy.withValues(alpha: 0.7),
                    size: size * 0.55)
                : selected
                    ? Icon(Icons.check_rounded,
                        color: index == 2 || index == 11 || index == 12
                            ? AppColors.navy
                            : Colors.white,
                        size: size * 0.55)
                    : null,
          ),
        ),
      ),
    );
  }
}
