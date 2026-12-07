/// يحوّل الأرقام الهندية-العربية (٠١٢٣…) في أي قيمة إلى أرقام إنجليزية (0123…).
/// قرار صاحب المشروع (٧ ديسمبر ٢٠٢٦): كل الأرقام في التطبيق بالإنجليزي.
String displayDigits(Object value) {
  final s = value.toString();
  final out = StringBuffer();
  for (final unit in s.codeUnits) {
    if (unit >= 0x0660 && unit <= 0x0669) {
      out.writeCharCode(0x30 + unit - 0x0660);
    } else if (unit == 0x066B) {
      out.write('.'); // الفاصلة العشرية
    } else if (unit == 0x066A) {
      out.write('%');
    } else {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}
