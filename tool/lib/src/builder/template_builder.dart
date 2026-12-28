import 'package:betwixt/betwixt.dart';
import 'package:percolator/percolator.dart';
import 'package:source_span/source_span.dart';

/// Parses a Betwixt HTML file to a [Template].
class TemplateBuilder extends Builder<StringAsset> {
  @override
  bool matches(Key key, StringAsset _) =>
      key.isWithin('asset/template') && key.hasExtension('html');

  @override
  Future<void> build(BuildContext context, Key key, StringAsset asset) async {
    Future<String> readInclude(String name) {
      var includeSource = context.input<StringAsset>(
        Key.join('asset', 'template', '$name.html'),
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
      var outputKey = Key.join('template', key.relativeTo('asset/template'));
      context.output(outputKey, template);
    }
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
