import 'dart:async';

import 'package:betwixt/betwixt.dart';
import 'package:percolator/percolator.dart';

import '../book_data.dart';
import '../markdown/markdown.dart';
import '../model/book2.dart';
import '../model/code_tag2.dart';
import '../model/medium.dart';
import '../model/page2.dart';
import '../model/snippet2.dart';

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

/// Generates HTML pages from Markdown and source code for the eBook version.
class EpubHtmlBuilder extends Builder<Page2> {
  final Medium _media;

  new(this._media);

  @override
  bool matches(Key key, Page2 _) {
    // The eBook doesn't use the index page.
    return key.basename != 'index';
  }

  @override
  Future<void> build(BuildContext context, Key key, Page2 page) async {
    print('build ebook html for $key');

    var bookPage = Book2.instance.findPage(key.basenameWithoutExtension);

    // Look up all the snippets.
    var snippets = <CodeTag2, Snippet2>{
      for (var codeTag in page.codeTags.values)
        codeTag: context.input<Snippet2>(
          Key.join('snippet', bookPage.fileName, codeTag.name),
        ),
    };

    var body = renderMarkdown(bookPage, page, _media, snippets);

    // EPUB files don't support aside tags so turn them into divs.
    body = body.replaceAll(_asidePattern, '<div class="aside">');
    body = body.replaceAll('</aside>', '</div>');

    // Discard spans since they aren't used.
    // TODO: Hoist regex.
    body = body.replaceAllMapped(
      RegExp(
        r'<span\s+name="[a-z0-9-]+">(.*?)</span>',
        multiLine: true,
        dotAll: true,
      ),
      (match) => match[1]!,
    );

    // Wrap <img> tags in paragraphs if they aren't already.
    body = body.replaceAllMapped(
      RegExp(r'</(\w+)>\s*(<img(.*?)>)\s*<', multiLine: true),
      (match) => '</${match[1]}><p>${match[2]}</p><',
    );

    // Hack. Fix the example snippet in the intro.
    if (bookPage.fileName == 'introduction') {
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
      if (!body.contains(introSnippet)) {
        throw Exception('Could not find intro snippet in introduction.');
      }

      body = body.replaceAll(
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
    body = body.replaceAll(_asideHighlightedCommentPattern, '');
    body = body.replaceAllMapped(
      _asideHighlightedWithCommentPattern,
      (match) => '<code class="c">// ${match[1]}</code>',
    );
    body = body.replaceAll(_asideCommentPattern, '');
    body = body.replaceAllMapped(
      _asideWithCommentPattern,
      (match) => '<code>// ${match[1]}</code>',
    );

    // Write the output.
    var template = context.input<Template>(
      Key('template/${bookPage.template}.html'),
    );
    var data = buildTemplateData(
      context,
      bookPage,
      page,
      body,
      kindle: _media == .kindle,
    );
    var output = await template.render(data);

    // Write the output.
    var htmlKey = Key.join(
      'build',
      _media == .kindle ? 'kindle' : 'epub',
      key.relativeTo('page'),
    ).changeExtension('html');
    context.output(htmlKey, output);
  }
}
