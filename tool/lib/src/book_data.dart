import 'package:percolator/percolator.dart';

import 'model/book2.dart';
import 'model/medium.dart';
import 'model/page2.dart';
import 'util/text.dart';

Map<String, dynamic> buildTemplateData(
  BuildContext context,
  Page2 page,
  String body,
  Medium medium,
) {
  // TODO: Move this logic into BookPage?
  var up = 'Table of Contents';
  if (page.bookPage case ChapterPage(:var part)) {
    up = part.title;
  } else if (page.bookPage.title == 'Table of Contents') {
    up = 'Crafting Interpreters';
  }

  Map<String, dynamic>? prev;
  if (Book2.instance.adjacentPage(page.bookPage, -1) case var previousPage?) {
    prev = {'file': previousPage.fileName, 'title': previousPage.title};
  }

  Map<String, dynamic>? next;
  if (Book2.instance.adjacentPage(page.bookPage, 1) case var nextPage?) {
    next = {
      'file': nextPage.fileName,
      'title': nextPage.title,
      'type': nextPage is ChapterPage ? 'Chapter' : 'Part',
    };
  }

  var chapters = <Map<String, dynamic>>[
    if (page.bookPage case PartPage partPage)
      ..._makeChapterList(context, partPage),
  ];

  // TODO: Now that we're using Betwixt, we can probably simplify a lot of
  // this and maybe also make some of it lazy.
  var data = <String, dynamic>{
    'is_chapter': page.bookPage is ChapterPage,
    'is_part': page.bookPage is PartPage,
    'is_frontmatter': page.bookPage is MatterPage,
    if (medium.isEBook) ...<String, dynamic>{
      'is_epub': medium == .ePub,
      'is_kindle': medium == .kindle,
    },
    'title': page.bookPage.title,
    'part': page.bookPage is ChapterPage
        // TODO: Ugly.
        ? (page.bookPage as ChapterPage).part.title
        : null,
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
    'number': page.bookPage.number,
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
