import 'package:flutter/material.dart';

/// قائمة يُختار منها واحد من [names]، بشكل التطبيق: بيضاء مستديرة، وتبقى الصفحة ظاهرة
/// حولها. و[decoration] شكل خانتها المغلقة.
class PickList<T> extends StatelessWidget {
  const PickList({
    super.key,
    required this.value,
    required this.names,
    required this.decoration,
    required this.onChanged,
  });

  final T? value;
  final Map<T, String> names;
  final InputDecoration decoration;
  final ValueChanged<T?> onChanged;

  /// ما بين طرف الخانة والكلام.
  static const sides = 12.0;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
        isExpanded: true,
        // المضغوطة يحسب لها فلاتر طولًا أقل من الخط الكبير، فيُقصّ كلامها. فنتركها
        // ونصغّر ما حولها، فتبقى بطول خانة الكتابة.
        isDense: false,
        initialValue: value,
        decoration: decoration.copyWith(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: sides, vertical: 5.5)),
        dropdownColor: Colors.white,
        borderRadius: BorderRadius.circular(18),
        menuMaxHeight: MediaQuery.sizeOf(context).height * 0.6,
        items: [
          for (final e in names.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: onChanged,
      );
}
