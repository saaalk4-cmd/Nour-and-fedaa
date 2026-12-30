import 'package:flutter/material.dart';

/// بريد ولي الأمر: يُقرأ من الشمال. وإن ضاق عنه السطر نزل ما بعد الاسم تحته، ولا ينكسر
/// واحد منهما من وسطه، بل يصغر على قدّ السطر.
class EmailLine extends StatelessWidget {
  const EmailLine(this.email, {super.key, this.centered = false});

  final String email;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final at = email.indexOf('@').clamp(0, email.length);
    return Semantics(
      label: email,
      excludeSemantics: true,
      child: Align(
        alignment:
            centered ? Alignment.center : AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            alignment: centered ? WrapAlignment.center : WrapAlignment.start,
            children: [
              for (final part in [email.substring(0, at), email.substring(at)])
                FittedBox(fit: BoxFit.scaleDown, child: Text(part)),
            ],
          ),
        ),
      ),
    );
  }
}
