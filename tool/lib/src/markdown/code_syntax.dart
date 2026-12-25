import 'package:markdown/markdown.dart';
import 'package:tool/src/util/extensions.dart';

import '../highlighter.dart';
import '../model/book.dart';
import '../model/code_tag.dart';
import '../model/format.dart';
import '../model/page.dart';
import '../model/snippet.dart';
import '../util/text.dart';

/// Custom code block formatter that uses our syntax highlighter.
class HighlightedCodeBlockSyntax extends BlockSyntax {
  static final _codeFencePattern = RegExp(r'^(\s*)```(.*)$');

  final Format _format;

  @override
  RegExp get pattern => _codeFencePattern;

  HighlightedCodeBlockSyntax(this._format);

  @override
  bool canParse(BlockParser parser) =>
      pattern.firstMatch(parser.current.content) != null;

  @override
  List<Line?> parseChildLines(BlockParser parser) {
    var childLines = <Line?>[];
    parser.advance();

    while (!parser.isDone) {
      if (pattern.firstMatch(parser.current.content) == null) {
        childLines.add(parser.current);
        parser.advance();
      } else {
        parser.advance();
        break;
      }
    }

    return childLines;
  }

  @override
  Node parse(BlockParser parser) {
    // Get the syntax identifier, if there is one.
    var (indent, language) = pattern.match2(parser.current.content)!;

    var childLines = parseChildLines(parser);

    String code;
    if (language == 'text') {
      // Don't syntax highlight text.
      var buffer = StringBuffer();
      if (!_format.isPrint) {
        buffer.write('<pre>');

        // The HTML spec mandates that a leading newline after '<pre>' is
        // ignored.
        // https://html.spec.whatwg.org/#element-restrictions
        // Some snippets deliberately start with a newline which needs to be
        // preserved, so output an extra (discarded) newline in that case.
        if (_format.isWeb && childLines.first!.content.isEmpty) {
          buffer.writeln();
        }
      }

      for (var line in childLines) {
        // Strip off any leading indentation.
        if (line!.content.length > indent.length) {
          line = Line(line.content.substring(indent.length));
        }
        checkLineLength(line.content);

        buffer.write(line.content.escapeHtml);
        if (_format.isPrint) {
          // Soft break, so that the code stays one paragraph.
          buffer.write('&#x2028;');
        } else {
          buffer.writeln();
        }
      }

      if (!_format.isPrint) buffer.write('</pre>');

      code = buffer.toString();
    } else {
      // TODO: Can we get rid of this conversion from lines to strings?
      code = highlightCode(
        language,
        childLines.map((line) => line!.content).toList(),
        _format,
        indent: indent.length,
      );
    }

    if (_format.isPrint) {
      // Remove the trailing newline since we'll write a newline after the
      // "</pre>" and we don't want InDesign to insert a blank paragraph.
      code = code.trimTrailingNewline();

      // Replace newlines with soft breaks so that InDesign treats the entire
      // snippet as a single paragraph and keeps it together.
      code = code.replaceAll('\n', '&#x2028;');

      // Don't wrap in a div for XML.
      return Element.text('pre', code);
    }

    var element = Element.text('div', code);
    element.attributes['class'] = 'codehilite';
    return element;
  }
}

/// Recognizes `^code` tags and inserts the relevant snippet.
class CodeTagBlockSyntax extends BlockSyntax {
  static final _startPattern = RegExp(r'\^code ([a-z0-9-]+)');

  final Book _book;
  final Page _page;
  final Format _format;

  CodeTagBlockSyntax(this._book, this._page, this._format);

  @override
  RegExp get pattern => _startPattern;

  @override
  bool canParse(BlockParser parser) =>
      pattern.firstMatch(parser.current.content) != null;

  @override
  Node parse(BlockParser parser) {
    var name = pattern.match1(parser.current.content)!;
    parser.advance();

    var codeTag = _page.findCodeTag(name);
    String snippet;
    if (_format.isPrint) {
      snippet = _buildSnippetXml(codeTag, _book.findSnippet(codeTag)!);
    } else {
      snippet = _buildSnippet(_format, codeTag, _book.findSnippet(codeTag));
    }
    return Text(snippet);
  }
}

