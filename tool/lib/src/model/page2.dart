import '../model/book2.dart';
import '../model/code_tag2.dart';
import '../util/extensions.dart';
import '../util/text.dart';

final _codePattern = RegExp(r'^\^code ([-a-z0-9]+)( \(([^)]+)\))?$');
final _headingPattern = RegExp(r'^(#{1,3}) ');
final _beforePattern = RegExp(r'(\d+) before');
final _afterPattern = RegExp(r'(\d+) after');

// TODO: Name.
/// The data for a page parsed from the Markdown source.
class Page2 {
  static const String _omit = 'omit';
  static const String _notYet = 'not-yet';

  final BookPage bookPage;
  final List<String> lines;
  final Map<String, Heading> headings;
  final bool hasChallenges;

  /// The name of the design note in this page, or `null` if there is none.
  final String? designNote;

  Iterable<CodeTag2> get allCodeTags =>
      _codeTags.values.where((tag) => tag.name != _omit && tag.name != _notYet);

  final Map<String, CodeTag2> _codeTags;

  /// The code tag that follows all other tags in the page.
  CodeTag2 get lastTag => _codeTags[_notYet]!;

  /// Parses the contents of the Markdown file for [page] to extract its metadata,
  /// code tags, section headings, etc.
  factory parse(String fileName, List<String> lines) {
    var bookPage = Book2.findPage(fileName);
    var headings = <String, Heading>{};
    var codeTagsByName = {
      // Add fake tags for the placeholders.
      _omit: CodeTag2(bookPage, _omit, 9998, 0, 0, false),
      _notYet: CodeTag2(bookPage, _notYet, 9999, 0, 0, false),
    };

    String? designNote;
    var hasChallenges = false;

    var headingIndex = 0;
    var subheadingIndex = 0;

    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];

      if (_codePattern.firstMatch(line) case var match?) {
        var codeTag = _parseCodeTAg(
          bookPage,
          codeTagsByName.length,
          match[1]!,
          match[3],
        );
        codeTagsByName[codeTag.name] = codeTag;
        continue;
      }

      if (_headingPattern.match1(line) case var headingType?) {
        // Keep track of the headings so we can add section navigation for them.
        var level = headingType.length;
        var name = line.substring(level).trim().pretty;

        if (level == 2) {
          headingIndex += 1;
          subheadingIndex = 0;
        } else if (level == 3) {
          subheadingIndex += 1;
        }

        var heading = Heading(
          level,
          headingIndex,
          level == 3 ? subheadingIndex : null,
          name,
        );

        if (heading.isChallenges) hasChallenges = true;
        if (heading.isDesignNote) {
          designNote = heading.name.substring('Design Note: '.length);
        }

        headings[line] = heading;
      }
    }

    return Page2._(
      bookPage,
      lines,
      headings,
      hasChallenges,
      designNote,
      codeTagsByName,
    );
  }

  Page2._(
    this.bookPage,
    this.lines,
    this.headings,
    this.hasChallenges,
    this.designNote,
    this._codeTags,
  );

  CodeTag2 findCodeTag(String name) {
    var codeTag = _codeTags[name];
    if (codeTag != null) return codeTag;

    print(_codeTags.pairs.join('\n'));
    throw ArgumentError('No tag named "$name" in page "${bookPage.title}".');
  }

  static CodeTag2 _parseCodeTAg(
    BookPage page,
    int index,
    String name,
    String? options,
  ) {
    // Parse the location annotations after the name, if present.
    var showLocation = true;
    var beforeCount = 0;
    var afterCount = 0;

    if (options != null) {
      for (var option in options.split(', ')) {
        if (option == 'no location') {
          showLocation = false;
          continue;
        }

        if (_beforePattern.match1(option) case var count?) {
          beforeCount = int.parse(count);
          continue;
        }

        if (_afterPattern.match1(option) case var count?) {
          afterCount = int.parse(count);
          continue;
        }

        throw "Unknown code option '$option'";
      }
    }

    return CodeTag2(page, name, index, beforeCount, afterCount, showLocation);
  }
}

/// A section heading in a page.
class Heading {
  /// The heading depth: 1 is the page title, 2 heading, 3 subheading.
  final int level;
  final int headingIndex;
  final int? subheadingIndex;
  final String name;

  Heading(this.level, this.headingIndex, this.subheadingIndex, this.name);

  /// Whether this heading is for the special "Challenges" or "Design Note"
  /// sections.
  bool get isSpecial => isChallenges || isDesignNote;

  bool get isChallenges {
    // Check for a subheading because there is a "Challenges" *subheading* in
    // the Introduction.
    return name == 'Challenges' && level == 2;
  }

  bool get isDesignNote => name.startsWith('Design Note:');

  String get anchor {
    if (isChallenges) return 'challenges';
    if (isDesignNote) return 'design-note';
    return toFileName(name);
  }
}
