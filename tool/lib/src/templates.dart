/// Creates the data map and renders the Betwixt templates.
library;

import 'dart:io';

import 'package:betwixt/betwixt.dart';
import 'package:path/path.dart' as p;

import 'model/book.dart';
import 'model/page.dart';
import 'util/text.dart';

/// Maintains the cache of compiled templates and provides data to them.
class Templates {
  /// The directory where template files can be found.
  final String _templateDirectory;

  final Map<String, Template> _templates = {};

  Templates([String? templateDirectory])
    : _templateDirectory = templateDirectory ?? p.join('asset', 'template');

  Future<String> render(
    Book book,
    Page page,
    String body, {
    String? template,
    bool? isKindle,
  }) async {
    var part = page.part?.title;

    var up = 'Table of Contents';
    if (part != null) {
      up = part;
    } else if (page.title == 'Table of Contents') {
      up = 'Crafting Interpreters';
    }

    Map<String, dynamic>? prev;
    if (book.adjacentPage(page, -1) case var previousPage?) {
      prev = {'file': previousPage.fileName, 'title': previousPage.title};
    }

    Map<String, dynamic>? next;
    if (book.adjacentPage(page, 1) case var nextPage?) {
      next = {
        'file': nextPage.fileName,
        'title': nextPage.title,
        'type': nextPage.isChapter ? 'Chapter' : 'Part',
      };
    }

    var chapters = <Map<String, dynamic>>[
      if (page.isPart) ..._makeChapterList(page),
    ];

    var isFrontmatter = const {
      'Acknowledgements',
      'Dedication',
    }.contains(page.title);

    // TODO: Now that we're using Betwixt, we can probably simplify a lot of
    // this and maybe also make some of it lazy.
    var data = <String, dynamic>{
      'is_chapter': part != null,
      'is_part': part == null && !isFrontmatter,
      'is_frontmatter': isFrontmatter,
      if (isKindle != null) ...<String, dynamic>{
        'is_epub': !isKindle,
        'is_kindle': isKindle,
      },
      'title': page.title,
      'part': part,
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
      'number': page.numberString,
      'prev': prev,
      'next': next,
      'up': up,
      'up_file': toFileName(up),
      // TODO: Only need this for contents page.
      'part_1': _makePartData(book, 0),
      'part_2': _makePartData(book, 1),
      'part_3': _makePartData(book, 2),
    };

    var compiled = await _load(template ?? page.template);
    return compiled.render(data);
  }

  Map<String, dynamic> _makePartData(Book book, int partIndex) {
    var partPage = book.parts[partIndex];
    return {
      'title': partPage.title,
      'number': partPage.numberString,
      'file': partPage.fileName,
      'chapters': _makeChapterList(partPage),
    };
  }

  List<Map<String, dynamic>> _makeChapterList(Page part) {
    return [
      for (var chapter in part.chapters)
        {
          'title': chapter.title,
          'number': chapter.numberString,
          'file': chapter.fileName,
          'design_note': chapter.designNote?.replaceAll("'", '&rsquo;'),
        },
    ];
  }

  Future<Template> _load(String name) async {
    var existing = _templates[name];
    if (existing != null) return existing;

    var path = p.join(_templateDirectory, '$name.html');
    var template = await Template.compile(
      File(path).readAsStringSync(),
      path,
      loader: (include) =>
          File(p.join(_templateDirectory, '$include.html')).readAsString(),
    );

    // TODO: Better error handling.
    if (template == null) {
      throw Exception('Failed to compile template "$name".');
    }

    _templates[name] = template;
    return template;
  }
}
