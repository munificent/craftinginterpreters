import 'code_tag2.dart';
import 'location.dart';
import 'source_file2.dart';

class Snippet2 {
  final SourceFile2 sourceFile;
  final SnippetTag tag;

  Location get location => _location!;
  Location? _location;

  // TODO: Do something with this.
  Location? get precedingLocation => _precedingLocation;
  Location? _precedingLocation;

  int _firstLine = -1;
  int _lastLine = -1;

  final List<String> added = [];
  final List<String> removed = [];

  final List<String> contextBefore = [];
  final List<String> contextAfter = [];

  /// If the snippet replaces a line with the same line but with a trailing
  /// comma, this is that line (with the comma).
  String? get addedComma => _addedComma;
  String? _addedComma;

  new(this.sourceFile, this.tag);

  void addLine(int lineIndex, SourceLine2 line) {
    if (added.isEmpty) {
      _location = line.location;
      _firstLine = lineIndex;
    }
    added.add(line.text);

    // Assume that we add lines in order.
    _lastLine = lineIndex;
  }

  void removeLine(int lineIndex, SourceLine2 line) {
    removed.add(line.text);

    // Assume that we add lines in order.
    _lastLine = lineIndex;
  }

  /// Calculate the surrounding context information for this snippet.
  void calculateContext() {
    // Shouldn't calculate context on omitted code.
    // TODO: Come up with a cleaner way to do this.
    var codeTag = tag.codeTag!;

    // Get the preceding lines.
    for (
      var i = _firstLine - 1;
      i >= 0 && contextBefore.length < codeTag.beforeCount;
      i--
    ) {
      var line = sourceFile.lines[i];
      if (!_isPresent(line)) continue;
      contextBefore.insert(0, line.text);
    }

    // Get the following lines.
    for (
      var i = _lastLine + 1;
      i < sourceFile.lines.length && contextAfter.length < codeTag.afterCount;
      i++
    ) {
      var line = sourceFile.lines[i];
      if (_isPresent(line)) contextAfter.add(line.text);
    }

    // Get the preceding location.
    // TODO: This constant is somewhat arbitrary. Come up with a more precise
    // way to track the preceding location.
    int checkedLines = 0;
    for (var i = _firstLine - 1; i >= 0 && checkedLines <= 4; i--) {
      var line = sourceFile.lines[i];
      if (!_isPresent(line)) continue;
      checkedLines++;

      // Store the most precise preceding location we find.
      if (_precedingLocation == null ||
          line.location.depth > _precedingLocation!.depth) {
        _precedingLocation = line.location;
      }
    }

    // Update the current location based on surrounding lines.
    var hasCodeBefore = contextBefore.isNotEmpty;
    var hasCodeAfter = contextAfter.isNotEmpty;
    for (var i = _firstLine - 1; !hasCodeBefore && i >= 0; i--) {
      hasCodeBefore = _isPresent(sourceFile.lines[i]);
    }

    for (
      var i = _lastLine + 1;
      !hasCodeAfter && i < sourceFile.lines.length;
      i++
    ) {
      hasCodeAfter = _isPresent(sourceFile.lines[i]);
    }

    if (!hasCodeBefore) {
      _location = Location(null, hasCodeAfter ? 'top' : 'new', null);
    }

    // Find line changes that just add a trailing comma.
    if (added.isNotEmpty &&
        removed.isNotEmpty &&
        added.first == '${removed.last},') {
      _addedComma = added.first;
      added.removeAt(0);
      removed.removeLast();
    }
  }

  /// Returns true if this line exists by the time we reach [tag].
  bool _isPresent(SourceLine2 line) {
    // If we haven't reached this line's snippet yet.
    if (tag < line.start) return false;

    // If we are past the snippet where it is removed.
    if (line.end case var end? when tag >= end) return false;

    return true;
  }
}
