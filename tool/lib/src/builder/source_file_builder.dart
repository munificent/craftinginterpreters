import 'package:percolator/percolator.dart';

import '../model/code_tag2.dart';
import '../model/location.dart';
import '../model/page2.dart';
import '../model/snippet2.dart';
import '../model/source_file2.dart';
import '../util/extensions.dart';
import '../util/text.dart';

final _blockPattern = RegExp(
  r'^/\* ([A-Z][A-Za-z\s]+) ([-a-z0-9]+) < ([A-Z][A-Za-z\s]+) ([-a-z0-9]+)$',
);
final _blockSnippetPattern = RegExp(r'^/\* < ([-a-z0-9]+)$');
final _beginSnippetPattern = RegExp(r'^//> ([-a-z0-9]+)$');
final _endSnippetPattern = RegExp(r'^//< ([-a-z0-9]+)$');
final _beginChapterPattern = RegExp(r'^//> ([A-Z][A-Za-z\s]+) ([-a-z0-9]+)$');
final _endChapterPattern = RegExp(r'^//< ([A-Z][A-Za-z\s]+) ([-a-z0-9]+)$');

// Hacky regexes that matches various declarations.
final _constructorPattern = RegExp(r'^  ([A-Z][a-z]\w+)\(');
final _functionPattern = RegExp(r'(\w+)>*\*? (\w+)\(([^)]*)');
final _variablePattern = RegExp(r'^\w+\*? (\w+)(;| = )');
final _structPattern = RegExp(r'^struct (\w+)? {$');
final _typePattern = RegExp(
  r'(?:public )?(?:abstract )?(class|enum|interface) ([A-Z]\w+)',
);
final _namedTypedefPattern = RegExp(r'^typedef (enum|struct|union) (\w+) {$');
final _unnamedTypedefPattern = RegExp(r'^typedef (enum|struct|union) {$');
final _typedefNamePattern = RegExp(r'^\} (\w+);$');

/// Reserved words that can appear like a return type in a function declaration
/// but shouldn't be treated as one.
const _keywords = {'new', 'return', 'throw'};

/// Parses a source file to a [SourceFile2].
class SourceFileBuilder extends Builder<StringAsset> {
  @override
  bool matches(Key key, StringAsset _) =>
      key.isWithin('java') || key.isWithin('c');

  @override
  Future<void> build(BuildContext context, Key key, StringAsset asset) async {
    var relative = key.isWithin('java')
        ? key.relativeTo('java').toString()
        : key.relativeTo('c').toString();

    var source = await asset.readString();
    var parser = _SourceFileParser(context, relative, source);
    var sourceFile = parser.parse();

    // Create snippets from the lines in the file.
    var snippets = <CodeTag2, Snippet2>{};
    var lineIndex = 0;
    for (var line in sourceFile.lines) {
      var snippet = snippets.putIfAbsent(
        line.start,
        () => Snippet2(sourceFile, line.start),
      );
      snippet.addLine(lineIndex, line);

      if (line.end case var end?) {
        var endSnippet = snippets.putIfAbsent(
          end,
          () => Snippet2(sourceFile, end),
        );
        endSnippet.removeLine(lineIndex, line);
      }

      lineIndex++;
    }

    for (var snippet in snippets.values) {
      if (snippet.tag.name == 'not-yet') continue;
      if (snippet.tag.name == 'omit') continue;
      snippet.calculateContext();
    }

    context.output(Key.join('source', key), sourceFile);

    for (var snippet in snippets.values) {
      context.output(
        Key.join('snippet', snippet.tag.chapter.fileName, snippet.tag.name),
        snippet,
      );
    }

    print('Parsed "$key"');
  }
}

class _SourceFileParser {
  final BuildContext _context;
  final SourceFile2 _file;
  final List<String> _lines;
  final List<_ParseState> _states = [];

  Location? _unnamedTypedef;

  Location _location;
  Location? _locationBeforeBlock;

  factory _SourceFileParser(
    BuildContext context,
    String path,
    String contents,
  ) {
    var file = SourceFile2(path);

    // TODO: Hacky and probably slow. Maybe we should make a FileLinesAsset?
    var lines = contents.split('\n');
    // Remove a trailing empty line. That seems to be what readFileAsLines()
    // does too.
    if (lines.last.isEmpty) lines.removeLast();

    var location = Location(null, 'file', file.nicePath);
    return _SourceFileParser._(context, file, lines, location);
  }

  _SourceFileParser._(this._context, this._file, this._lines, this._location);

  SourceFile2 parse() {
    for (var i = 0; i < _lines.length; i++) {
      var line = _lines[i].trimRight();
      _updateLocationBefore(line, i);

      if (!_updateState(line)) {
        _file.lines.add(
          SourceLine2(line, _location, _currentState.start, _currentState.end),
        );
      }

      _updateLocationAfter(line);
    }
    return _file;
  }

