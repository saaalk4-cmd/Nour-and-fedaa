import 'dart:io';

/// الكلام المكتوب في كود التطبيق كله (lib/)، ومع كلٍّ مكانه. والتعليقات ليست منه.
Iterable<(String, String)> codeWords() sync* {
  final literal =
      RegExp("'(?:\\\\.|[^'\\\\\\n])*'" '|"(?:\\\\.|[^"\\\\\\n])*"');
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
  for (final f in files) {
    for (final (i, line) in f.readAsLinesSync().indexed) {
      if (line.trimLeft().startsWith('//')) continue;
      for (final m in literal.allMatches(line)) {
        yield ('${f.path}:${i + 1}', m[0]!);
      }
    }
  }
}
