import 'package:flutter/material.dart';

/// خانة كلمة مرور: تُكتب مخفية، وعين في طرفها تُظهرها لمن أراد أن يتأكد مما كتب.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.decoration,
    this.autofillHints = const [AutofillHints.password],
    this.onChanged,
    this.onDone,
  });

  final TextEditingController controller;
  final InputDecoration decoration;
  final Iterable<String> autofillHints;
  final ValueChanged<String>? onChanged;

  /// زر «تم» في الكيبورد.
  final VoidCallback? onDone;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextField(
        controller: widget.controller,
        obscureText: _hidden,
        // ولا يتعلّمها الكيبورد ولا يصحّحها وهي ظاهرة.
        enableSuggestions: false,
        autocorrect: false,
        textDirection: TextDirection.ltr,
        autofillHints: widget.autofillHints,
        onChanged: widget.onChanged,
        onSubmitted: (_) => widget.onDone?.call(),
        decoration: widget.decoration.copyWith(
          suffixIcon: IconButton(
            tooltip: _hidden ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
            icon: Icon(_hidden
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined),
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
        ),
      );
}
