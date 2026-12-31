import 'dart:async';

import 'package:percolator/percolator.dart';

import '../markdown/markdown.dart';
import '../medium.dart';
import '../model/book.dart';
import '../model/code_tag.dart';
import '../model/page_content.dart';
import '../model/snippet.dart';

/// Generates XML pages from Markdown and source code.
class XmlBuilder extends Builder<PageContent> {
  @override
  bool matches(Key key, PageContent page) {
    // Only generate XML files for chapters.
    return page.info is ChapterPage;
  }

  @override
  Future<void> build(BuildContext context, Key key, PageContent page) async {
    // TODO: Some copy/paste between here and HtmlBuilder.
    // Look up all the snippets.
    var snippets = <CodeTag, Snippet>{
      for (var codeTag in page.codeTags.all)
        codeTag: context.input<Snippet>(
          Key.join('snippet', page.info.fileName, codeTag.name),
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

    print('Generated XML for "${page.info.title}"');
  }
}
