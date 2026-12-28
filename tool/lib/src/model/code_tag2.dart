import '../util/ordering.dart';

// TODO: Not sure if still need ordering.
class CodeTag2 with Ordering<CodeTag2> implements Comparable<CodeTag2> {
  final String name;

  // TODO: Can we get rid of this?
  /// The zero-based index of the page containing this code in the order the
  /// page appears in the book.
  final int _pageIndex;

  /// The zero-based index of the tag in the order that it appears on the page.
  final int _index;

  /// Number of preceding lines of context to show.
  final int beforeCount;

  /// Number of trailing lines of context to show.
  final int afterCount;

  /// Whether to show location information.
  final bool showLocation;

  factory CodeTag2(
    String name,
    int pageIndex,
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
      name,
      pageIndex,
      index,
      beforeCount,
      afterCount,
      showLocation,
    );
  }

  CodeTag2._(
    this.name,
    this._pageIndex,
    this._index,
    this.beforeCount,
    this.afterCount,
    this.showLocation,
  );

  /// Gets the name of the directory used for this tag when the code is split
  /// at this tag's snippet.
  String get directory {
    var index = _index.toString().padLeft(2, '0');
    return '$index-$name';
  }

  @override
  int compareTo(CodeTag2 other) {
    var pageComparison = _pageIndex.compareTo(other._pageIndex);
    if (pageComparison != 0) return pageComparison;

    return _index.compareTo(other._index);
  }

  @override
  String toString() => 'Tag($_pageIndex.$_index: $name)';
}
