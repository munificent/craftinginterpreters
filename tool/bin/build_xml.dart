import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:tool/src/build_graph.dart';
import 'package:tool/src/model/format.dart';

/// Generate the XML used to import into InDesign.

Future<void> main(List<String> arguments) async {
  var xmlDirectory = Directory(p.join('build', 'xml'));
  await xmlDirectory.delete(recursive: true);

  var graph = BuildGraph(Format.print);
  await graph.initialize();
  await graph.build();
}
