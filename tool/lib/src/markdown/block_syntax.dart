import 'package:markdown/markdown.dart';

import '../format.dart';
import '../page.dart';

/// Parses atx-style headers like `## Header` and gives them the book's special
/// handling:
///
/// - Generates anchor links.
/// - Includes the section numbers.
class BookHeaderSyntax extends BlockSyntax {
  /// Leading `#` define atx-style headers.
  static final _headerPattern = RegExp(r'^(#{1,6}) (.*)$');

  final Page _page;
  final Format _format;

  @override
  RegExp get pattern => _headerPattern;

  BookHeaderSyntax(this._page, this._format);

  @override
  Node parse(BlockParser parser) {
    var header = _page.headers[parser.current.content]!;
    parser.advance();

    if (_format.isPrint) {
      return Element('h${header.level}', [UnparsedContent(header.name)]);
    }

    var number = '';
    var dot = _format.isEBook ? '.' : '&#8202;.&#8202;';
    if (!header.isSpecial) {
      number = '${_page.numberString}$dot${header.headerIndex}';
      if (header.subheaderIndex != null) {
        number += '$dot${header.subheaderIndex}';
      }
    }

    Element link;
    if (_format.isEBook) {
      var text = header.name;
      if (!header.isSpecial) text = '$number $text';
      link = Element('a', [UnparsedContent(text)]);
    } else {
      link = Element('a', [
        if (!header.isSpecial) Element('small', [Text(number)]),
        UnparsedContent(header.name),
      ]);
    }
    link.attributes['href'] = '#${header.anchor}';
    link.attributes['id'] = header.anchor;

    return Element('h${header.level}', [link]);
  }
}