String _buildSnippet(Format format, CodeTag tag, Snippet? snippet) {
  // NOTE: If you change this, be sure to update the baked in example snippet
  // in introduction.md.

  if (snippet == null) {
    print('Undefined snippet ${tag.name}');
    return '<strong>ERROR: Missing snippet ${tag.name}</strong>\n';
  }

  var location = <String>[];
  if (tag.showLocation) location = snippet.locationHtmlLines;

  var buffer = StringBuffer();
  buffer.write('<div class="codehilite">');

  if (snippet.contextBefore.isNotEmpty) {
    _writeContextHtml(
      format,
      buffer,
      snippet.contextBefore,
      cssClass: snippet.added.isNotEmpty ? 'insert-before' : null,
    );
  }

  if (snippet.addedComma case var addedComma?) {
    var commaLine = highlightCode(
      snippet.file.language,
      [addedComma],
      format,
      preClass: 'insert-before',
    );
    var comma = commaLine.lastIndexOf(',');
    buffer.write(commaLine.substring(0, comma));
    buffer.write('<span class="insert-comma">,</span>');
    buffer.write(commaLine.substring(comma + 1));
  }

  if (tag.showLocation && !format.isEBook) {
    var lines = location.join('<br>\n');
    buffer.writeln('<div class="source-file">$lines</div>');
  }

  var added = highlightCode(
    snippet.file.language,
    snippet.added,
    format,
    preClass: tag.beforeCount > 0 || tag.afterCount > 0 ? 'insert' : null,
  );
  buffer.write(added);

  if (snippet.contextAfter.isNotEmpty) {
    _writeContextHtml(
      format,
      buffer,
      snippet.contextAfter,
      cssClass: snippet.added.isNotEmpty ? 'insert-after' : null,
    );
  }

  buffer.writeln('</div>');

  if (tag.showLocation) {
    var lines = location.join(', ');
    buffer.writeln('<div class="source-file-narrow">$lines</div>');
  }

  return buffer.toString();
}

String _buildSnippetXml(CodeTag tag, Snippet snippet) {
  var buffer = StringBuffer();

  if (tag.showLocation) buffer.writeln(snippet.locationXml);

  if (snippet.contextBefore.isNotEmpty) {
    _writeContextXml(buffer, snippet.contextBefore, 'before');
  }

  if (snippet.addedComma != null) {
    // TODO: How should this look in print?
    buffer.write('TODO added comma');
  }

  // Use different tags based on whether there is context before, after,
  // neither, or both.
  String insertTag;
  if (tag.beforeCount > 0) {
    if (tag.afterCount > 0) {
      insertTag = 'interpreter-between';
    } else {
      insertTag = 'interpreter-after';
    }
  } else {
    if (tag.afterCount > 0) {
      insertTag = 'interpreter-before';
    } else {
      insertTag = 'interpreter';
    }
  }

  if (snippet.contextBefore.isNotEmpty) buffer.writeln();
  buffer.write('<$insertTag>');

  var code = highlightCode(snippet.file.language, snippet.added, Format.print);
  // Discard the trailing newline so we don't end up with a blank paragraph
  // in InDesign.
  code = code.trimTrailingNewline();

  // Replace newlines with soft breaks so that InDesign treats the entire
  // snippet as a single paragraph and keeps it together.
  code = code.replaceAll('\n', '&#x2028;');

  buffer.write(code);
  buffer.write('</$insertTag>');

  if (snippet.contextAfter.isNotEmpty) {
    buffer.writeln();
    _writeContextXml(buffer, snippet.contextAfter, 'after');
  }

  return buffer.toString();
}

void _writeContextHtml(
  Format format,
  StringBuffer buffer,
  List<String> lines, {
  String? cssClass,
}) {
  buffer.write('<pre');
  if (cssClass != null) buffer.write(' class="$cssClass"');
  buffer.write('>');

  // The HTML spec mandates that a leading newline after '<pre>' is ignored.
  // https://html.spec.whatwg.org/#element-restrictions
  // Some snippets deliberately start with a newline which needs to be
  // preserved, so output an extra (discarded) newline in that case.
  if (format.isWeb && lines.first.isEmpty) buffer.writeln();

  for (var line in lines) {
    buffer.writeln(line.escapeHtml);
  }

  buffer.write('</pre>');
}

void _writeContextXml(StringBuffer buffer, List<String> lines, String tag) {
  if (lines.isEmpty) return;

  buffer.write('<context-$tag>');
  var first = true;
  for (var line in lines) {
    // Soft break, so that the context stays one paragraph.
    if (!first) buffer.write('&#x2028;');
    first = false;
    buffer.write(line.escapeHtml);
  }
  buffer.write('</context-$tag>');
}
