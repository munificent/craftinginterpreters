import 'dart:async';

import 'package:percolator/percolator.dart';

import '../markdown/markdown.dart';
import '../model/book.dart';
import '../model/code_tag.dart';
import '../model/medium.dart';
import '../model/page.dart';
import '../model/snippet.dart';

/// Generates XML pages from Markdown and source code.
class XmlBuilder extends Builder<Page> {
  @override
  bool matches(Key key, Page page) {
    // Only generate XML files for chapters.
    return page.bookPage is ChapterPage;
  }

  @override
  Future<void> build(BuildContext context, Key key, Page page) async {
    // TODO: Some copy/paste between here and HtmlBuilder.
    // Look up all the snippets.
    var snippets = <CodeTag, Snippet>{
      for (var codeTag in page.allCodeTags)
        codeTag: context.input<Snippet>(
          Key.join('snippet', page.bookPage.fileName, codeTag.name),
        ),
    };

    var xml = renderMarkdown(page, Medium.print, snippets);

    // Write the output.
    var xmlKey = Key.join(
      'build',
      'xml',
      key.relativeTo('page'),
    ).changeExtension('xml');
    context.output(xmlKey, xml);

    print('Generated XML for "${page.bookPage.title}"');
  }
}
