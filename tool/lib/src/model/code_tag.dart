import '../util/ordering.dart' show Ordering;
import 'book.dart';

class CodeTag with Ordering<CodeTag> implements Comparable<CodeTag> {
  /// The chapter where this tag appears.
  final PageInfo chapter;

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

  factory CodeTag(
    PageInfo chapter,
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

    return CodeTag._(
      chapter,
      name,
      index,
      beforeCount,
      afterCount,
      showLocation,
    );
  }

  CodeTag._(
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
  bool operator ==(Object other) =>
      other is CodeTag &&
      chapter == other.chapter &&
      name == other.name &&
      _index == other._index &&
      contextBefore == other.contextBefore &&
      contextAfter == other.contextAfter &&
      showLocation == other.showLocation;

  @override
  int get hashCode => Object.hash(
    chapter,
    name,
    _index,
    contextBefore,
    contextAfter,
    showLocation,
  );

  @override
  int compareTo(CodeTag other) {
    var pageOrder = chapter.compareTo(other.chapter);
    if (pageOrder != 0) return pageOrder;

    return _index.compareTo(other._index);
  }

  @override
  String toString() => 'Tag(${chapter.fileName} / $name)';
}
