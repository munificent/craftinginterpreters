import 'dart:async';

import 'package:betwixt/betwixt.dart';
import 'package:percolator/percolator.dart';

import '../markdown/markdown.dart';
import '../model/book2.dart';
import '../model/code_tag2.dart';
import '../model/format.dart';
import '../model/page2.dart';
import '../model/snippet2.dart';
import '../util/text.dart';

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
    var snippets = <CodeTag2, Snippet2>{};
    // TODO: Simplify.
    for (var codeTag in page.codeTags.values) {
      var snippet = context.input<Snippet2>(
        Key.join('snippet', bookPage.fileName, codeTag.name),
      );
      snippets[codeTag] = snippet;
    }

    var body = renderMarkdown2(bookPage, page, Format.web, snippets);
    var template = context.input<Template>(
      Key('template/${bookPage.template}.html'),
    );
    var data = _templateData(context, bookPage, page, body);
    var output = await template.render(data);

    // Turn aside markers in code into spans. In the empty span case, insert a
    // zero-width space because Chrome seems to lose the span's position if it has
    // no content.
    // <span class="c">// [repl]</span>
    // TODO: Do this directly in the syntax highlighter instead of after the fact.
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

  Map<String, dynamic> _templateData(
    BuildContext context,
    BookPage bookPage,
    Page2 page,
    String body,
  ) {
    // TODO: Move this logic into BookPage?
    var up = 'Table of Contents';
    if (bookPage case ChapterPage(:var part)) {
      up = part.title;
    } else if (bookPage.title == 'Table of Contents') {
      up = 'Crafting Interpreters';
    }

    Map<String, dynamic>? prev;
    if (Book2.instance.adjacentPage(bookPage, -1) case var previousPage?) {
      prev = {'file': previousPage.fileName, 'title': previousPage.title};
    }

    Map<String, dynamic>? next;
    if (Book2.instance.adjacentPage(bookPage, 1) case var nextPage?) {
      next = {
        'file': nextPage.fileName,
        'title': nextPage.title,
        'type': nextPage is ChapterPage ? 'Chapter' : 'Part',
      };
    }

    var chapters = <Map<String, dynamic>>[
      if (bookPage is PartPage) ..._makeChapterList(context, bookPage),
    ];

    // TODO: Now that we're using Betwixt, we can probably simplify a lot of
    // this and maybe also make some of it lazy.
    var data = <String, dynamic>{
      'is_chapter': bookPage is ChapterPage,
      'is_part': bookPage is PartPage,
      'is_frontmatter': bookPage is MatterPage,
      // if (isKindle != null) ...<String, dynamic>{
      //   'is_epub': !isKindle,
      //   'is_kindle': isKindle,
      // },
      'title': bookPage.title,
      'part': bookPage is ChapterPage ? bookPage.part.title : null,
      'body': body,
      'sections': [
        for (var heading in page.headings.values)
          if (!heading.isSpecial && heading.level == 2)
            {
              'name': heading.name,
              'anchor': heading.anchor,
              'index': heading.headingIndex,
            },
      ],
      'chapters': chapters,
      'design_note': page.designNote,
      'has_challenges': page.hasChallenges,
      'number': bookPage.number,
      'prev': prev,
      'next': next,
      'up': up,
      'up_file': toFileName(up),
      // TODO: Only need this for contents page.
      // TODO: Eagerly providing this as template data to every page defeats
      // the entire purpose of using Betwixt and Percolator. This makes every
      // page depend on every other page even though only the TOC page actually
      // uses this. This giant map should become a class that lazily looks stuff
      // up.
      for (var i = 0; i < Book2.instance.parts.length; i++)
        'part_${i + 1}': _makePartData(context, i),
    };

    return data;
  }

  Map<String, dynamic> _makePartData(BuildContext context, int partIndex) {
    var partPage = Book2.instance.parts[partIndex];

    return {
      'title': partPage.title,
      'number': partPage.number,
      'file': partPage.fileName,
      'chapters': _makeChapterList(context, partPage),
    };
  }

  List<Map<String, dynamic>> _makeChapterList(
    BuildContext context,
    PartPage part,
  ) {
    return [
      for (var chapter in part.chapters)
        {
          'title': chapter.title,
          'number': chapter.number,
          'file': chapter.fileName,
          'design_note': _designNote(context, chapter),
        },
    ];
  }

  String? _designNote(BuildContext context, ChapterPage chapter) {
    var page = context.input<Page2>(Key.join('page', chapter.fileName));
    return page.designNote?.replaceAll("'", '&rsquo;');
  }
}
