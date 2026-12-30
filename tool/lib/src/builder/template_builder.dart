import 'package:betwixt/betwixt.dart';
import 'package:percolator/percolator.dart';
import 'package:source_span/source_span.dart';

import '../model/medium.dart';

/// Parses a Betwixt HTML file to a [Template].
class TemplateBuilder extends Builder<StringAsset> {
  final String _templateDirectory;

  TemplateBuilder(Medium media)
    : _templateDirectory = switch (media) {
        .print || .web => 'asset/template',
        .ePub || .kindle => 'asset/ebook',
      };

  @override
  bool matches(Key key, StringAsset _) =>
      key.isWithin(_templateDirectory) && key.hasExtension('html');

  @override
  Future<void> build(BuildContext context, Key key, StringAsset asset) async {
    Future<String> readInclude(String name) {
      var includeSource = context.input<StringAsset>(
        Key.join(_templateDirectory, '$name.html'),
      );
      return includeSource.readString();
    }

    var template = await Template.compile(
      await asset.readString(),
      key.toString(),
      loader: readInclude,
      reporter: PercolatorErrorReporter(context),
    );

    if (template != null) {
      var outputKey = Key.join('template', key.relativeTo(_templateDirectory));
      context.output(outputKey, template);
    }

    print('Compiled template "$key"');
  }
}

/// A Betwixt error reporter that plumbs the error through to package:percolator/.
class PercolatorErrorReporter implements ErrorReporter {
  final BuildContext _context;

  PercolatorErrorReporter(this._context);

  @override
  void report(SourceSpan span, String message) {
    _context.error(span.message(message));
  }
}
