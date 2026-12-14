import 'package:markdown/markdown.dart';

/// Custom Markdown to HTML renderer with some tweaks for the output we want.
class HtmlRenderer implements NodeVisitor {
  static const _blockTags = {
    'blockquote',
    'div',
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
    'hr',
    'li',
    'ol',
    'p',
    'pre',
    'ul',
  };

  // TODO: Make private.
  final StringBuffer _buffer = StringBuffer();

  final _elementStack = <Element>[];
  String? _lastVisitedTag;

  String render(List<Node> nodes) {
    for (final node in nodes) {
      node.accept(this);
    }

    _buffer.writeln();

    return _buffer.toString();
  }

  @override
  void visitText(Text text) {
    var content = text.text;
    var trimmed = content.trimLeft();

    // Put a newline before inline HTML markup for block-level tags.
    if (trimmed.startsWith('<aside') ||
        trimmed.startsWith('</aside') ||
        trimmed.startsWith('<div') ||
        trimmed.startsWith('</div')) {
      _buffer.writeln();
      content = content.trimLeft();
    }

    if (const ['p', 'li'].contains(_lastVisitedTag)) {
      content = content.trimLeft();
    }
    _buffer.write(content);

    if (_buffer.toString().endsWith('somewhere.</p><aside name="dead">')) {
      print('!');
    }

    _lastVisitedTag = null;
  }

  @override
  bool visitElementBefore(Element element) {
    // Separate block-level elements with newlines.
    if (_buffer.isNotEmpty && _blockTags.contains(element.tag)) {
      _buffer.writeln();
    }

    _buffer.write('<${element.tag}');

    for (var entry in element.attributes.entries) {
      _buffer.write(' ${entry.key}="${entry.value}"');
    }

    _lastVisitedTag = element.tag;

    if (element.isEmpty) {
      // Empty element like <hr/>.
      _buffer.write(' />');
      if (element.tag == 'br') _buffer.write('\n');
      return false;
    } else {
      _elementStack.add(element);
      _buffer.write('>');
      return true;
    }
  }

  @override
  void visitElementAfter(Element element) {
    assert(identical(_elementStack.last, element));

    // TODO: If-case.
    if (element.children != null &&
        element.children!.isNotEmpty &&
        _blockTags.contains(_lastVisitedTag) &&
        _blockTags.contains(element.tag)) {
      _buffer.writeln();
    } else if (element.tag == 'blockquote') {
      _buffer.writeln();
    }
    _buffer.write('</${element.tag}>');

    _lastVisitedTag = _elementStack.removeLast().tag;
  }
}
