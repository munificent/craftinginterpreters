import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:percolator/percolator.dart';
import 'package:pool/pool.dart';

import '../util/term.dart' as term;

/// Writes assets to disk.
class OutputFileBuilder extends Builder<Object> {
  final String _outputDirectory;

  /// Don't do too many file operations at once or we risk running out of file
  /// descriptors.
  final Pool _filePool = Pool(200);

  OutputFileBuilder(this._outputDirectory);

  @override
  bool matches(Key key, Object asset) => key.isWithin(_outputDirectory);

  @override
  Future<void> build(BuildContext context, Key key, Object asset) async {
    await _filePool.withResource(() async {
      var path = p.fromUri(key.toString());
      await Directory(p.dirname(path)).create(recursive: true);

      var success = true;
      switch (asset) {
        case BinaryAsset asset:
          await File(path).writeAsBytes(await asset.readBytes());
        case StringAsset asset:
          await File(path).writeAsString(await asset.readString());
        case String string:
          await File(path).writeAsString(string);
        default:
          success = false;
      }

      if (success) {
        print("${term.green('Write')} $path");
      } else {
        print("Don't know how to write '$path' (${asset.runtimeType}).");
      }
    });
  }
}
