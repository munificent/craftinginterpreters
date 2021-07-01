import 'dart:io';

import 'package:glob/glob.dart';
import 'package:mime_type/mime_type.dart';
import 'package:mustache_template/mustache.dart';
import 'package:path/path.dart' as p;
import 'package:sass/sass.dart' as sass;
import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' as io;

import 'package:tool/src/book.dart';
import 'package:tool/src/format.dart';
import 'package:tool/src/markdown/markdown.dart';
import 'package:tool/src/mustache.dart';
import 'package:tool/src/page.dart';
import 'package:tool/src/term.dart' as term;
import 'package:tool/src/text.dart';

final _repoRoot =
    p.normalize(p.join(p.dirname(p.fromUri(Platform.script)), "../../"));

final _buildDir = p.join(_repoRoot, "build", "epub");

final _imageFiles = Directory(p.join(_repoRoot, "site/image"))
    .listSync(recursive: true)
    .where((entry) =>
        entry.path.endsWith(".png") &&
        !entry.path.endsWith("favicon.png") &&
        !entry.path.endsWith("logotype.png") &&
        !entry.path.endsWith("logotype-small.png"))
    // TODO: Make sure to exclude any new images created when I update the
    // site to link to the print edition.
    .whereType<File>()
    .toList();

final _asidePattern =
    RegExp(r'<aside name="[a-z0-9-]+"( class="[a-z0-9-]+")?>');

/// Generate the XML used to import into InDesign.
Future<void> main(List<String> arguments) async {
  var book = Book();

  // Clean the build directory.
  var buildDir = Directory(_buildDir);
  if (await buildDir.exists()) await buildDir.delete(recursive: true);
  await buildDir.create(recursive: true);

  // Generate the metadata stuff.
  print("Metadata");
  await _writeFile("mimetype", "application/epub+zip");
  await _copyFile("asset/ebook/container.xml", "META-INF/container.xml");
  await _copyFile("asset/ebook/cover.html", "cover.html");

  // TODO: Use 978-0-9905829-5-3 for Kindle build.
  await _renderTemplate("copyright.html", {"isbn": "978-0-9905829-4-6"});

  await _buildManifest(book);
  await _buildToc(book);

  // TODO: Finish CSS for ePub.
  // TODO: See make_ebook in old repo for other stuff.

  print("Pages");
  var mustache = Mustache(p.join(_repoRoot, "asset", "ebook"));
  for (var page in book.pages) {
    if (page.fileName == "index") continue;
    await _buildPage(book, mustache, page);
  }

  print("Images");
  await _copyImages();

  _buildSass();

  // Zip the directory to create the EPUB file.
  print("Zip");
  var zipPath = p.join(_repoRoot, "build", "interpreters.epub");
  var zipFile = File(zipPath);
  if (await zipFile.exists()) await zipFile.delete();
  await _runZip(["-X0", zipPath, "mimetype"]);
  var files = Directory(_buildDir)
      .listSync(recursive: true)
      .whereType<File>()
      .where((entry) => !entry.path.endsWith("mimetype"))
      .map((entry) => p.relative(entry.path, from: _buildDir));
  await _runZip(["-X9", zipPath, ...files]);

  if (arguments.contains("--serve")) {
    await _runServer();
  }
}

Future<void> _buildManifest(Book book) async {
  var pages = [
    {"page": "copyright"},
    for (var page in book.pages)
      if (page.fileName != "index") {"page": page.fileName}
  ];

  var images = <Map<String, Object>>[];

  // TODO: Only include cover page for ePUB, not MOBI.
  images.add({"id": "cover", "image": "image/cover.png"});

  for (var image in _imageFiles) {
    var path = p.relative(image.path, from: p.join(_repoRoot, "site"));
    var id = p
        .withoutExtension(p.relative(path, from: "image"))
        .replaceAll("/", "-");
    images.add({"id": id, "image": path});
  }

  await _renderTemplate("content.opf", {"pages": pages, "images": images});
}

