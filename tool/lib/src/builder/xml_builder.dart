import 'dart:async';

import 'package:percolator/percolator.dart';

import '../markdown/markdown.dart';
import '../model/book2.dart';
import '../model/code_tag2.dart';
import '../model/format.dart';
import '../model/page2.dart';
import '../model/snippet2.dart';

/// Generates XML pages from Markdown and source code.
class XmlBuilder extends Builder<Page2> {
  @override
  bool matches(Key key, Page2 _) {
    // Only generate XML files for chapters.
    var bookPage = Book2.instance.findPage(key.basenameWithoutExtension);
    return bookPage is ChapterPage;
  }

  @override
  Future<void> build(BuildContext context, Key key, Page2 page) async {
    // TODO: Make this a getter in Page2?
    var bookPage = Book2.instance.findPage(key.basenameWithoutExtension);

    // TODO: Some copy/paste between here and HtmlBuilder.
    // Look up all the snippets.
    var snippets = <CodeTag2, Snippet2>{
      for (var codeTag in page.codeTags.values)
        codeTag: context.input<Snippet2>(
          Key.join('snippet', bookPage.fileName, codeTag.name),
        ),
    };

    var xml = renderMarkdown2(bookPage, page, Format.print, snippets);

    // Write the output.
    var xmlKey = Key.join(
      'build',
      'xml',
      key.relativeTo('page'),
    ).changeExtension('xml');
    context.output(xmlKey, xml);
  }
}
