import 'dart:io';

import 'package:glob/glob.dart';
import 'package:glob/list_local_fs.dart';
import 'package:path/path.dart' as p;
import 'package:percolator/file_asset.dart';
import 'package:percolator/percolator.dart';

import 'builder/compile_snippet_builder.dart';
import 'builder/epub_html_builder.dart';
import 'builder/html_builder.dart';
import 'builder/output_file_builder.dart';
import 'builder/page_builder.dart';
import 'builder/sass_builder.dart';
import 'builder/source_file_builder.dart';
import 'builder/split_source_builder.dart';
import 'builder/template_builder.dart';
import 'builder/xml_builder.dart';
import 'model/medium.dart';

class BuildGraph {
  final Graph _graph;

  factory(Medium media) {
    var builders = [
      TemplateBuilder(media),
      PageBuilder(),
      SourceFileBuilder(),
      SassBuilder(),
      switch (media) {
        .web => HtmlBuilder(),
        .print => XmlBuilder(),
        .ePub || .kindle => EpubHtmlBuilder(media),
      },
      OutputFileBuilder(switch (media) {
        .web => 'site',
        .print => 'build/xml',
        .ePub => 'build/epub',
        .kindle => 'build/kindle',
      }),
    ];

    return BuildGraph._(builders);
  }

  /// Creates a build graph that splits source files into the state that they
  /// appear at different points in the book.
  ///
  /// If [chapterTags] is given, then generates sources that include all code up
  /// to each tag in each chapter. If omitted, splits all sources in the code
  /// as it exists at the end of every chapter.
  factory splitSources([Map<String, List<String>>? chapterTags]) {
    var builders = [
      PageBuilder(),
      SourceFileBuilder(),
      SplitSourceBuilder(chapterTags),
      OutputFileBuilder('gen'),
      if (chapterTags != null) CompileSnippetBuilder(chapterTags),
    ];

    return BuildGraph._(builders);
  }

  new _(List<BuilderBase> builders) : _graph = Graph(builders);

  Future<void> initialize() async {
    var globs = [
      'asset/ebook/**.html',
      'asset/sass/**.scss',
      'asset/template/**.html',
      'book/**.md',
      'java/**.java',
      'c/**.c',
      'c/**.h',
    ];

    for (var glob in globs) {
      await _loadGlob(glob);
    }
  }

  Future<void> build() async {
    await _graph.build();
  }

  Future<void> _loadGlob(String pattern) async {
    await for (var source in Glob(pattern).list()) {
      var filePath = p.normalize(source.path);
      var file = FileAsset(File(filePath));
      _graph.addAsset(file.path, file);
    }
  }
}
