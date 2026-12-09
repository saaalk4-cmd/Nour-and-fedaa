import 'dart:convert';
import 'dart:math';

/// قطعة في متجر الحديقة: يشتريها الطفل بنجومه ويضعها حيث يحب.
/// الرسومات ملصقات زخرفية من كانفا (بلا نص ولا أشخاص).
class GardenItem {
  const GardenItem(this.id, this.name, this.price, {this.size = 1});

  final String id;
  final String name;
  final int price;

  /// الحجم النسبي في الحديقة (الشجرة أكبر من الزهرة).
  final double size;

  String get asset => 'assets/brand/garden/$id.webp';
}

const gardenShop = <GardenItem>[
  GardenItem('bush', 'شجيرة مزهرة', 2, size: 0.8),
  GardenItem('tulips', 'زهور التوليب', 3, size: 0.8),
  GardenItem('roses', 'شجيرة الورد', 3, size: 0.85),
  GardenItem('sunflower', 'عبّاد الشمس', 3, size: 0.9),
  GardenItem('lantern', 'فانوس', 5, size: 0.85),
  GardenItem('bench', 'مقعد خشبي', 5),
  GardenItem('birdhouse', 'بيت العصافير', 5, size: 0.95),
  GardenItem('bunny', 'أرنب', 6, size: 0.7),
  GardenItem('apple', 'شجرة التفاح', 8, size: 1.4),
  GardenItem('palm', 'نخلة', 8, size: 1.5),
  GardenItem('olive', 'شجرة الزيتون', 8, size: 1.35),
  GardenItem('lemon', 'شجرة الليمون', 8, size: 1.35),
  GardenItem('blossom', 'شجرة الأزهار', 10, size: 1.45),
  GardenItem('bridge', 'جسر صغير', 10, size: 1.2),
  GardenItem('well', 'بئر الماء', 10, size: 1.1),
  GardenItem('arch', 'قوس الورد', 12, size: 1.3),
  GardenItem('pond', 'بركة البط', 12, size: 1.3),
  GardenItem('fountain', 'نافورة', 15, size: 1.3),
];

GardenItem? gardenItemById(String id) {
  for (final i in gardenShop) {
    if (i.id == id) return i;
  }
  return null;
}

/// قطعة في الحديقة ومكانها (نسبة من العرض والارتفاع، 0–1).
class PlacedItem {
  const PlacedItem(this.id, this.x, this.y);

  final String id;
  final double x;
  final double y;

  Map<String, dynamic> toJson() => {'i': id, 'x': x, 'y': y};
}

/// حديقة الطفل التي يبنيها: ما اشتراه وأين وضعه.
/// تُحفظ على الجهاز فقط (مفتاح [key] في الإعدادات).
class GardenWorld {
  const GardenWorld({this.items = const []});

  /// أقصى عدد للقطع، لتبقى الحديقة واضحة وخفيفة على الأجهزة الضعيفة.
  static const maxItems = 40;

  static String key(int childId) => 'garden_$childId';

  final List<PlacedItem> items;

  /// النجوم المصروفة = مجموع أسعار القطع في الحديقة، فترجيع أي قطعة يرجّع
  /// نجومها كاملة، ولا تضيع نجمة لو حُذفت قطعة من المتجر في تحديث لاحق.
  int get spent =>
      items.fold(0, (s, p) => s + (gardenItemById(p.id)?.price ?? 0));

  bool get full => items.length >= maxItems;

  /// النجوم المتاحة للصرف من مجموع ما جمعه الطفل.
  int wallet(int earned) => max(0, earned - spent);

  bool canBuy(GardenItem item, int earned) =>
      !full && wallet(earned) >= item.price;

  /// يشتري القطعة ويضعها في أوسع مكان خالٍ.
  GardenWorld buy(GardenItem item, int earned) {
    if (!canBuy(item, earned)) return this;
    final (x, y) = freeSpot();
    return GardenWorld(items: [...items, PlacedItem(item.id, x, y)]);
  }

  /// حدود العشب داخل الرسمة (فوقها السور والسماء).
  static const minX = 0.06, maxX = 0.94, minY = 0.27, maxY = 0.97;

  static PlacedItem _onLawn(String id, double x, double y) =>
      PlacedItem(id, x.clamp(minX, maxX), y.clamp(minY, maxY));

  /// ينقل القطعة رقم [index] إلى مكان جديد داخل العشب.
  GardenWorld move(int index, double x, double y) {
    if (index < 0 || index >= items.length) return this;
    final next = [...items];
    next[index] = _onLawn(items[index].id, x, y);
    return GardenWorld(items: next);
  }

  /// يرجّع القطعة للمتجر وتعود نجومها كاملة، فلا يخسر الطفل شيئًا لو غيّر رأيه.
  GardenWorld remove(int index) {
    if (index < 0 || index >= items.length) return this;
    return GardenWorld(items: [...items]..removeAt(index));
  }

  /// أبعد نقطة عن القطع الموجودة من شبكة أماكن مرشّحة (نتيجة ثابتة).
  /// عند التساوي (أول قطعة مثلًا) يُفضَّل الأقرب لوسط العشب.
  (double, double) freeSpot() {
    var best = (0.5, 0.62);
    var bestScore = double.negativeInfinity;
    for (var row = 0; row < 6; row++) {
      for (var col = 0; col < 5; col++) {
        final x = 0.14 + col * 0.18;
        final y = 0.4 + row * 0.11;
        var d = 10.0;
        for (final p in items) {
          final dx = p.x - x, dy = (p.y - y) * 0.8;
          d = min(d, dx * dx + dy * dy);
        }
        final cx = x - 0.5, cy = y - 0.62;
        final score = d - (cx * cx + cy * cy) * 1e-3;
        if (score > bestScore + 1e-9) {
          bestScore = score;
          best = (x, y);
        }
      }
    }
    return best;
  }

  String encode() => jsonEncode({
        'v': 1,
        'items': [for (final p in items) p.toJson()],
      });

  /// يقرأ الحديقة المحفوظة، ويتجاهل أي بيانات تالفة أو قطعة لم تعد في المتجر.
  static GardenWorld decode(String? raw) {
    if (raw == null || raw.isEmpty) return const GardenWorld();
    Object? j;
    try {
      j = jsonDecode(raw);
    } catch (_) {
      return const GardenWorld();
    }
    final list = j is Map ? j['items'] : null;
    if (list is! List) return const GardenWorld();
    final items = <PlacedItem>[];
    for (final e in list) {
      if (items.length >= maxItems) break;
      if (e is! Map) continue;
      final id = e['i'], x = e['x'], y = e['y'];
      if (id is! String || gardenItemById(id) == null) continue;
      items.add(_onLawn(
          id, x is num ? x.toDouble() : 0.5, y is num ? y.toDouble() : 0.62));
    }
    return GardenWorld(items: items);
  }
}
