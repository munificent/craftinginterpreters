import '../util/extensions.dart';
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

/// The hard-coded metadata about the book that is encoded directly in the
/// source code here: the table of contents, chapter order, etc.
class BookInfo {
  static List<PartInfo> get parts => _instance._parts;
  static List<MatterInfo> get frontmatter => _instance._frontmatter;
  static List<PageInfo> get pages => _instance._pages;

  static PageInfo findPage(String fileName) {
    var page = _instance._pagesByFilename[fileName];
    if (page != null) return page;

    throw ArgumentError('No page matching filename "$fileName".');
  }

  /// Gets the [PageInfo] that is [offset] pages before or after this one.
  static PageInfo? adjacentPage(PageInfo start, int offset) {
    var index = start.orderIndex + offset;
    if (index < 0 || index >= _instance._pages.length) return null;
    return _instance._pages[index];
  }

  /// The lazy-initialized singleton instance.
  static final _instance = BookInfo._();

  final List<PartInfo> _parts = [];
  final List<MatterInfo> _frontmatter = [];
  final List<PageInfo> _pages = [];
  final Map<String, PageInfo> _pagesByFilename = {};

  BookInfo._() {
    var partIndex = 1;
    var chapterIndex = 1;

    for (var (partTitle, pageTitles) in _tableOfContents.pairs) {
      // Front- and backmatter have no names, pages, or numbers.
      var partNumber = '';
      var inMatter = partTitle == '' || partTitle == 'Backmatter';
      if (!inMatter) {
        partNumber = partIndex.roman;
        partIndex += 1;
      }

      // There is no part page for the frontmatter.
      PartInfo? partPage;
      if (partTitle != '') {
        partPage = PartInfo(partNumber, partTitle, _pagesByFilename.length);
        _addPage(partPage);
        _parts.add(partPage);
      }

      for (var pageTitle in pageTitles) {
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
          var matterPage = MatterInfo(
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

  void _addPage(PageInfo page) {
    assert(_pages.length == page.orderIndex);
    _pagesByFilename[page.fileName] = page;
    _pages.add(page);
  }
}

/// The information about a page (in the web sense) in the book that is
/// hardcoded here and won't change as a result of assets being edited.
sealed class PageInfo implements Comparable<PageInfo> {
  /// The reader-facing part or chapter number like "III" or "13".
  final String number;
  final String title;

  /// The numeric linear ordering of all pages in the book.
  final int orderIndex;

  new(this.number, this.title, this.orderIndex);

  /// The title of the page that contains this one.
  String get parentTitle => switch (title) {
    'Table of Contents' => 'Crafting Interpreters',
    _ => 'Table of Contents',
  };

  String get fileName => toFileName(title);

  String get shortName {
    var words = title.split(' ');
    var word = words.first.toLowerCase();
    if (word == 'a' || word == 'the') word = words[1].toLowerCase();

    return 'chap${number.padLeft(2, '0')}_$word';
  }

  /// The file name of the Betwixt template used to render this page to HTML.
  String get template => switch (title) {
    'Crafting Interpreters' => 'index',
    'Table of Contents' => 'contents',
    _ => 'page',
  };

  /// The code language used for this chapter page or `null` if this isn't one
  /// of the main chapter pages.
  String? get language => null;

  @override
  int compareTo(PageInfo page) => orderIndex.compareTo(page.orderIndex);
}

class MatterInfo extends PageInfo {
  new(super.number, super.title, super.orderIndex);
}

class ChapterPage extends PageInfo {
  /// The [Part] that contains this chapter.
  final PartInfo part;

  new(super.number, super.title, this.part, super.orderIndex);

  @override
  String get parentTitle => part.title;

  @override
  String? get language => switch (part.title) {
    'A Tree-Walk Interpreter' => 'java',
    'A Bytecode Virtual Machine' => 'c',
    _ => null,
  };
}

class PartInfo extends PageInfo {
  final List<ChapterPage> chapters = [];

  new(super.number, super.title, super.orderIndex);
}