Future<void> _buildToc(Book book) async {
  var playOrder = 1;

  Map<String, Object> makeEntry(String title) {
    return {
      "page": toFileName(title),
      "title": title,
      "order": playOrder++,
      "chapters": null,
    };
  }

  Map<String, Object> makePage(Page page) {
    var map = makeEntry(page.title);

    if (page.chapters.isNotEmpty) {
      var chapters = <Map<String, Object>>[];
      for (var chapter in page.chapters) {
        chapters.add(makePage(chapter));
      }
      map["chapters"] = chapters;
    }

    return map;
  }

  var toc = <Map<String, Object>>[
    // TODO: No cover for MOBI.
    makeEntry("Cover"),
    for (var page in book.frontmatter)
      if (page.fileName != "index") makePage(page),
    for (var part in book.parts) makePage(part)
  ];
  await _renderTemplate("toc.ncx", {"pages": toc});
}

/// Aside comment marker in highlighted code.
final _asideHighlightedCommentPattern =
    RegExp(r' ?<code class="c">// \[([-a-z0-9]+)\] *</code>');

/// Aside comment marker in highlighted code with a comment too.
final _asideHighlightedWithCommentPattern =
    RegExp(r' ?<code class="c">// (.+) \[[-a-z0-9]+\] *</code>');

/// Aside comment marker in context lines which are not syntax highlighted.
final _asideCommentPattern = RegExp(r' +// \[[-a-z0-9]+\]');

/// Aside comment marker in context lines which are not syntax highlighted with
/// a comment too.
final _asideWithCommentPattern = RegExp(r' +// (.+) \[[-a-z0-9]+\]');

