import 'dart:async';

import 'package:percolator/percolator.dart';
import 'package:tool/src/util/text.dart';

import '../model/book.dart';
import '../model/code_tag.dart';
import '../model/page_content.dart';
import '../model/source_file.dart';
import '../util/extensions.dart';

/// Generates source files containing only the snippets up to different points
/// in the book.
class SplitSourceBuilder extends Builder<SourceFile> {
  /// If we are splitting at specific snippets within chapters, the map of
  /// chapter titles to snippet names within that chapter.
  ///
  /// Otherwise, splits source files into their state at the end of every
  /// chapter.
  final Map<String, List<String>>? _chapterTags;

  SplitSourceBuilder([this._chapterTags]);

  @override
  bool matches(Key key, SourceFile file) {
    // Don't split the generated files.
    if (key.basename case 'Expr.java' || 'Stmt.java') return false;

    return true;
  }

  @override
  Future<void> build(
    BuildContext context,
    Key key,
    SourceFile sourceFile,
  ) async {
    if (_chapterTags case var chapterTags?) {
      for (var (chapterTitle, snippetNames) in chapterTags.pairs) {
        var page = context.input<PageContent>(
          Key.join('page', toFileName(chapterTitle)),
        );

        for (var snippetName in snippetNames) {
          var tag = page.codeTags.find(snippetName);
          _splitAt(context, sourceFile, tag, isSnippet: true);
          print('Split "${sourceFile.path}" at $tag');
        }
      }
    } else {
      // No specific tag, so split at the end of every chapter.
      for (var bookPage in BookInfo.pages) {
        if (bookPage.language == null) continue;

        var page = context.input<PageContent>(
          Key.join('page', bookPage.fileName),
        );

        _splitAt(context, sourceFile, page.codeTags.last, isSnippet: false);
      }

      print('Split "${sourceFile.path}" into chapters');
    }
  }

  void _splitAt(
    BuildContext context,
    SourceFile sourceFile,
    CodeTag tag, {
    required bool isSnippet,
  }) {
    // Don't put the source file into chapters that don't use its language.
    if (tag.chapter.language != sourceFile.language) return;

    var buffer = StringBuffer();
    for (var line in sourceFile.lines) {
      // Skip lines that aren't present until after this chapter.
      if (!line.isPresent(tag)) continue;

      // Hack. In generate_ast.java, we split up a parameter list among
      // multiple chapters, which leads to hanging commas in some cases.
      // Remove them.
      if (line.text.trim().startsWith(')')) {
        var text = buffer.toString();
        if (text.endsWith(',\n')) {
          buffer.clear();
          buffer.writeln(text.substring(0, text.length - 2));
        }
      }

      buffer.writeln(line.text);
    }

    var splitSource = buffer.toString();

    // If there is no code in this file yet, don't create it.
    if (splitSource.isEmpty) return;

    var outputKey = Key.joinAll([
      'gen',
      if (isSnippet) 'snippets',
      tag.chapter.shortName,
      if (isSnippet) tag.directory,
      sourceFile.path,
    ]);

    context.output(outputKey, splitSource);
  }
}