  /// Keep track of the current location where the parser is in the source file.
  void _updateLocationBefore(String line, int lineIndex) {
    // See if we reached a new function or method declaration.
    if (_functionPattern.match3(line) case (var kind, var name, var signature)
        when !line.contains('#define') &&
            !_keywords.contains(kind) &&
            // Hack. Don't get caught by comments or string literals.
            !line.contains('//') &&
            !line.contains('"')) {
      var isFunctionDeclaration = line.endsWith(';');

      // Hack: Handle multi-line declarations.
      if (line.endsWith(',') && _lines[lineIndex + 1].endsWith(';')) {
        isFunctionDeclaration = true;
      }

      _location = Location(
        _location,
        _file.language == 'java' ? 'method' : 'function',
        name,
        signature: signature,
        isFunctionDeclaration: isFunctionDeclaration,
      );
    } else if (_constructorPattern.match1(line) case var name?) {
      _location = Location(_location, 'constructor', name);
    } else if (_typePattern.match2(line) case (var kind, var name)) {
      // Hack. Don't get caught by comments or string literals.
      if (!line.contains('//') && !line.contains('"')) {
        _location = Location(_location, kind, name);
      }
    } else if (_structPattern.match1(line) case var name?) {
      _location = Location(_location, 'struct', name);
    } else if (_namedTypedefPattern.match2(line) case (var kind, var name)) {
      _location = Location(_location, kind, name);
    } else if (_unnamedTypedefPattern.match1(line) case var kind?) {
      // We don't know the name of the typedef yet.
      _location = Location(_location, kind, null);
      _unnamedTypedef = _location;
    } else if (_variablePattern.match1(line) case var name?) {
      _location = Location(_location, 'variable', name);
    }
  }

  void _updateLocationAfter(String line) {
    if (_typedefNamePattern.match1(line) case var name?) {
      // Now we know the typedef name.
      _unnamedTypedef?.name = name;
      _unnamedTypedef = null;
      _location = _location.parent!;
    }

    // Use "startsWith" to include lines like "} [aside-marker]".
    if (line.startsWith('}')) {
      _location = _location.popToDepth(0);
    } else if (line.startsWith('  }')) {
      _location = _location.popToDepth(1);
    } else if (line.startsWith('    }')) {
      _location = _location.popToDepth(2);
    }

    // If we reached a function declaration, not a definition, then it's done
    // after one line.
    if (_location.isFunctionDeclaration) {
      _location = _location.parent!;
    }

    // Module variables are only a single line.
    if (_location.kind == 'variable') {
      _location = _location.parent!;
    }

    // Hack. There is a one-line class in Parser.java.
    if (line.contains('class ParseError')) {
      _location = _location.parent!;
    }
  }

  /// Processes any [line] that changes what snippet the parser is currently in.
  ///
  /// Returns `true` if the line contained a snippet annotation.
  bool _updateState(String line) {
    if (_blockPattern.match4(line) case (
      var startChapter,
      var startName,
      var endChapter,
      var endName,
    )) {
      _push(
        startChapter: startChapter,
        startName: startName,
        endChapter: endChapter,
        endName: endName,
      );
      _locationBeforeBlock = _location;
      return true;
    }

    if (_blockSnippetPattern.match1(line) case var endName?) {
      _push(endChapter: _currentState.start.chapter.title, endName: endName);
      _locationBeforeBlock = _location;
      return true;
    }

    if (line.trim() == '*/' && _currentState.end != null) {
      _location = _locationBeforeBlock!;
      _pop();
      return true;
    }

    if (_beginSnippetPattern.match1(line) case var name?) {
      _push(startName: name);
      return true;
    }

    if (_endSnippetPattern.firstMatch(line) != null) {
      _pop();
      return true;
    }

    if (_beginChapterPattern.match2(line) case (var chapterName, var name)) {
      _push(startChapter: chapterName, startName: name);
      return true;
    }

    if (_endChapterPattern.firstMatch(line) != null) {
      _pop();
      return true;
    }

    return false;
  }

  _ParseState get _currentState => _states.last;

  void _push({
    String? startChapter,
    String? startName,
    String? endChapter,
    String? endName,
  }) {
    startChapter ??= _currentState.start.chapter.title;

    CodeTag2 start;
    if (startName != null) {
      start = _findCodeTag(startChapter, startName);
    } else {
      start = _currentState.start;
    }

    CodeTag2? end;
    if (endChapter != null) {
      end = _findCodeTag(endChapter, endName!);
    }

    _states.add(_ParseState(start, end));
  }

  void _pop() {
    _states.removeLast();
  }

  CodeTag2 _findCodeTag(String chapter, String name) {
    var pageKey = Key.join('page', toFileName(chapter));
    var snippetPageFile = _context.input<Page2>(pageKey);
    return snippetPageFile.findCodeTag(name);
  }
}

class _ParseState {
  final CodeTag2 start;
  final CodeTag2? end;

  new(this.start, this.end);

  @override
  String toString() {
    if (end != null) {
      return '_ParseState($start > $end)';
    }
    return '_ParseState($start)';
  }
}
