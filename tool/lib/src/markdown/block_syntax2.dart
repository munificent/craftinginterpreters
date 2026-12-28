import 'package:markdown/markdown.dart';

import '../model/book2.dart';
import '../model/format.dart';
import '../model/page2.dart';

/// Parses atx-style headings like `## Heading` and gives them the book's
/// special handling:
///
/// - Generates anchor links.
/// - Includes the section numbers.
class BookHeadingSyntax2 extends BlockSyntax {
  /// Leading `#` define atx-style headings.
  static final _headingPattern = RegExp(r'^(#{1,6}) (.*)$');

  final BookPage _bookPage;
  final Page2 _page;
  final Format _format;

  @override
  RegExp get pattern => _headingPattern;

  BookHeadingSyntax2(this._bookPage, this._page, this._format);

  @override
  Node parse(BlockParser parser) {
    var heading = _page.headings[parser.current.content]!;
    parser.advance();

    if (_format.isPrint) {
      return Element('h${heading.level}', [UnparsedContent(heading.name)]);
    }

    var number = '';
    var dot = _format.isEBook ? '.' : '&#8202;.&#8202;';
    if (!heading.isSpecial) {
      number = '${_bookPage.number}$dot${heading.headingIndex}';
      if (heading.subheadingIndex != null) {
        number += '$dot${heading.subheadingIndex}';
      }
    }

    Element link;
    if (_format.isEBook) {
      var text = heading.name;
      if (!heading.isSpecial) text = '$number $text';
      link = Element('a', [UnparsedContent(text)]);
    } else {
      link = Element('a', [
        if (!heading.isSpecial) Element('small', [Text(number)]),
        UnparsedContent(heading.name),
      ]);
    }
    link.attributes['href'] = '#${heading.anchor}';
    link.attributes['id'] = heading.anchor;

    return Element('h${heading.level}', [link]);
  }
}