Future<void> _buildPage(Book book, Mustache mustache, Page page) async {
  var html = renderMarkdown(book, page, page.lines, Format.eBook);

  // EPUB files don't support aside tags so turn them into divs.
  html = html.replaceAll(_asidePattern, "<div class=\"aside\">");
  html = html.replaceAll("</aside>", "</div>");

  // Discard spans since they aren't used.
  // TODO: Hoist regex.
  html = html.replaceAllMapped(
      RegExp(r'<span\s+name="[a-z0-9-]+">(.*?)</span>',
          multiLine: true, dotAll: true),
      (match) => match[1]);

  // Wrap <img> tags in paragraphs if they aren't already.
  html = html.replaceAllMapped(
      RegExp(r'</(\w+)>\s*(<img(.*?)>)\s*<', multiLine: true),
      (match) => "</${match[1]}><p>${match[2]}</p><");

  // Hack. Fix the example snippet in the intro.
  if (page.fileName == "introduction") {
    const introSnippet = '''<div class="codehilite"><pre class="insert-before">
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
      throw Exception("Could not find intro snippet in introduction.");
    }

    html = html.replaceAll(
        introSnippet, '''<div class="codehilite"><pre class="insert-before">
      default:
</pre><pre class="insert">
        <code class="k">if</code> (<code class="i">isDigit</code>(<code class="i">c</code>)) {
          <code class="i">number</code>();
        } <code class="k">else</code> {
          <code class="t">Lox</code>.<code class="i">error</code>(<code class="i">line</code>, <code class="s">&quot;Unexpected character.&quot;</code>);
        }
</pre><pre class="insert-after">
        break;
</pre></div><div class="source-file-narrow"><em>lox/Scanner.java</em>, in <em>scanToken</em>(), replace 1 line</div>''');
  }

  // Fix spans in code comments.
  html = html.replaceAll(_asideHighlightedCommentPattern, "");
  html = html.replaceAllMapped(_asideHighlightedWithCommentPattern,
      (match) => '<code class="c">// ${match[1]}</code>');
  html = html.replaceAll(_asideCommentPattern, "");
  html = html.replaceAllMapped(
      _asideWithCommentPattern, (match) => '<code>// ${match[1]}</code>');

  // Write the output.
  var htmlPath = p.join(_buildDir, "${page.fileName}.html");
  var output = mustache.render(book, page, html);

  await File(htmlPath).writeAsString(output);

  if (page.isChapter) {
    print("  ${term.green('-')} ${page.numberString}. ${page.title}");
  } else if (page.numberString.isNotEmpty) {
    print("${term.green('-')} ${page.numberString}. ${page.title}");
  } else {
    print("${term.green('-')} ${page.title}");
  }
}

Future<void> _copyImages() async {
  // TODO: Different cover image for Kindle and EPUB.
  await _copyFile("asset/ebook/cover.png", "image/cover.png");

  for (var image in _imageFiles) {
    var relative = p.relative(image.path, from: p.join(_repoRoot, "site"));
    await _copyFile(image.path, relative);
  }
}

Future<void> _runZip(List<String> arguments) async {
  var result = await Process.run("zip", arguments,
      // TODO: "mobi" when generating MOBI.
      workingDirectory: _buildDir,
      runInShell: true);
  if (result.exitCode != 0) {
    print("${term.red('x')} zip ${arguments.join(' ')} "
        "(exit code ${result.exitCode})");
    if ((result.stdout as String).isNotEmpty) print(result.stdout);
    if ((result.stderr as String).isNotEmpty) print(result.stderr);
  } else {
    print("${term.green('-')} zip ${arguments.take(4).join(' ')}");
  }
}

Future<void> _writeFile(String path, String contents) async {
  await File(p.join(_buildDir, path)).writeAsString(contents);
  print("${term.green('-')} $path");
}

Future<void> _copyFile(String inputPath, String buildPath) async {
  var outputPath = p.join(_buildDir, buildPath);
  await Directory(p.dirname(outputPath)).create(recursive: true);
  await File(p.join(_repoRoot, inputPath)).copy(outputPath);
  print("${term.green('-')} $buildPath");
}

Future<void> _renderTemplate(
    String templatePath, Map<String, Object> data) async {
  var assetPath = p.join(_repoRoot, "asset/ebook", templatePath);
  var outputPath = p.join(_buildDir, templatePath);

  var template = Template(await File(assetPath).readAsString());
  var result = template.renderString(data);
  await File(outputPath).writeAsString(result);
  print("${term.green('-')} $templatePath");
}

Future<void> _runServer() async {
  Future<shelf.Response> handleRequest(shelf.Request request) async {
    var filePath = p.normalize(p.fromUri(request.url));
    if (filePath == ".") filePath = "index.html";
    var extension = p.extension(filePath).replaceAll(".", "");

    // Refresh files that are being requested.
    if (extension == "css") {
      _buildSass(skipUpToDate: true);
    }

    try {
      var contents = await File(p.join("build/epub", filePath)).readAsBytes();
      return shelf.Response.ok(contents, headers: {
        HttpHeaders.contentTypeHeader: mimeFromExtension(extension)
      });
    } on FileSystemException {
      print(
          "${term.red(request.method)} Not found: ${request.url} ($filePath)");
      return shelf.Response.notFound("Could not find '$filePath'.");
    }
  }

  var handler = const shelf.Pipeline().addHandler(handleRequest);

  var server = await io.serve(handler, "localhost", 8000);
  print("Serving at http://${server.address.host}:${server.port}");
}

// TODO: Simplify.
/// Process each SASS file.
void _buildSass({bool skipUpToDate = false}) {
  var moduleModified = _mostRecentlyModified(["asset/sass/*.scss"]);

  for (var source in Glob("asset/ebook/*.scss").listSync()) {
    var scssPath = p.normalize(source.path);
    var cssPath =
        p.join("build/epub", p.basenameWithoutExtension(source.path) + ".css");

    if (skipUpToDate && _isUpToDate(cssPath, scssPath, moduleModified)) {
      continue;
    }

    var output =
        sass.compile(scssPath, color: true, style: sass.OutputStyle.expanded);
    File(cssPath).writeAsStringSync(output);
    print("${term.green('-')} $cssPath");
  }
}

/// Returns `true` if [outputPath] was generated after [inputPath] and more
/// recently than [dependenciesModified].
bool _isUpToDate(
    String outputPath, String inputPath, DateTime dependenciesModified) {
  var outputModified = File(outputPath).lastModifiedSync();
  var inputModified = File(inputPath).lastModifiedSync();
  return outputModified.isAfter(dependenciesModified) &&
      outputModified.isAfter(inputModified);
}

/// The most recently modified time of all files that match [globs].
DateTime _mostRecentlyModified(List<String> globs) {
  DateTime latest;
  for (var glob in globs) {
    for (var entry in Glob(glob).listSync()) {
      if (entry is File) {
        var modified = entry.lastModifiedSync();
        if (latest == null || modified.isAfter(latest)) latest = modified;
      }
    }
  }

  return latest;
}
