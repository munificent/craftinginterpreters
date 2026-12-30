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

// TODO: Better names for all this.
/// The hard-coded metadata about the book that is encoded directly in the
/// source code here: the table of contents, chapter order, etc.
class Book2 {
  static List<PartPage> get parts => _instance._parts;
  static List<MatterPage> get frontmatter => _instance._frontmatter;
  static List<BookPage> get pages => _instance._pages;

  static BookPage findPage(String fileName) {
    var page = _instance._pagesByFilename[fileName];
    if (page != null) return page;

    throw ArgumentError('No page matching filename "$fileName".');
  }

  /// Gets the [BookPage] [offset] pages before or after this one.
  static BookPage? adjacentPage(BookPage start, int offset) {
    var index = start.orderIndex + offset;
    if (index < 0 || index >= _instance._pages.length) return null;
    return _instance._pages[index];
  }

  /// The lazy-initialized singleton instance.
  static final _instance = Book2._();

  final List<PartPage> _parts = [];
  final List<MatterPage> _frontmatter = [];
  final List<BookPage> _pages = [];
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
        _parts.add(partPage);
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
          _frontmatter.add(matterPage);
        }
      }
    }
  }

  void _addPage(BookPage page) {
    assert(_pages.length == page.orderIndex);

    _pagesByFilename[page.fileName] = page;
    _pages.add(page);
  }
}

sealed class BookPage {
  /// The part or chapter number like "III" or "13".
  final String number;
  final String title;

  final int orderIndex;

  new(this.number, this.title, this.orderIndex);

  String get fileName => toFileName(title);

  String get shortName {
    var words = title.split(' ');
    var word = words.first.toLowerCase();
    if (word == 'a' || word == 'the') word = words[1].toLowerCase();

    return 'chap${number.padLeft(2, '0')}_$word';
  }

  String get template {
    if (title == 'Crafting Interpreters') return 'index';
    if (title == 'Table of Contents') return 'contents';
    return 'page';
  }

  /// The code language used for this chapter page or `null` if this isn't one
  /// of the main chapter pages.
  String? get language {
    if (this case ChapterPage(:var part)) {
      if (part.title == 'A Tree-Walk Interpreter') return 'java';
      if (part.title == 'A Bytecode Virtual Machine') return 'c';
    }
    return null;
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
