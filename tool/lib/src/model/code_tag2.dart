import '../util/ordering.dart' show Ordering;
import 'book2.dart';

class CodeTag2 with Ordering<CodeTag2> implements Comparable<CodeTag2> {
  /// The chapter where this tag appears.
  final BookPage chapter;

  /// The name of this code snippet.
  final String name;

  /// The zero-based index of the tag in the order that it appears on the page.
  final int _index;

  /// Number of preceding lines of context to show.
  final int contextBefore;

  /// Number of trailing lines of context to show.
  final int contextAfter;

  /// Whether to show location information.
  final bool showLocation;

  factory CodeTag2(
    BookPage chapter,
    String name,
    int index,
    int beforeCount,
    int afterCount,
    bool showLocation,
  ) {
    // Hackish. Always want "not-yet" to be the last tag even if it appears
    // before a real tag. That ensures we can push it for other tags that have
    // been named.
    if (name == 'not-yet') index = 9999;

    return CodeTag2._(
      chapter,
      name,
      index,
      beforeCount,
      afterCount,
      showLocation,
    );
  }

  CodeTag2._(
    this.chapter,
    this.name,
    this._index,
    this.contextBefore,
    this.contextAfter,
    this.showLocation,
  );

  /// Gets the name of the directory used for this tag when the code is split
  /// at this tag's snippet.
  String get directory => '${_index.toString().padLeft(2, '0')}-$name';

  @override
  int compareTo(CodeTag2 other) {
    var pageOrder = chapter.orderIndex.compareTo(other.chapter.orderIndex);
    if (pageOrder != 0) return pageOrder;

    return _index.compareTo(other._index);
  }

  @override
  String toString() => 'Tag(${chapter.fileName} / $name)';
}
