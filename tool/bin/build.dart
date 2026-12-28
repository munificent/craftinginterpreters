import 'dart:io';

import 'package:mime_type/mime_type.dart';
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' as io;
import 'package:tool/src/build_graph.dart';
import 'package:tool/src/model/format.dart';
import 'package:tool/src/util/term.dart' as term;

Future<void> main(List<String> arguments) async {
  var graph = BuildGraph(Format.web);
  await graph.initialize();
  await graph.build();

  // await _buildSass();
  // await _buildPages();

  if (arguments.contains('--serve')) {
    await _runServer();
  }
}

Future<void> _runServer() async {
  Future<shelf.Response> handleRequest(shelf.Request request) async {
    var filePath = p.normalize(p.fromUri(request.url));
    if (filePath == '.') filePath = 'index.html';
    var extension = p.extension(filePath).replaceAll('.', '');

    // Refresh files that are being requested.
    // if (extension == 'html') {
    //   await _buildPages();
    // } else if (extension == 'css') {
    //   await _buildSass();
    // }

    try {
      var contents = await File(p.join('site', filePath)).readAsBytes();
      return shelf.Response.ok(
        contents,
        headers: {HttpHeaders.contentTypeHeader: mimeFromExtension(extension)!},
      );
    } on FileSystemException {
      print(
        '${term.red(request.method)} Not found: ${request.url} ($filePath)',
      );
      return shelf.Response.notFound("Could not find '$filePath'.");
    }
  }

  var handler = const shelf.Pipeline().addHandler(handleRequest);

  var server = await io.serve(handler, 'localhost', 8000);
  print('Serving at http://${server.address.host}:${server.port}');
}
