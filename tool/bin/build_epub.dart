import 'dart:io';

import 'package:mustache_template/mustache.dart';
import 'package:path/path.dart' as p;
import 'package:sass/sass.dart' as sass;

import 'package:tool/src/book.dart';
import 'package:tool/src/format.dart';
import 'package:tool/src/markdown/markdown.dart';
import 'package:tool/src/mustache.dart';
import 'package:tool/src/page.dart';
import 'package:tool/src/term.dart' as term;
import 'package:tool/src/text.dart';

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

final _asidePattern = RegExp(
  r'<aside name="[a-z0-9-]+"( class="[a-z0-9-]+")?>',
);

/// Aside comment marker in highlighted code.
final _asideHighlightedCommentPattern = RegExp(
  r' ?<code class="c">// \[([-a-z0-9]+)\] *</code>',
);

/// Aside comment marker in highlighted code with a comment too.
final _asideHighlightedWithCommentPattern = RegExp(
  r' ?<code class="c">// (.+) \[[-a-z0-9]+\] *</code>',
);

/// Aside comment marker in context lines which are not syntax highlighted.
final _asideCommentPattern = RegExp(r' +// \[[-a-z0-9]+\]');

/// Aside comment marker in context lines which are not syntax highlighted with
/// a comment too.
final _asideWithCommentPattern = RegExp(r' +// (.+) \[[-a-z0-9]+\]');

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
    var mustache = Mustache(p.join(_repoRoot, 'asset', 'ebook'));
    for (var page in _book.pages) {
      if (page.fileName == 'index') continue;
      await _buildPage(mustache, page);
    }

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
    var pages = [
      {'page': 'copyright'},
      for (var page in _book.pages)
        if (page.fileName != 'index') {'page': page.fileName},
    ];

    var images = [
      {'id': 'cover', 'image': 'image/cover.png'},
    ];

    for (var image in _imageFiles) {
      var path = p.relative(image.path, from: p.join(_repoRoot, 'site'));
      var id = p
          .withoutExtension(p.relative(path, from: 'image'))
          .replaceAll('/', '-');
      images.add({'id': id, 'image': path});
    }

    await _render('content.opf', {
      'pages': pages,
      'images': images,
      'is_kindle': _isKindle,
      'is_epub': !_isKindle,
    });
  }

  Future<void> _buildToc() async {
    var playOrder = 1;

    Map<String, Object?> makeEntry(String title) {
      return {
        'page': toFileName(title),
        'title': title,
        'order': playOrder++,
        'chapters': null,
      };
    }

    Map<String, Object?> makePage(Page page) {
      var map = makeEntry(page.title);

      if (page.chapters.isNotEmpty) {
        var chapters = <Map<String, Object?>>[];
        for (var chapter in page.chapters) {
          chapters.add(makePage(chapter));
        }
        map['chapters'] = chapters;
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

  Future<void> _buildPage(Mustache mustache, Page page) async {
    var html = renderMarkdown(_book, page, page.lines, Format.eBook);

    // EPUB files don't support aside tags so turn them into divs.
    html = html.replaceAll(_asidePattern, '<div class="aside">');
    html = html.replaceAll('</aside>', '</div>');

    // Discard spans since they aren't used.
    // TODO: Hoist regex.
    html = html.replaceAllMapped(
      RegExp(
        r'<span\s+name="[a-z0-9-]+">(.*?)</span>',
        multiLine: true,
        dotAll: true,
      ),
      (match) => match[1]!,
    );

    // Wrap <img> tags in paragraphs if they aren't already.
    html = html.replaceAllMapped(
      RegExp(r'</(\w+)>\s*(<img(.*?)>)\s*<', multiLine: true),
      (match) => '</${match[1]}><p>${match[2]}</p><',
    );

    // Hack. Fix the example snippet in the intro.
    if (page.fileName == 'introduction') {
      const introSnippet =
          '''<div class="codehilite"><pre class="insert-before">
      default:
</pre><div class="source-file"><em>lox/Scanner.java</em><br>
in <em>scanToken</em>()<br>
replace 1 line</div>
<pre class="insert">
        <span class="k">if</span> (<span class="i">isDigit</span>(<span class="i">c</span>)) {
          <span class="i">number</span>();
        } <span class="k">else</span> {
          <span class="t">Lox</span>.<span class="i">error</span>(<span class="i">line</span>, <span class="s">&quot;Unexpected character.&quot;</span>);
        }
</pre><pre class="insert-after">
        break;
</pre></div>
<div class="source-file-narrow"><em>lox/Scanner.java</em>, in <em>scanToken</em>(), replace 1 line</div>''';
      if (!html.contains(introSnippet)) {
        throw Exception('Could not find intro snippet in introduction.');
      }

      html = html.replaceAll(
        introSnippet,
        '''<div class="codehilite"><pre class="insert-before">      default:
</pre><pre class="insert">        <code class="k">if</code> (<code class="i">isDigit</code>(<code class="i">c</code>)) {
          <code class="i">number</code>();
        } <code class="k">else</code> {
          <code class="t">Lox</code>.<code class="i">error</code>(<code class="i">line</code>, <code class="s">&quot;Unexpected character.&quot;</code>);
        }
</pre><pre class="insert-after">        break;
</pre></div>
<div class="source-file-narrow"><em>lox/Scanner.java</em>, in <em>scanToken</em>(), replace 1 line</div>
''',
      );
    }

    // Fix spans in code comments.
    html = html.replaceAll(_asideHighlightedCommentPattern, '');
    html = html.replaceAllMapped(
      _asideHighlightedWithCommentPattern,
      (match) => '<code class="c">// ${match[1]}</code>',
    );
    html = html.replaceAll(_asideCommentPattern, '');
    html = html.replaceAllMapped(
      _asideWithCommentPattern,
      (match) => '<code>// ${match[1]}</code>',
    );

    // Write the output.
    await _write(
      '${page.fileName}.html',
      mustache.render(_book, page, html, isKindle: _isKindle),
    );

    if (page.isChapter) {
      print("  ${term.green('-')} ${page.numberString}. ${page.title}");
    } else if (page.numberString.isNotEmpty) {
      print("${term.green('-')} ${page.numberString}. ${page.title}");
    } else {
      print("${term.green('-')} ${page.title}");
    }
  }

  Future<void> _copyImages() async {
    await _copy('asset/ebook/cover-$_format.png', 'image/cover.png');
    for (var image in _imageFiles) {
      var relative = p.relative(image.path, from: p.join(_repoRoot, 'site'));
      await _copy(image.path, relative);
    }
  }

  Future<void> _buildCss() async {
    const scssPath = 'asset/ebook/style.scss';
    // The SCSS file is actually a template so we can make some tweaks specific
    // to EPUB or Kindle.
    var template = Template(await File(scssPath).readAsString());
    var scss = template.renderString({
      'is_epub': !_isKindle,
      'is_kindle': _isKindle,
    });

    await _write(
      'style.css',
      sass
          .compileStringToResult(
            scss,
            url: scssPath,
            color: true,
            style: sass.OutputStyle.expanded,
          )
          .css,
    );
  }

  Future<void> _render(String templatePath, Map<String, Object> data) async {
    var assetPath = p.join(_repoRoot, 'asset/ebook', templatePath);
    var template = Template(await File(assetPath).readAsString());
    await _write(templatePath, template.renderString(data));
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
