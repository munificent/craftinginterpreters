import 'dart:async';

import 'package:percolator/percolator.dart';

import '../model/book2.dart';
import '../model/page2.dart';

/// Generates [Page2] assets for each Markdown file.
class PageBuilder extends Builder<StringAsset> {
  @override
  bool matches(Key key, StringAsset asset) =>
      key.hasExtension('md') && key.isWithin('book');

  @override
  Future<void> build(
    BuildContext context,
    Key key,
    StringAsset markdownFile,
  ) async {
    var markdownContent = await markdownFile.readString();
    var lines = markdownContent.split('\n');

    var bookPage = Book2.instance.findPage(key.basenameWithoutExtension);
    var page = Page2.parse(bookPage, lines);

    var pageKey = Key.join('page', key.basenameWithoutExtension);
    context.output(pageKey, page);
  }
}
