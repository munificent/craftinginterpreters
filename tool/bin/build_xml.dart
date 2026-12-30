import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:tool/src/build_graph.dart';
import 'package:tool/src/model/medium.dart';

/// Generate the XML used to import into InDesign.

Future<void> main(List<String> arguments) async {
  var xmlDirectory = Directory(p.join('build', 'xml'));
  if (await xmlDirectory.exists()) {
    await xmlDirectory.delete(recursive: true);
  }

  var graph = BuildGraph(Medium.print);
  await graph.initialize();
  await graph.build();
}
