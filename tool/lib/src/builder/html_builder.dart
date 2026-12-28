import 'dart:async';

import 'package:betwixt/betwixt.dart';
import 'package:percolator/percolator.dart';

import '../book_data.dart';
import '../markdown/markdown.dart';
import '../model/book2.dart';
import '../model/code_tag2.dart';
import '../model/medium.dart';
import '../model/page2.dart';
import '../model/snippet2.dart';

/// Aside comment marker in highlighted code.
final _asideHighlightedCommentPattern = RegExp(
  r' ?<span class="c">// \[([-a-z0-9]+)\] *</span>',
);

/// Aside comment marker in highlighted code with a comment too.
final _asideHighlightedWithCommentPattern = RegExp(
  r' ?<span class="c">// (.+) \[([-a-z0-9]+)\] *</span>',
);

/// Aside comment marker in context lines which are not syntax highlighted.
final _asideCommentPattern = RegExp(r' +// \[([-a-z0-9]+)\]');

/// Aside comment marker in context lines which are not syntax highlighted with
/// a comment too.
final _asideWithCommentPattern = RegExp(r' +// (.+) \[([-a-z0-9]+)\]');

/// Generates HTML pages from Markdown and source code.
class HtmlBuilder extends Builder<Page2> {
  @override
  Future<void> build(BuildContext context, Key key, Page2 page) async {
    print('build html for $key');
    var bookPage = Book2.instance.findPage(key.basenameWithoutExtension);

    // var proseCount = 0;
    // var codeLineCount = 0;
    // for (var line in page.lines) {
    //   proseCount += line.wordCount;
    // }

    // var wordCount = proseCount;
    // for (var tag in page.codeTags) {
    //   var snippet = book.findSnippet(tag);
    //   if (snippet == null) {
    //     print('No snippet for $tag');
    //     continue;
    //   }

    //   codeLineCount += snippet.added.length;
    //   for (var line in snippet.added) {
    //     wordCount += line.wordCount;
    //   }
    //   for (var line in snippet.contextBefore) {
    //     wordCount += line.wordCount;
    //   }
    //   for (var line in snippet.contextAfter) {
    //     wordCount += line.wordCount;
    //   }
    // }

    // Look up all the snippets.
    var snippets = <CodeTag2, Snippet2>{
      for (var codeTag in page.codeTags.values)
        codeTag: context.input<Snippet2>(
          Key.join('snippet', bookPage.fileName, codeTag.name),
        ),
    };

    var body = renderMarkdown(bookPage, page, Medium.web, snippets);
    var template = context.input<Template>(
      Key('template/${bookPage.template}.html'),
    );
    var data = buildTemplateData(context, bookPage, page, body, Medium.web);
    var output = await template.render(data);

    // Turn aside markers in code into spans. In the empty span case, insert a
    // zero-width space because Chrome seems to lose the span's position if it
    // has no content.
    // <span class="c">// [repl]</span>
    // TODO: Do this directly in the syntax highlighter instead of after the
    // fact.
    output = output.replaceAllMapped(
      _asideHighlightedCommentPattern,
      (match) => '<span name="${match[1]}"> </span>',
    );
    output = output.replaceAllMapped(
      _asideHighlightedWithCommentPattern,
      (match) => '<span class="c" name="${match[2]}">// ${match[1]}</span>',
    );
    output = output.replaceAllMapped(
      _asideCommentPattern,
      (match) => '<span name="${match[1]}"> </span>',
    );
    output = output.replaceAllMapped(
      _asideWithCommentPattern,
      (match) => '<span name="${match[2]}">// ${match[1]}</span>',
    );

    // var words = '$wordCount words';
    // if (codeLineCount > 0) words += ', $codeLineCount loc';
    // words = term.gray('($words)');

    // var number = '';
    // if (page.numberString.isNotEmpty) {
    //   number = '${page.numberString}. ';
    // }

    // if (page.isChapter) {
    //   print("  ${term.green('✓')} $number${page.title} $words");
    // } else {
    //   print("${term.green('✓')} $number${page.title} $words");
    // }

    // Write the output.
    var htmlKey = Key.join(
      'site',
      key.relativeTo('page'),
    ).changeExtension('html');
    context.output(htmlKey, output);
  }
}
