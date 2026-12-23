import 'package:chromatophore/chromatophore.dart' as chroma;

import 'format.dart';
import 'term.dart' as term;

/// Takes a string of source code and returns a block of HTML or XML with spans
/// for syntax highlighting.
///
/// Wraps the result in a <pre> tag with the given [preClass].
String highlightCode(
  String language,
  List<String> lines,
  Format format, {
  String? preClass,
  int indent = 0,
}) {
  // If the snippet has indentation from the Markdown, remove it.
  if (indent > 0) {
    lines = [
      for (var line in lines)
        if (line.length > indent) line.substring(indent) else line,
    ];
  }

  var buffer = StringBuffer();
  buffer.write('<pre');

  if (preClass != null) {
    buffer.write(' class="$preClass"');
  }

  buffer.write('>');

  // The HTML spec mandates that a leading newline after '<pre>' is ignored.
  // https://html.spec.whatwg.org/#element-restrictions
  // Some snippets deliberately start with a newline which needs to be
  // preserved, so output an extra (discarded) newline in that case.
  if (format.isWeb && lines.first.isEmpty) {
    buffer.writeln();
  }

  if (_languages[language] ?? chroma.Language.find(language)
      case var chromaLanguage?) {
    buffer.write(
      chroma.highlight(chromaLanguage, lines.join('\n'), _formatter),
    );
  } else {
    print('no language for $language');
    buffer.writeAll(lines, '\n');
  }

  buffer.writeln();
  buffer.write('</pre>');

  return buffer.toString();
}

void checkLineLength(String line) {
  final asideCommentPattern = RegExp(r' +// \[([-a-z0-9]+)\]');
  final asideWithCommentPattern = RegExp(r' +// (.+) \[([-a-z0-9]+)\]');

  line = line.replaceAll(asideCommentPattern, '');
  line = line.replaceAll(asideWithCommentPattern, '');

  if (line.length <= _maxLineLength) return;

  print(
    line.substring(0, _maxLineLength) +
        term.red(line.substring(_maxLineLength)),
  );
}

const _maxLineLength = 67;

// TODO: Will probably need to use a different formatter to get XML output
// working again now that this is using Chromatophore.
final chroma.Formatter _formatter = chroma.HtmlFormatter({
  chroma.Category.annotation: 'a',
  chroma.Category.comment: 'c',
  chroma.Category.stringEscape: 'e',
  chroma.Category.identifier: 'i',
  chroma.Category.keyword: 'k',
  chroma.Category.number: 'n',
  chroma.Category.string: 's',
  chroma.Category.typeName: 't',
  chroma.Category.preprocessor: 'a',
});

final Map<String, chroma.Language> _languages = {
  'ebnf': chroma.Language()
    // Color ALL_CAPS terminals like types to make them distinct.
    ..regExp(r'[A-Z][A-Z0-9_]+', chroma.Category.typeName)
    ..commonRules(),
  'lox': chroma.Language()
    ..keywords(
      chroma.Category.keyword,
      'and class else false fun for if nil or print return super this true var '
      'while',
    )
    ..commonRules(),
  'js': chroma.Language.javaScript,
  'c++': chroma.Language.cPlusPlus,
};

extension on chroma.Language {
  // TODO: Copied from Chromatophore. Expose somehow.
  void commonRules() {
    doubleQuotedString();

    regExp(r'[0-9]+\.[0-9]+f?', chroma.Category.number); // Float.
    regExp(r'0x[0-9a-fA-F]+', chroma.Category.number); // Hex integer.
    regExp(r'[0-9]+[Lu]?', chroma.Category.number); // Integer.

    regExp(r'//.*', chroma.Category.lineComment); // Line comment.
    // Capitalized type name.
    regExp(r'[A-Z][A-Za-z0-9_]*', chroma.Category.typeName);

    // Other identifiers or keywords.
    regExp(r'[a-zA-Z_][a-zA-Z0-9_]*', chroma.Category.identifier);
  }

  // TODO: Copied from Chromatophore. Expose somehow.
  void doubleQuotedString() {
    regExp(r'"', chroma.Category.string).push('double string');

    ruleSet('double string', () {
      regExp('"', chroma.Category.string).pop();
      regExp(r'\\.', chroma.Category.stringEscape);
      regExp('.', chroma.Category.string);
    });
  }
}
