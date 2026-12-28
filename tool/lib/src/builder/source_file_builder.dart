import 'package:percolator/percolator.dart';
import 'package:tool/src/model/code_tag2.dart';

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
    var parser = SourceFileParser2(context, relative, source);
    var sourceFile = parser.parse();

    // context.output(Key.join('source', key), sourceFile);

    // Create snippets from the lines in the file.
    var snippets = <SnippetTag, Snippet2>{};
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

    for (var snippet in snippets.values) {
      context.output(
        Key.join(
          'snippet',
          toFileName(snippet.tag.chapterTitle),
          snippet.tag.name,
        ),
        snippet,
      );
    }
  }
}

// TODO: Merge with above?
class SourceFileParser2 {
  final BuildContext _context;
  final SourceFile2 _file;
  final List<String> _lines;
  final List<_ParseState> _states = [];

  Location? _unnamedTypedef;

  Location _location;
  Location? _locationBeforeBlock;

  factory SourceFileParser2(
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
    return SourceFileParser2._(context, file, lines, location);
  }

  SourceFileParser2._(this._context, this._file, this._lines, this._location);

  SourceFile2 parse() {
    print('parsing ${_file.nicePath}:');
    //  line_num = 1
    //  handled = False
    //
    //  def error(message):
    //    print("Error: {} line {}: {}".format(relative, line_num, message),
    //        file=sys.stderr)
    //    source_code.errors[state.start.chapter].append(
    //        "{} line {}: {}".format(relative, line_num, message))
    //
    // Split the source file into lines.
    //    printed_file = False
    //    line_num = 1
    for (var i = 0; i < _lines.length; i++) {
      var line = _lines[i].trimRight();
      //      handled = False
      //
      //      # Report any lines that are too long.
      //      trimmed = re.sub(r'// \[([-a-z0-9]+)\]', '', line)
      //      if len(trimmed) > 72 and not '/*' in trimmed:
      //        if not printed_file:
      //          print("Long line in {}:".format(file.path))
      //          printed_file = True
      //        print("{0:4} ({1:2} chars): {2}".format(line_num, len(trimmed), trimmed))
      //

      _updateLocationBefore(line, i);

      if (!_updateState(line)) {
        _file.lines.add(
          SourceLine2(line, _location, _currentState.start, _currentState.end),
        );
      }

      _updateLocationAfter(line);
      //
      //      line_num += 1
    }

    //    # ".parent.parent" because there is always the top "null" state.
    //    if state.parent != None and state.parent.parent != None:
    //      print("{}: Ended with more than one state on the stack.".format(relative),
    //          file=sys.stderr)
    //      s = state
    //      while s.parent != None:
    //        print("  {}".format(s.start), file=sys.stderr)
    //        s = s.parent
    //      sys.exit(1)
    //

    // TODO: Validate that we don't define two snippets with the same chapter
    // and number. A snippet may end up in disjoint lines in the final output
    // because a later snippet is inserted in it, but it shouldn't be explicitly
    // authored that way.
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
      _push(endChapter: _currentState.start.chapterTitle, endName: endName);
      _locationBeforeBlock = _location;
      return true;
    }

    if (line.trim() == '*/' && _currentState.end != null) {
      _location = _locationBeforeBlock!;
      _pop();
      return true;
    }

    if (_beginSnippetPattern.match1(line) case var name?) {
      //        var tag = source_code.find_snippet_tag(state.start.chapter, name);
      //        if tag < state.start:
      //          error("Can't push earlier snippet {} from {}.".format(name, state.start.name))
      //        elif tag == state.start:
      //          error("Can't push to same snippet {}.".format(name))
      _push(startName: name);
      return true;
    }

    if (_endSnippetPattern.firstMatch(line) != null) {
      //      var name = match[1];
      //        if name != state.start.name:
      //          error("Expecting to pop {} but got {}.".format(state.start.name, name))
      //        if state.parent.start.chapter == None:
      //          error('Cannot pop last state {}.'.format(state.start))
      _pop();
      return true;
    }

    if (_beginChapterPattern.match2(line) case (var chapterName, var name)) {
      //        if state.start != None:
      //          old_chapter = book.chapter_number(state.start.chapter)
      //          new_chapter = book.chapter_number(chapter)
      //
      //          if chapter == state.start.chapter and name == state.start.name:
      //            error('Pushing same snippet "{} {}"'.format(chapter, name))
      //          if chapter == state.start.chapter:
      //            error('Pushing same chapter, just use "//>> {}"'.format(name))
      //          if new_chapter < old_chapter:
      //            error('Can\'t push earlier chapter "{}" from "{}".'.format(
      //                chapter, state.start.chapter))
      _push(startChapter: chapterName, startName: name);
      return true;
    }

    if (_endChapterPattern.firstMatch(line) != null) {
      //      var chapter = match[1];
      //      var name = match[2];
      //        if chapter != state.start.chapter or name != state.start.name:
      //          error('Expecting to pop "{} {}" but got "{} {}".'.format(
      //              state.start.chapter, state.start.name, chapter, name))
      //        if state.start.chapter == None:
      //          error('Cannot pop last state "{}".'.format(state.start))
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
    startChapter ??= _currentState.start.chapterTitle;

    SnippetTag start;
    if (startName != null) {
      start = _makeSnippetTag(startChapter, startName);
    } else {
      start = _currentState.start;
    }

    SnippetTag? end;
    if (endChapter != null) {
      end = _makeSnippetTag(endChapter, endName!);
    }

    _states.add(_ParseState(start, end));
  }

  void _pop() {
    _states.removeLast();
  }

  SnippetTag _makeSnippetTag(String chapter, String name) {
    return SnippetTag(chapter, name, _findCodeTag(chapter, name));
  }

  CodeTag2? _findCodeTag(String chapter, String name) {
    if (name == 'omit') return null;
    var pageKey = Key.join('page', toFileName(chapter));
    var snippetPageFile = _context.input<Page2>(pageKey);
    var codeTag = snippetPageFile.codeTags[name];
    return codeTag;
  }
}

class _ParseState {
  final SnippetTag start;
  final SnippetTag? end;

  new(this.start, this.end);

  @override
  String toString() {
    if (end != null) {
      return '_ParseState($start > $end)';
    }
    return '_ParseState($start)';
  }
}
