import 'package:markdown/markdown.dart' hide HtmlRenderer;

import '../model/book2.dart';
import '../model/code_tag2.dart';
import '../model/medium.dart';
import '../model/page2.dart';
import '../model/snippet2.dart';
import 'block_syntax.dart';
import 'code_syntax.dart';
import 'html_renderer.dart';
import 'inline_syntax.dart';
import 'xml_renderer.dart';

String renderMarkdown(
  BookPage bookPage,
  Page2 page,
  Medium media,
  Map<CodeTag2, Snippet2> snippets,
) {
  var document = Document(
    blockSyntaxes: [
      BookHeadingSyntax(bookPage, page, media),
      CodeTagBlockSyntax(page, media, snippets),
      HighlightedCodeBlockSyntax(media),
    ],
    inlineSyntaxes: [
      // Put inline Markdown code syntax before our smart quotes so that
      // quotes inside `code` spans don't get smartened.
      CodeSyntax(),
      EllipseSyntax(media),
      ApostropheSyntax(media),
      SmartQuoteSyntax(media),
      EmDashSyntax(media),
      if (media.isPrint) NewlineSyntax(),
    ],
    extensionSet: ExtensionSet.gitHubFlavored,
  );

  var ast = document.parseLines(page.lines);
  if (media.isPrint) {
    return XmlRenderer().render(ast);
  } else {
    return HtmlRenderer().render(ast);
  }
}
