import 'package:markdown/markdown.dart' hide HtmlRenderer;

import '../model/book.dart';
import '../model/book2.dart';
import '../model/code_tag2.dart';
import '../model/format.dart';
import '../model/page.dart';
import '../model/page2.dart';
import '../model/snippet2.dart';
import 'block_syntax.dart';
import 'block_syntax2.dart';
import 'code_syntax.dart';
import 'code_syntax2.dart';
import 'html_renderer.dart';
import 'inline_syntax.dart';
import 'xml_renderer.dart';

String renderMarkdown(Book book, Page page, List<String> lines, Format format) {
  var document = Document(
    blockSyntaxes: [
      BookHeadingSyntax(page, format),
      CodeTagBlockSyntax(book, page, format),
      HighlightedCodeBlockSyntax(format),
    ],
    inlineSyntaxes: [
      // Put inline Markdown code syntax before our smart quotes so that
      // quotes inside `code` spans don't get smartened.
      CodeSyntax(),
      EllipseSyntax(format),
      ApostropheSyntax(format),
      SmartQuoteSyntax(format),
      EmDashSyntax(format),
      if (format.isPrint) NewlineSyntax(),
    ],
    extensionSet: ExtensionSet.gitHubFlavored,
  );

  var ast = document.parseLines(lines);
  if (format.isPrint) {
    return XmlRenderer().render(ast);
  } else {
    return HtmlRenderer().render(ast);
  }
}

String renderMarkdown2(
  BookPage bookPage,
  Page2 page,
  Format format,
  Map<CodeTag2, Snippet2> snippets,
) {
  var document = Document(
    blockSyntaxes: [
      BookHeadingSyntax2(bookPage, page, format),
      CodeTagBlockSyntax2(page, format, snippets),
      HighlightedCodeBlockSyntax(format),
    ],
    inlineSyntaxes: [
      // Put inline Markdown code syntax before our smart quotes so that
      // quotes inside `code` spans don't get smartened.
      CodeSyntax(),
      EllipseSyntax(format),
      ApostropheSyntax(format),
      SmartQuoteSyntax(format),
      EmDashSyntax(format),
      if (format.isPrint) NewlineSyntax(),
    ],
    extensionSet: ExtensionSet.gitHubFlavored,
  );

  var ast = document.parseLines(page.lines);
  if (format.isPrint) {
    return XmlRenderer().render(ast);
  } else {
    return HtmlRenderer().render(ast);
  }
}
