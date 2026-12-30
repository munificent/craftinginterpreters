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

  /// The tag for the first snippet where this line appears in the book.
  final CodeTag2 start;

  /// The tag for the last snippet where this line is removed, or `null` if the
  /// line reaches the end of the book.
  final CodeTag2? end;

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
    // If we haven't reached this line's snippet yet.
    if (tag < start) return false;

    // If we are past the snippet where it is removed.
    if (end case var end? when tag >= end) return false;

    return true;
  }
}
