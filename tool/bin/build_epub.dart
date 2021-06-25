import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:tool/src/book.dart';
import 'package:tool/src/format.dart';
import 'package:tool/src/markdown/markdown.dart';
import 'package:tool/src/markdown/xml_renderer.dart';
import 'package:tool/src/mustache.dart';
import 'package:tool/src/page.dart';
import 'package:tool/src/term.dart' as term;

/// Generate the XML used to import into InDesign.

Future<void> main(List<String> arguments) async {
  var book = Book();
  var mustache = Mustache();

  await Directory(p.join("build", "epub")).create(recursive: true);

  // Generate the metadata stuff.
  await _writeFile("mimetype", "application/epub+zip");

  await Directory(p.join("build", "epub", "META-INF")).create(recursive: true);
  await _writeFile(p.join("META-INF", "container.xml"), """
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
   <rootfiles>
      <rootfile full-path="content.opf"
      media-type="application/oebps-package+xml"/>
   </rootfiles>
</container>""");

  // TODO: Generate content.obj.
  // TODO: Generate toc.ncx.
  // TODO: See make_ebook in old repo for other stuff.

  for (var page in book.pages) {
    // if (!page.isChapter) continue;
    _buildPage(book, mustache, page);
  }
}

void _buildPage(Book book, Mustache mustache, Page page) {
  var xml = renderMarkdown(book, page, page.lines, Format.eBook);

  // Write the output.
  var xmlPath = p.join("build", "epub", "${page.fileName}.html");
  File(xmlPath).writeAsStringSync(xml);

  print("${term.green('-')} ${page.numberString}. ${page.title}");
}

Future<void> _writeFile(String path, String contents) async {
  await File(p.join("build", "epub", path)).writeAsString(contents);
}