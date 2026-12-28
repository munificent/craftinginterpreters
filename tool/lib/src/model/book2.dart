import '../util/text.dart';

const _tableOfContents = {
  '': [
    'Crafting Interpreters',
    'Dedication',
    'Acknowledgements',
    'Table of Contents',
  ],
  'Welcome': ['Introduction', 'A Map of the Territory', 'The Lox Language'],
  'A Tree-Walk Interpreter': [
    'Scanning',
    'Representing Code',
    'Parsing Expressions',
    'Evaluating Expressions',
    'Statements and State',
    'Control Flow',
    'Functions',
    'Resolving and Binding',
    'Classes',
    'Inheritance',
  ],
  'A Bytecode Virtual Machine': [
    'Chunks of Bytecode',
    'A Virtual Machine',
    'Scanning on Demand',
    'Compiling Expressions',
    'Types of Values',
    'Strings',
    'Hash Tables',
    'Global Variables',
    'Local Variables',
    'Jumping Back and Forth',
    'Calls and Functions',
    'Closures',
    'Garbage Collection',
    'Classes and Instances',
    'Methods and Initializers',
    'Superclasses',
    'Optimization',
  ],
  'Backmatter': ['Appendix I', 'Appendix II'],
};

/// The contents of the Markdown and source files for the book, loaded and
/// parsed.
class Book2 {
  static final instance = Book2._();

  final List<PartPage> parts = [];
  final List<MatterPage> frontmatter = [];

  final List<BookPage> pages = [];
  final Map<String, BookPage> _pagesByFilename = {};

  Book2._() {
    var partIndex = 1;
    var chapterIndex = 1;
    var inMatter = false;

    // Load the pages.
    for (var partTitle in _tableOfContents.keys) {
      // Front- and backmatter have no names, pages, or numbers.
      var partNumber = '';
      inMatter = partTitle == '' || partTitle == 'Backmatter';
      if (!inMatter) {
        partNumber = partIndex.roman;
        partIndex += 1;
      }

      // There is no part page for the frontmatter.
      PartPage? partPage;
      if (partTitle != '') {
        partPage = PartPage(partNumber, partTitle, _pagesByFilename.length);
        _addPage(partPage);
        parts.add(partPage);
      }

      for (var pageTitle in _tableOfContents[partTitle]!) {
        var pageNumber = '';
        if (inMatter) {
          // Front- and backmatter chapters are specially numbered.
          if (pageTitle == 'Appendix I') {
            pageNumber = 'A1';
          } else if (pageTitle == 'Appendix II') {
            pageNumber = 'A2';
          }
        } else {
          pageNumber = chapterIndex.toString();
          chapterIndex++;
        }

        if (partPage != null) {
          var chapterPage = ChapterPage(
            pageNumber,
            pageTitle,
            partPage,
            _pagesByFilename.length,
          );
          _addPage(chapterPage);
          partPage.chapters.add(chapterPage);
        } else {
          var matterPage = MatterPage(
            pageNumber,
            pageTitle,
            _pagesByFilename.length,
          );
          _addPage(matterPage);
          frontmatter.add(matterPage);
        }
      }
    }
  }

  BookPage findPage(String fileName) {
    var page = _pagesByFilename[fileName];
    if (page != null) return page;

    throw ArgumentError('No page matching filename "$fileName".');
  }

  /// Gets the [BookPage] [offset] pages before or after this one.
  BookPage? adjacentPage(BookPage start, int offset) {
    var index = start.orderIndex + offset;
    if (index < 0 || index >= pages.length) return null;
    return pages[index];
  }

  void _addPage(BookPage page) {
    assert(pages.length == page.orderIndex);

    _pagesByFilename[page.fileName] = page;
    pages.add(page);
  }
}

sealed class BookPage {
  /// The part or chapter number like "III" or "13".
  final String number;
  final String title;

  final int orderIndex;

  new(this.number, this.title, this.orderIndex);

  String get fileName => toFileName(title);

  String get template {
    if (title == 'Crafting Interpreters') return 'index';
    if (title == 'Table of Contents') return 'contents';
    return 'page';
  }
}

class MatterPage extends BookPage {
  new(super.number, super.title, super.orderIndex);
}

class ChapterPage extends BookPage {
  /// The [Part] that contains this chapter.
  final PartPage part;

  new(super.number, super.title, this.part, super.orderIndex);
}

class PartPage extends BookPage {
  final List<ChapterPage> chapters = [];

  new(super.number, super.title, super.orderIndex);
}
