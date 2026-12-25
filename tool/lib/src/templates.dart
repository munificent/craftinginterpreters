/// Creates the data map and renders the Betwixt templates.
library;

import 'dart:io';

import 'package:betwixt/betwixt.dart';
import 'package:path/path.dart' as p;

import 'book.dart';
import 'page.dart';
import 'text.dart';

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

    var previousPage = book.adjacentPage(page, -1);
    var nextPage = book.adjacentPage(page, 1);
    String? nextType;
    if (nextPage != null && nextPage.isChapter) {
      nextType = 'Chapter';
    } else if (nextPage != null && nextPage.isPart) {
      nextType = 'Part';
    }

    var chapters = <Map<String, dynamic>>[];
    if (page.isPart) {
      chapters = _makeChapterList(page);
    }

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
      'sections': _makeSections(page),
      'chapters': chapters,
      'design_note': page.designNote,
      'has_design_note': page.designNote != null,
      'has_challenges': page.hasChallenges,
      'has_number': page.numberString != '',
      'number': page.numberString,
      // Previous page.
      'has_prev': previousPage != null,
      'prev': previousPage?.title,
      'prev_file': previousPage?.fileName,
      // Next page.
      'has_next': nextPage != null,
      'next': nextPage?.title,
      'next_file': nextPage?.fileName,
      'next_type': nextType,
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

  List<Map<String, dynamic>> _makeSections(Page page) {
    return <Map<String, dynamic>>[
      for (var header in page.headers.values)
        if (!header.isSpecial && header.level == 2)
          {
            'name': header.name,
            'anchor': header.anchor,
            'index': header.headerIndex,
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
