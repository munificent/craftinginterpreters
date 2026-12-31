import 'dart:async';

import 'package:percolator/percolator.dart';

import '../model/page_content.dart';

/// Generates [PageContent] assets for each Markdown file.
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
    var page = PageContent.parse(key.basenameWithoutExtension, lines);
    var pageKey = Key.join('page', key.basenameWithoutExtension);
    context.output(pageKey, page);
    print('Parsed page "${page.info.fileName}.md"');
  }
}
