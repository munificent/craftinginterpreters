import 'dart:io';

import 'package:glob/glob.dart';
import 'package:glob/list_local_fs.dart';
import 'package:path/path.dart' as p;
import 'package:percolator/file_asset.dart';
import 'package:percolator/percolator.dart';

import 'builder/epub_html_builder.dart';
import 'builder/html_builder.dart';
import 'builder/output_file_builder.dart';
import 'builder/page_builder.dart';
import 'builder/sass_builder.dart';
import 'builder/source_file_builder.dart';
import 'builder/template_builder.dart';
import 'builder/xml_builder.dart';
import 'model/format.dart';

class BuildGraph {
  final Graph _graph;

  // TODO: Merge kindle parameter with format.
  factory(Format format, {bool? kindle}) {
    var builders = [
      TemplateBuilder(format),
      PageBuilder(),
      SourceFileBuilder(),
      SassBuilder(),
      switch (format) {
        .web => HtmlBuilder(),
        .print => XmlBuilder(),
        .eBook => EpubHtmlBuilder(kindle!),
      },
      OutputFileBuilder(format, kindle: kindle),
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
