import 'package:flutter/material.dart';

import '../../domain/arabic_digits.dart';
import '../theme/app_theme.dart';
import 'said.dart';

/// أربع نقاط ولوحة أرقام.
/// يستدعي [onCompleted] عند اكتمال 4 أرقام ثم يفرّغ الحقل. وبلا [onCompleted]
/// لا تُلمس الأرقام. و[onCancel] مفتاح «إلغاء» في الخانة الفارغة بجوار الصفر.
class PinEntry extends StatefulWidget {
  const PinEntry(
      {super.key, required this.onCompleted, this.error, this.onCancel});

  final ValueChanged<String>? onCompleted;
  final String? error;
  final VoidCallback? onCancel;

  @override
  State<PinEntry> createState() => _PinEntryState();
}

class _PinEntryState extends State<PinEntry> {
  String _value = '';

  void _tap(String d) {
    if (_value.length >= 4) return;
    setState(() => _value += d);
    if (_value.length == 4) {
      final done = _value;
      Future.microtask(() {
        if (!mounted) return;
        setState(() => _value = '');
        widget.onCompleted?.call(done);
      });
    }
  }

  void _back() {
    if (_value.isEmpty) return;
    setState(() => _value = _value.substring(0, _value.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    // على الشاشة القصيرة تقصر المفاتيح، فتبقى اللوحة كلها ظاهرة.
    final height = (MediaQuery.sizeOf(context).height / 10).clamp(54.0, 72.0);
    final cancel = widget.onCancel;
    VoidCallback? open(VoidCallback tap) =>
        widget.onCompleted == null ? null : tap;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 4; i++)
              Container(
                key: ValueKey('pin_dot_$i'),
                margin: const EdgeInsets.symmetric(horizontal: 10),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      i < _value.length ? AppColors.gold : Colors.transparent,
                  border: Border.all(color: AppColors.deepGold, width: 2.5),
                ),
              ),
          ],
        ),
        Container(
          // مكانه محفوظ، فلا تتحرك المفاتيح حين يظهر.
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: switch (widget.error) {
            null => null,
            // عدّ تنازلي: في سطر واحد دائمًا، ولا يُنطق كل ثانية.
            final left when widget.onCompleted == null => FittedBox(
                fit: BoxFit.scaleDown, child: Said(left, spoken: false)),
            final why => Said(why),
          },
        ),
        // لوحة الأرقام من اليمين للشمال: 1 على اليمين، والمسح تحت على الشمال.
        Column(
          children: [
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
            ])
              _KeyRow(height, [
                for (final d in row) _DigitKey(d, onTap: open(() => _tap(d))),
              ]),
            _KeyRow(height, [
              cancel == null
                  ? const SizedBox(width: _Key.width + 2 * _Key.gap)
                  : _CancelKey(onTap: cancel),
              _DigitKey('0', onTap: open(() => _tap('0'))),
              _BackKey(onTap: open(_back)),
            ]),
          ],
        ),
      ],
    );
  }
}

class _KeyRow extends StatelessWidget {
  const _KeyRow(this.height, this.children);
  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        margin: EdgeInsets.symmetric(vertical: height / 12),
        child: Row(
            mainAxisAlignment: MainAxisAlignment.center, children: children),
      );
}

/// مفتاح يملأ ارتفاع صفّه. وبلا [onTap] باهت لا يُلمس.
class _Key extends StatelessWidget {
  const _Key(this.name,
      {required this.color,
      this.edge = BorderSide.none,
      required this.onTap,
      required this.child});

  static const width = 72.0, gap = 6.0;

  final String name;
  final Color color;
  final BorderSide edge;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        margin: const EdgeInsets.symmetric(horizontal: gap),
        child: Opacity(
          opacity: onTap == null ? 0.35 : 1,
          child: Material(
            color: color,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20), side: edge),
            child: InkWell(
              key: ValueKey('key_$name'),
              borderRadius: BorderRadius.circular(20),
              onTap: onTap,
              child: Center(child: child),
            ),
          ),
        ),
      );
}

class _DigitKey extends StatelessWidget {
  const _DigitKey(this.digit, {required this.onTap});

  final String digit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _Key(
        digit,
        color: Colors.white,
        edge: BorderSide(
            color: AppColors.navy.withValues(alpha: 0.14), width: 1.5),
        onTap: onTap,
        child: Text(
          displayDigits(digit),
          style: const TextStyle(
            fontSize: 30,
            height: 1,
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
          ),
        ),
      );
}

class _BackKey extends StatelessWidget {
  const _BackKey({required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _Key(
        'back',
        color: AppColors.terracotta,
        onTap: onTap,
        child: const Icon(Icons.backspace_outlined, color: Colors.white),
      );
}

class _CancelKey extends StatelessWidget {
  const _CancelKey({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Key(
        'cancel',
        color: Colors.transparent,
        onTap: onTap,
        child: const Text('إلغاء',
            style: TextStyle(
                color: AppColors.navy,
                fontSize: 16,
                fontWeight: FontWeight.w700)),
      );
}
