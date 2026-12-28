import 'dart:io';

import 'package:betwixt/betwixt.dart';
import 'package:path/path.dart' as p;
import 'package:sass/sass.dart' as sass;
import 'package:tool/src/build_graph.dart';
import 'package:tool/src/model/book.dart';
import 'package:tool/src/model/format.dart';
import 'package:tool/src/model/page.dart';
import 'package:tool/src/util/term.dart' as term;
import 'package:tool/src/util/text.dart';

final _repoRoot = p.normalize(
  p.join(p.dirname(p.fromUri(Platform.script)), '../../'),
);

final _excludedImages = {
  // TODO: Make sure to exclude any new images created when I update the
  // site to link to the print edition.
  'favicon.png',
  'logotype.png',
  'logotype-small.png',
};

final _imageFiles = Directory(p.join(_repoRoot, 'site/image'))
    .listSync(recursive: true)
    .where(
      (entry) =>
          entry.path.endsWith('.png') &&
          !_excludedImages.contains(p.basename(entry.path)),
    )
    .whereType<File>()
    .toList();

/// Generate the EPUB and Kindle eBooks.
Future<void> main(List<String> arguments) async {
  var builder = EBookBuilder(isKindle: arguments.contains('kindle'));
  await builder._build();
}

class EBookBuilder {
  /// If false, then building EPUB.
  final bool _isKindle;
  final Book _book = Book();

  EBookBuilder({required this._isKindle});

  String get _buildPath => p.join(_repoRoot, 'build', _format);

  String get _format => _isKindle ? 'kindle' : 'epub';

  Future<void> _build() async {
    // Clean the build directory.
    var buildDir = Directory(_buildPath);
    if (await buildDir.exists()) await buildDir.delete(recursive: true);
    await buildDir.create(recursive: true);

    // TODO: Migrate more of this to use Percolator.

    print('Metadata');
    await _write('mimetype', 'application/epub+zip');
    await _copy('asset/ebook/container.xml', 'META-INF/container.xml');
    if (!_isKindle) {
      await _copy('asset/ebook/cover.html', 'cover.html');
    }
    await _render('copyright.html', {
      'isbn': _isKindle ? '978-0-9905829-5-3' : '978-0-9905829-4-6',
    });
    await _buildManifest();
    await _buildToc();

    print('Pages');
    var graph = BuildGraph(Format.eBook, kindle: _isKindle);
    await graph.initialize();
    await graph.build();

    print('Images and CSS');
    await _copyImages();
    await _buildCss();

    // Zip the directory to create the EPUB file.
    print('Zip');
    var zipPath = p.join(_repoRoot, 'build', 'interpreters-$_format.epub');
    var zipFile = File(zipPath);
    if (await zipFile.exists()) await zipFile.delete();
    await _zip(['-X0', zipPath, 'mimetype']);
    var files = Directory(_buildPath)
        .listSync(recursive: true)
        .whereType<File>()
        .where((entry) => !entry.path.endsWith('mimetype'))
        .map((entry) => p.relative(entry.path, from: _buildPath));
    await _zip(['-X9', zipPath, ...files]);
  }

  Future<void> _buildManifest() async {
    var images = [
      {'id': 'cover', 'path': 'image/cover.png'},
    ];

    for (var image in _imageFiles) {
      var path = p.relative(image.path, from: p.join(_repoRoot, 'site'));
      var id = p
          .withoutExtension(p.relative(path, from: 'image'))
          .replaceAll('/', '-');
      images.add({'id': id, 'path': path});
    }

    await _render('content.opf', {
      'pages': [
        {'file': 'copyright'},
        for (var page in _book.pages)
          if (page.fileName != 'index') {'file': page.fileName},
      ],
      'images': images,
      'is_kindle': _isKindle,
    });
  }

  Future<void> _buildToc() async {
    var playOrder = 1;

    Map<String, Object?> makeEntry(String title) {
      return {
        'file': toFileName(title),
        'title': title,
        'order': playOrder++,
        'chapters': <Object?>[],
      };
    }

    Map<String, Object?> makePage(Page page) {
      var map = makeEntry(page.title);

      if (page.chapters.isNotEmpty) {
        map['chapters'] = [
          for (var chapter in page.chapters) makePage(chapter),
        ];
      }

      return map;
    }

    var toc = <Map<String, Object?>>[
      if (!_isKindle) makeEntry('Cover'),
      for (var page in _book.frontmatter)
        if (page.fileName != 'index') makePage(page),
      for (var part in _book.parts) makePage(part),
    ];
    await _render('toc.ncx', {'pages': toc});
  }

  Future<void> _copyImages() async {
    await _copy('asset/ebook/cover-$_format.png', 'image/cover.png');
    for (var image in _imageFiles) {
      var relative = p.relative(image.path, from: p.join(_repoRoot, 'site'));
      await _copy(image.path, relative);
    }
  }

  Future<void> _buildCss() async {
    // TODO: Build this using Percolator.
    const scssPath = 'asset/ebook/style.scss';
    // The SCSS file is actually a template so we can make some tweaks specific
    // to EPUB or Kindle.
    var template = (await Template.compile(
      await File(scssPath).readAsString(),
      scssPath,
    ))!;
    var scss = await template.render({'is_kindle': _isKindle});

    await _write(
      'style.css',
      sass
          .compileStringToResult(
            scss,
            url: Uri.file(p.absolute(scssPath)),
            color: true,
            style: sass.OutputStyle.expanded,
          )
          .css,
    );
  }

  Future<void> _render(String templatePath, Map<String, Object> data) async {
    var assetPath = p.join(_repoRoot, 'asset/ebook', templatePath);
    var template = (await Template.compile(
      await File(assetPath).readAsString(),
      assetPath,
    ))!;
    await _write(templatePath, await template.render(data));
    print("${term.green('-')} $templatePath");
  }

  Future<void> _zip(List<String> arguments) async {
    var result = await Process.run(
      'zip',
      arguments,
      // TODO: "mobi" when generating MOBI.
      workingDirectory: _buildPath,
      runInShell: true,
    );
    if (result.exitCode != 0) {
      print(
        "${term.red('x')} zip ${arguments.join(' ')} "
        '(exit code ${result.exitCode})',
      );
      if ((result.stdout as String).isNotEmpty) print(result.stdout);
      if ((result.stderr as String).isNotEmpty) print(result.stderr);
    } else {
      print("${term.green('-')} zip ${arguments.take(4).join(' ')}");
    }
  }

  Future<void> _write(String path, String contents) async {
    await File(p.join(_buildPath, path)).writeAsString(contents);
  }

  Future<void> _copy(String from, String to) async {
    var outputPath = p.join(_buildPath, to);
    await Directory(p.dirname(outputPath)).create(recursive: true);
    await File(p.join(_repoRoot, from)).copy(outputPath);
    print("${term.green('-')} $to");
  }
}
