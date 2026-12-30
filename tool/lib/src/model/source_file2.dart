import '../util/ordering.dart';
import 'code_tag2.dart';
import 'location.dart';

/// A single source file whose code is included in the book.
class SourceFile2 {
  final String path;
  final List<SourceLine2> lines = [];

  SourceFile2(this.path);

  String get language => path.endsWith('java') ? 'java' : 'c';

  String get nicePath => path.replaceAll('com/craftinginterpreters/', '');
}

/// A line of code in a [SourceFile] and the metadata for it.
class SourceLine2 {
  final String text;
  final Location location;

  /// The name of the first snippet where this line appears in the book.
  final SnippetTag start;

  /// The name of the last snippet where this line is removed, or `null` if the
  /// line reaches the end of the book.
  final SnippetTag? end;

  SourceLine2(this.text, this.location, this.start, this.end);

  @override
  String toString() {
    var result = '${text.padRight(72)} // $start';
    if (end != null) result += ' < $end';
    return result;
  }

  /// Returns true if this line exists by the time we reach [tag], including
  /// code introduced by [tag] itself.
  bool isPresent(CodeTag2 tag) {
    if (start.codeTag == null) {
      // TODO: Not sure about this.
      return false;
    }

    // If we haven't reached this line's snippet yet.
    if (tag < start.codeTag!) return false;

    // If we are past the snippet where it is removed.
    if (end case var end? when tag >= end.codeTag!) return false;

    return true;
  }
}

// TODO: Merge this with CodeTag2?
class SnippetTag with Ordering<SnippetTag> implements Comparable<SnippetTag> {
  final String chapterTitle;
  final String name;
  // TODO: Instead of nullable, make an implicit CodeTag for omitted code.
  final CodeTag2? codeTag;

  new(this.chapterTitle, this.name, this.codeTag);

  @override
  int get hashCode => Object.hash(chapterTitle, name);

  @override
  bool operator ==(covariant SnippetTag other) =>
      chapterTitle == other.chapterTitle && name == other.name;

  @override
  String toString() => '$chapterTitle $name';

  @override
  int compareTo(SnippetTag other) {
    var codeTag = this.codeTag;
    var otherCodeTag = other.codeTag;
    if (codeTag == null) {
      if (otherCodeTag == null) {
        return 0;
      } else {
        return 1;
      }
    } else {
      if (otherCodeTag == null) {
        return -1;
      } else {
        return codeTag.compareTo(otherCodeTag);
      }
    }
  }
}
