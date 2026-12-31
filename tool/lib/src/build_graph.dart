import 'dart:async';
import 'dart:io';

import 'package:mime_type/mime_type.dart';
import 'package:path/path.dart' as p;
import 'package:percolator/file_asset.dart';
import 'package:percolator/percolator.dart';
import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' as io;
import 'package:watcher/watcher.dart';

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
import 'medium.dart';
import 'util/term.dart' as term;
import 'util/text.dart';

class BuildGraph {
  static const List<_SourceDirectory> _roots = [
    .new('asset/ebook', ['.html']),
    .new('asset/sass', ['.scss']),
    .new('asset/template', ['.html']),
    .new('book', ['.md']),
    .new('java', ['.java']),
    .new('c', ['.c', '.h']),
  ];

  final Graph _graph;

  /// The files that have been added or changed since the last build.
  final Map<Key, FileAsset> _changedFiles = {};

  /// The files that were removed since the last build.
  final Set<Key> _removedFiles = {};

  /// A short delay between when a file change event occurs and when the build
  /// starts. This lets us batch file changes together.
  Timer? _changeDebounce;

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
    for (var directory in _roots) {
      var entries = Directory(directory.directory).listSync(recursive: true);
      for (var entry in entries) {
        if (entry is! File) continue;
        if (!directory.extensions.contains(p.extension(entry.path))) continue;
        var asset = FileAsset(entry);
        _graph.addAsset(asset.path, asset);
      }
    }
  }

  Future<void> build() async {
    var watch = Stopwatch()..start();

    var assets = await _graph.build();

    // TODO: Show word counts and other metrics?
    var seconds = (watch.elapsedMilliseconds / 1000).toStringAsFixed(2);
    print(
      'Built ${term.green(assets.length)} asset${pluralize(assets)} '
      'in $seconds seconds',
    );
  }

  Future<void> serve() async {
    for (var directory in _roots) {
      Watcher(directory.directory).events.listen((event) async {
        if (!directory.extensions.contains(p.extension(event.path))) return;

        var key = Key(event.path);

        switch (event.type) {
          case ChangeType.ADD:
          case ChangeType.MODIFY:
            print('Modified "${event.path}"');
            _changedFiles[key] = FileAsset(File(event.path));

          case ChangeType.REMOVE:
            print('Removed "${event.path}"');
            _removedFiles.add(key);
        }

        // If a build is already running, then we will look for changes after it
        // completes.
        if (!_graph.isBuilding) {
          // Reset or start the debounce timer.
          _changeDebounce?.cancel();
          _changeDebounce = Timer(Duration(milliseconds: 10), _afterDebounce);
        }
      });
    }

    var handler = const shelf.Pipeline().addHandler(_handleRequest);

    var server = await io.serve(handler, 'localhost', 8000);
    print('Serving at http://${server.address.host}:${server.port}');
  }

  Future<void> _afterDebounce() async {
    _changeDebounce = null;

    // Other changes may come in while the current build is running. When that
    // happens, we'll immediately trigger a new build.
    while (_changedFiles.isNotEmpty || _removedFiles.isNotEmpty) {
      // Apply any changes to the graph.
      _changedFiles.forEach(_graph.addAsset);
      _removedFiles.forEach(_graph.removeAsset);
      _changedFiles.clear();
      _removedFiles.clear();

      await build();
    }
  }

  Future<shelf.Response> _handleRequest(shelf.Request request) async {
    // TODO: If a build is running, consider waiting for it to complete first.

    var filePath = p.normalize(p.fromUri(request.url));
    if (filePath == '.') filePath = 'index.html';

    var mimeType = mimeFromExtension(
      p.extension(filePath).replaceAll('.', ''),
    )!;

    try {
      // Read directly from disk instead of from the build graph because static
      // assets in `site/` don't go through Percolator.
      var contents = await File(p.join('site', filePath)).readAsBytes();

      print('${term.green(request.method)} ${request.url}');

      return shelf.Response.ok(
        contents,
        headers: {HttpHeaders.contentTypeHeader: mimeType},
      );
    } on FileSystemException {
      print(
        '${term.red(request.method)} Not found: ${request.url} ($filePath)',
      );
      return shelf.Response.notFound("Could not find '$filePath'.");
    }
  }
}

class const _SourceDirectory(
  final String directory,
  final List<String> extensions,
);
