final _marks = RegExp('[\u0610-\u061A\u0640\u064B-\u065F\u0670]');
final _alefs = RegExp('[أإآٱ]');

/// يوحّد الكتابة قبل البحث: بلا تشكيل ولا تطويل، والألفات واحدة، و«ة» كـ«ه»
/// و«ى» كـ«ي»، فيجد «الاخلاص» درسَ «الإخلاص».
String foldArabic(String s) => s
    .replaceAll(_marks, '')
    .replaceAll(_alefs, 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .toLowerCase()
    .trim();
