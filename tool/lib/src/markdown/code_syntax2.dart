import 'package:markdown/markdown.dart';

import '../highlighter.dart';
import '../model/code_tag2.dart';
import '../model/format.dart';
import '../model/page2.dart';
import '../model/snippet2.dart';
import '../util/extensions.dart';
import '../util/text.dart';

/// Recognizes `^code` tags and inserts the relevant snippet.
class CodeTagBlockSyntax2 extends BlockSyntax {
  static final _startPattern = RegExp(r'\^code ([a-z0-9-]+)');

  final Page2 _page;
  final Format _format;
  final Map<CodeTag2, Snippet2> _snippets;

  CodeTagBlockSyntax2(this._page, this._format, this._snippets);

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
    var snippet = _snippets[codeTag]!;
    var snippetText = _format.isPrint
        ? _buildSnippetXml(_page, codeTag)
        : _buildSnippet(codeTag, snippet);
    return Text(snippetText);
  }

  String _buildSnippet(CodeTag2 tag, Snippet2 snippet) {
    // NOTE: If you change this, be sure to update the baked-in example snippet
    // in introduction.md.

    // if (snippet == null) {
    //   print('Undefined snippet ${tag.name}');
    //   return '<strong>ERROR: Missing snippet ${tag.name}</strong>\n';
    // }

    var location = <String>[];
    if (tag.showLocation) location = _locationHtmlLines(snippet);

    var buffer = StringBuffer();
    buffer.write('<div class="codehilite">');

    if (snippet.contextBefore.isNotEmpty) {
      _writeContextHtml(
        _format,
        buffer,
        snippet.contextBefore,
        cssClass: snippet.added.isNotEmpty ? 'insert-before' : null,
      );
    }

    if (snippet.addedComma case var addedComma?) {
      var commaLine = highlightCode(
        snippet.sourceFile.language,
        [addedComma],
        _format,
        preClass: 'insert-before',
      );
      var comma = commaLine.lastIndexOf(',');
      buffer.write(commaLine.substring(0, comma));
      buffer.write('<span class="insert-comma">,</span>');
      buffer.write(commaLine.substring(comma + 1));
    }

    if (tag.showLocation && !_format.isEBook) {
      var lines = location.join('<br>\n');
      buffer.writeln('<div class="source-file">$lines</div>');
    }

    var added = highlightCode(
      snippet.sourceFile.language,
      snippet.added,
      _format,
      preClass: tag.beforeCount > 0 || tag.afterCount > 0 ? 'insert' : null,
    );
    buffer.write(added);

    if (snippet.contextAfter.isNotEmpty) {
      _writeContextHtml(
        _format,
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

  List<String> _locationHtmlLines(Snippet2 snippet) {
    var result = ['<em>${snippet.sourceFile.nicePath}</em>'];

    var html = snippet.location.toHtml(
      snippet.precedingLocation,
      snippet.removed,
    );
    if (html != null) result.add(html);

    if (snippet.removed.isNotEmpty && snippet.added.isNotEmpty) {
      result.add(
        'replace ${snippet.removed.length} line${pluralize(snippet.removed)}',
      );
    } else if (snippet.removed.isNotEmpty && snippet.added.isEmpty) {
      result.add(
        'remove ${snippet.removed.length} line${pluralize(snippet.removed)}',
      );
    }

    if (snippet.addedComma != null) {
      result.add('add <em>&ldquo;,&rdquo;</em> to previous line');
    }

    return result;
  }
}

String _buildSnippetXml(Page2 page, CodeTag2 tag) {
  var buffer = StringBuffer();

  // if (tag.showLocation) buffer.writeln(snippet.locationXml);

  // var contextBefore = _buildContextBefore(page, tag, snippet);
  // if (contextBefore.isNotEmpty) {
  //   _writeContextXml(buffer, contextBefore, 'before');
  // }

  // if (snippet.addedComma != null) {
  //   // TODO: How should this look in print?
  //   buffer.write('TODO added comma');
  // }

  // // Use different tags based on whether there is context before, after,
  // // neither, or both.
  // String insertTag;
  // if (tag.beforeCount > 0) {
  //   if (tag.afterCount > 0) {
  //     insertTag = 'interpreter-between';
  //   } else {
  //     insertTag = 'interpreter-after';
  //   }
  // } else {
  //   if (tag.afterCount > 0) {
  //     insertTag = 'interpreter-before';
  //   } else {
  //     insertTag = 'interpreter';
  //   }
  // }

  // if (contextBefore.isNotEmpty) buffer.writeln();
  // buffer.write('<$insertTag>');

  // var code = highlightCode(
  //   snippet.sourceFile.language,
  //   snippet.added,
  //   Format.print,
  // );
  // // Discard the trailing newline so we don't end up with a blank paragraph
  // // in InDesign.
  // code = code.trimTrailingNewline();

  // // Replace newlines with soft breaks so that InDesign treats the entire
  // // snippet as a single paragraph and keeps it together.
  // code = code.replaceAll('\n', '&#x2028;');

  // buffer.write(code);
  // buffer.write('</$insertTag>');

  // var contextAfter = _buildContextAfter(page, tag, snippet);
  // if (contextAfter.isNotEmpty) {
  //   buffer.writeln();
  //   _writeContextXml(buffer, contextAfter, 'after');
  // }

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
