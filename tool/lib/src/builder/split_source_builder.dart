import 'dart:async';

import 'package:percolator/percolator.dart';

import '../model/book2.dart';
import '../model/page2.dart';
import '../model/source_file2.dart';

/// Generates source files containing only the snippets up to different points
/// in the book.
class SplitSourceBuilder extends Builder<SourceFile2> {
  @override
  bool matches(Key key, SourceFile2 file) {
    // Don't split the generated files.
    if (key.basename case 'Expr.java' || 'Stmt.java') return false;

    return true;
  }

  @override
  Future<void> build(
    BuildContext context,
    Key key,
    SourceFile2 sourceFile,
  ) async {
    for (var bookPage in Book2.pages) {
      if (bookPage.language == null) continue;

      // Don't put the source file into chapters that don't use its language.
      if (bookPage.language != sourceFile.language) continue;

      var page = context.input<Page2>(Key.join('page', bookPage.fileName));
      var outputKey = Key.join('gen', page.bookPage.shortName, sourceFile.path);

      var splitSource = _splitAtChapter(sourceFile, page);
      if (splitSource.isNotEmpty) {
        context.output(outputKey, splitSource);
      }
    }

    print('Split "${sourceFile.path}" into chapters');
  }

  String _splitAtChapter(SourceFile2 sourceFile, Page2 chapter) {
    var buffer = StringBuffer();
    for (var line in sourceFile.lines) {
      // Skip lines that aren't present until after this chapter.
      if (!line.isPresent(chapter.lastTag)) continue;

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

    return buffer.toString();
  }
}
