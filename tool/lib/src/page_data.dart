import 'dart:async';

import 'package:betwixt/betwixt.dart';
import 'package:percolator/percolator.dart';

import 'medium.dart';
import 'model/book.dart';
import 'model/page_content.dart';
import 'util/text.dart';

/// Implements the template data visible when rendering a Markdown page.
class PageData implements TemplateData {
  final BuildContext _context;
  final PageContent _page;
  final String _body;
  final Medium _medium;

  new(this._context, this._page, this._body, this._medium);

  @override
  FutureOr<Object?> lookup(String property) {
    switch (property) {
      case 'is_chapter':
        return _page.info is ChapterPage;
      case 'is_part':
        return _page.info is PartInfo;
      case 'is_frontmatter':
        return _page.info is MatterInfo;
      case 'number':
        return _page.info.number;
      case 'title':
        return _page.info.title;
      case 'body':
        return _body;
      case 'design_note':
        return _page.designNote;
      case 'has_challenges':
        return _page.hasChallenges;
      case 'up':
        return _page.info.parentTitle;
      case 'up_file':
        return toFileName(_page.info.parentTitle);

      case 'prev':
        if (BookInfo.adjacentPage(_page.info, -1) case var previousPage?) {
          return {'file': previousPage.fileName, 'title': previousPage.title};
        } else {
          return null;
        }

      case 'next':
        if (BookInfo.adjacentPage(_page.info, 1) case var nextPage?) {
          return {
            'file': nextPage.fileName,
            'title': nextPage.title,
            'type': nextPage is ChapterPage ? 'Chapter' : 'Part',
          };
        } else {
          return null;
        }

      case 'is_epub':
        return _medium == .ePub;
      case 'is_kindle':
        return _medium == .kindle;

      case 'part':
        return switch (_page.info) {
          ChapterPage(:var part) => part.title,
          _ => null,
        };

      case 'sections':
        return [
          for (var heading in _page.headings.values)
            if (!heading.isSpecial && heading.level == 2)
              {
                'name': heading.name,
                'anchor': heading.anchor,
                'index': heading.headingIndex,
              },
        ];

      case 'chapters':
        if (_page.info case PartInfo part) {
          return _listChapters(part);
        } else {
          return const [];
        }

      case 'part_1':
        return _makePartData(0);
      case 'part_2':
        return _makePartData(1);
      case 'part_3':
        return _makePartData(2);

      default:
        throw ArgumentError('Unknown template property "$property".');
    }
  }

  Map<String, dynamic> _makePartData(int partIndex) {
    var partPage = BookInfo.parts[partIndex];
    return {
      'title': partPage.title,
      'number': partPage.number,
      'file': partPage.fileName,
      'chapters': _listChapters(partPage),
    };
  }

  List<Map<String, dynamic>> _listChapters(PartInfo part) {
    return [
      for (var chapter in part.chapters)
        {
          'title': chapter.title,
          'number': chapter.number,
          'file': chapter.fileName,
          'design_note': _designNote(chapter),
        },
    ];
  }

  String? _designNote(ChapterPage chapter) {
    // TODO: Pulling the design quote name out of PageContent into a separate
    // asset would avoid rebuilding the TOC page every time any page changes,
    // since all it cares about is the names of the design notes.
    var page = _context.input<PageContent>(Key.join('page', chapter.fileName));
    return page.designNote?.replaceAll("'", '&rsquo;');
  }
}
