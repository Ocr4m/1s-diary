import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Directories whose source shows text to the parent.
const List<String> SCANNED_DIRECTORIES = <String>['lib/ui', 'lib/app'];
const String ALLOW_LIST_PATH = 'test/l10n/non_translatable_strings.txt';

/// Where a string literal is user-visible copy: as the first argument of `Text(`, as the value of
/// a widget argument that shows text, after `=>` or in a ternary branch, or as a string constant.
final RegExp _literalStart = RegExp(
  r'''(?:\bText\(\s*(?:const\s+)?|\b(?:title|label|tooltip|semanticsLabel|semanticLabel|hintText|labelText|helperText|errorText|subtitle|message|content|child)\s*:\s*(?:const\s+)?(?:Text\(\s*(?:const\s+)?)?|=>\s*|\?\s*|:\s+|\bconst String \w+ =\s*)(['"])((?:\\.|(?!\1).)*)\1''',
  dotAll: true,
);
final RegExp _interpolation = RegExp(r'\$\{[^}]*\}|\$\w+');
final RegExp _letter = RegExp(r'\p{L}', unicode: true);

Set<String> _allowed() {
  return File(ALLOW_LIST_PATH)
      .readAsLinesSync()
      .where((line) => line.trim().isNotEmpty && !line.startsWith('#'))
      .toSet();
}

/// Without comments, which may quote strings; line numbers stay the same.
String _withoutComments(String source) {
  return source.split('\n').map((line) => line.trimLeft().startsWith('//') ? '' : line).join('\n');
}

List<String> findHardcodedStrings() {
  final allowed = _allowed();
  final found = <String>[];
  for (final directory in SCANNED_DIRECTORIES) {
    final files = Directory(directory)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart') && !file.path.contains('/l10n/'));
    for (final file in files) {
      final source = _withoutComments(file.readAsStringSync());
      for (final match in _literalStart.allMatches(source)) {
        final literal = match.group(2)!;
        // `'$day'` or `'+$spares'` have no words to translate.
        if (!_letter.hasMatch(literal.replaceAll(_interpolation, '')) ||
            allowed.contains(literal)) {
          continue;
        }
        final line = '\n'.allMatches(source.substring(0, match.start)).length + 1;
        found.add('${file.path}:$line: "$literal"');
      }
    }
  }
  return found;
}

void main() {
  test('noHardcodedStrings', () {
    expect(
      findHardcodedStrings(),
      isEmpty,
      reason:
          'Move these into lib/l10n/app_en.arb and app_de.arb, or list them in $ALLOW_LIST_PATH.',
    );
  });
}
