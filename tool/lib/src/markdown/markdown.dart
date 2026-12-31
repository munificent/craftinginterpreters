import 'package:markdown/markdown.dart' hide HtmlRenderer;

import '../medium.dart';
import '../model/code_tag.dart';
import '../model/page_content.dart';
import '../model/snippet.dart';
import 'block_syntax.dart';
import 'code_syntax.dart';
import 'html_renderer.dart';
import 'inline_syntax.dart';
import 'xml_renderer.dart';

String renderMarkdown(
  PageContent page,
  Medium media,
  Map<CodeTag, Snippet> snippets,
) {
  var document = Document(
    blockSyntaxes: [
      BookHeadingSyntax(page, media),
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
