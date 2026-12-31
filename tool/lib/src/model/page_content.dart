import '../util/extensions.dart';
import '../util/text.dart';
import 'book.dart';
import 'code_tag.dart';

final _codePattern = RegExp(r'^\^code ([-a-z0-9]+)( \(([^)]+)\))?$');
final _headingPattern = RegExp(r'^(#{1,3}) ');
final _beforePattern = RegExp(r'(\d+) before');
final _afterPattern = RegExp(r'(\d+) after');

/// The data for a page (in the web sense) parsed from the Markdown file.
///
/// This is separate from [PageInfo] to distinguish between data which may need
/// to be rebuilt because of file changes versus data that is fixed and won't
/// change while the build is running.
class PageContent {
  static const String _omit = 'omit';
  static const String _notYet = 'not-yet';

  final PageInfo info;
  final List<String> lines;
  final Map<String, Heading> headings;
  final bool hasChallenges;

  /// The name of the design note in this page, or `null` if there is none.
  final String? designNote;

  Iterable<CodeTag> get allCodeTags =>
      _codeTags.values.where((tag) => tag.name != _omit && tag.name != _notYet);

  final Map<String, CodeTag> _codeTags;

  /// The code tag that follows all other tags in the page.
  CodeTag get lastTag => _codeTags[_notYet]!;

  /// Parses the contents of the Markdown file for [page] to extract its metadata,
  /// code tags, section headings, etc.
  factory parse(String fileName, List<String> lines) {
    var bookPage = BookInfo.findPage(fileName);
    var headings = <String, Heading>{};
    var codeTagsByName = {
      // Add fake tags for the placeholders.
      _omit: CodeTag(bookPage, _omit, 9998, 0, 0, false),
      _notYet: CodeTag(bookPage, _notYet, 9999, 0, 0, false),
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

    return PageContent._(
      bookPage,
      lines,
      headings,
      hasChallenges,
      designNote,
      codeTagsByName,
    );
  }

  PageContent._(
    this.info,
    this.lines,
    this.headings,
    this.hasChallenges,
    this.designNote,
    this._codeTags,
  );

  CodeTag findCodeTag(String name) {
    var codeTag = _codeTags[name];
    if (codeTag != null) return codeTag;

    print(_codeTags.pairs.join('\n'));
    throw ArgumentError('No tag named "$name" in page "${info.title}".');
  }

  static CodeTag _parseCodeTAg(
    PageInfo page,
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

    return CodeTag(page, name, index, beforeCount, afterCount, showLocation);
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
