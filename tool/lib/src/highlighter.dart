import 'dart:convert';

import 'package:chromatophore/chromatophore.dart';
import 'package:chromatophore/rules.dart';

import 'model/format.dart';
import 'util/term.dart' as term;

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

  if (format.isWeb) {
    buffer.write('<pre');

    if (preClass != null) {
      buffer.write(' class="$preClass"');
    }

    buffer.write('>');
  }

  // The HTML spec mandates that a leading newline after '<pre>' is ignored.
  // https://html.spec.whatwg.org/#element-restrictions
  // Some snippets deliberately start with a newline which needs to be
  // preserved, so output an extra (discarded) newline in that case.
  if (format.isWeb && lines.first.isEmpty) {
    buffer.writeln();
  }

  if (_languages[language] ?? Language.find(language)
      case var chromaLanguage?) {
    buffer.write(
      highlight(
        chromaLanguage,
        lines.join('\n'),
        format.isPrint ? const _XmlFormatter() : _htmlFormatter,
      ),
    );
  } else {
    buffer.writeAll(lines, '\n');
  }

  buffer.writeln();

  if (format.isWeb) {
    buffer.write('</pre>');
  }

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

// TODO: For the EPUB output, should use `code` tags instead of `span`.
final Formatter _htmlFormatter = HtmlFormatter({
  Category.annotation: 'a',
  Category.comment: 'c',
  Category.stringEscape: 'e',
  Category.identifier: 'i',
  Category.keyword: 'k',
  Category.number: 'n',
  Category.string: 's',
  Category.typeName: 't',
  Category.preprocessor: 'a',
});

final Map<String, Language> _languages = {
  'ebnf': Language()
    // Color ALL_CAPS terminals like types to make them distinct.
    ..regExp(r'[A-Z][A-Z0-9_]+', Category.typeName)
    ..commonRules(),
  'lox': Language()
    ..keywords(
      Category.keyword,
      'and class else false fun for if nil or print return super this true var '
      'while',
    )
    ..commonRules(),
  'js': Language.javaScript,
  'c++': Language.cPlusPlus,
};

extension on Language {
  void commonRules() {
    doubleQuotedString();

    float();
    hexInteger();
    integer();
    cLineComment();

    // Capitalized type name.
    regExp(r'[A-Z][A-Za-z0-9_]*', Category.typeName);

    // Other identifiers or keywords.
    regExp(r'[a-zA-Z_][a-zA-Z0-9_]*', Category.identifier);
  }
}

class _XmlFormatter implements Formatter {
  static const _escape = HtmlEscape(
    HtmlEscapeMode(escapeLtGt: true, escapeQuot: true, escapeApos: true),
  );

  static const _tags = {
    Category.comment: 'comment',
    Category.keyword: 'keyword',
  };

  const _XmlFormatter();

  @override
  String format(Iterable<Token> tokens) {
    var buffer = StringBuffer();

    for (var token in tokens) {
      // Only highlight keywords and comments in XML.
      String? tag;
      for (
        Category? category = token.category;
        tag == null && category != null;
        category = category.parent
      ) {
        tag = _tags[category];
      }

      if (tag != null) buffer.write('<$tag>');
      buffer.write(_escape.convert(token.text));
      if (tag != null) buffer.write('</$tag>');
    }

    return buffer.toString();
  }
}
