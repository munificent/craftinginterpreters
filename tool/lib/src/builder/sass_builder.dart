import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:percolator/percolator.dart';
import 'package:sass/sass.dart';

/// Compiles SCSS files to CSS.
class SassBuilder extends Builder<StringAsset> {
  @override
  bool matches(Key key, StringAsset asset) {
    var result =
        key.hasExtension('scss') &&
        key.isWithin('asset/sass') &&
        // Don't compile modules directly. Those shouldn't end up as their own
        // CSS files. They are only there to be included by others.
        !key.isWithin('asset/sass/module');
    return result;
  }

  @override
  Future<void> build(
    BuildContext context,
    Key key,
    StringAsset sassFile,
  ) async {
    var sassSource = await sassFile.readString();

    // TODO: Pass in error reporter that plumbs through build system.
    var result = await compileStringToResultAsync(
      sassSource,
      color: true,
      importers: [SassAssetImporter(context)],
      style: OutputStyle.expanded,
    );

    var cssKey = Key.join(
      'site',
      key.relativeTo('asset/sass'),
    ).changeExtension('css');
    context.output(cssKey, result.css);
  }
}

/// Loads imported SASS modules through the Percolator [Graph] so that we know
/// which SASS files depend on which others.
class SassAssetImporter extends AsyncImporter {
  final BuildContext _context;

  new(this._context);

  @override
  FutureOr<Uri?> canonicalize(Uri url) {
    return switch (url) {
      // It's an import from some other SASS file, so we have the path, we just
      // need to add an extension.
      Uri(scheme: 'asset', :var path) => url.replace(
        path: p.setExtension(path, '.scss'),
      ),
      // It's relative, so make it relative to the main SASS directory.
      Uri(scheme: '', :var path) => Uri(
        scheme: 'asset',
        path: p.url.join('asset', 'sass', p.setExtension(path, '.scss')),
      ),
      _ => throw ArgumentError('Unexpected SASS url "$url".'),
    };
  }

  @override
  FutureOr<ImporterResult?> load(Uri url) async {
    var contents = await _context
        .input<StringAsset>(Key(url.path))
        .readString();
    return ImporterResult(contents, sourceMapUrl: url, syntax: Syntax.scss);
  }
}
