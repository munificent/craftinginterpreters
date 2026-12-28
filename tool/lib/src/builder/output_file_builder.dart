import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:percolator/percolator.dart';
import 'package:tool/src/model/format.dart';
import 'package:tool/src/util/term.dart' as term;

/// Writes assets to disk.
class OutputFileBuilder extends Builder<Object> {
  final String _outputDirectory;

  OutputFileBuilder(Format format, {bool? kindle})
    : _outputDirectory = switch (format) {
        .web => 'site',
        .print => 'build/xml',
        .eBook => kindle! ? 'build/kindle' : 'build/epub',
      };

  @override
  bool matches(Key key, Object asset) => key.isWithin(_outputDirectory);

  @override
  Future<void> build(BuildContext context, Key key, Object asset) async {
    // TODO: Use a pool and do writes asynchronously and concurrently?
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
  }
}
