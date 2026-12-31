import 'package:percolator/percolator.dart';

import 'medium.dart';
import 'model/book.dart';
import 'model/page_content.dart';
import 'util/text.dart';

Map<String, dynamic> buildTemplateData(
  BuildContext context,
  PageContent page,
  String body,
  Medium medium,
) {
  Map<String, dynamic>? prev;
  if (BookInfo.adjacentPage(page.info, -1) case var previousPage?) {
    prev = {'file': previousPage.fileName, 'title': previousPage.title};
  }

  Map<String, dynamic>? next;
  if (BookInfo.adjacentPage(page.info, 1) case var nextPage?) {
    next = {
      'file': nextPage.fileName,
      'title': nextPage.title,
      'type': nextPage is ChapterPage ? 'Chapter' : 'Part',
    };
  }

  // TODO: Now that we're using Betwixt, we can probably simplify a lot of
  // this and maybe also make some of it lazy.
  var data = <String, dynamic>{
    'is_chapter': page.info is ChapterPage,
    'is_part': page.info is PartInfo,
    'is_frontmatter': page.info is MatterInfo,
    if (medium.isEBook) ...<String, dynamic>{
      'is_epub': medium == .ePub,
      'is_kindle': medium == .kindle,
    },
    'title': page.info.title,
    'part': switch (page.info) {
      ChapterPage(:var part) => part.title,
      _ => null,
    },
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
    'chapters': switch (page.info) {
      PartInfo part => _makeChapterList(context, part),
      _ => const [],
    },
    'design_note': page.designNote,
    'has_challenges': page.hasChallenges,
    'number': page.info.number,
    'prev': prev,
    'next': next,
    'up': page.info.parentTitle,
    'up_file': toFileName(page.info.parentTitle),
    // TODO: Only need this for contents page.
    // TODO: Eagerly providing this as template data to every page defeats
    // the entire purpose of using Betwixt and Percolator. This makes every
    // page depend on every other page even though only the TOC page actually
    // uses this. This giant map should become a class that lazily looks stuff
    // up.
    for (var i = 0; i < BookInfo.parts.length; i++)
      'part_${i + 1}': _makePartData(context, i),
  };

  return data;
}

Map<String, dynamic> _makePartData(BuildContext context, int partIndex) {
  var partPage = BookInfo.parts[partIndex];

  return {
    'title': partPage.title,
    'number': partPage.number,
    'file': partPage.fileName,
    'chapters': _makeChapterList(context, partPage),
  };
}

List<Map<String, dynamic>> _makeChapterList(
  BuildContext context,
  PartInfo part,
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
  var page = context.input<PageContent>(Key.join('page', chapter.fileName));
  return page.designNote?.replaceAll("'", '&rsquo;');
}
