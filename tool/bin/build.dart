import 'package:tool/src/build_graph.dart';
import 'package:tool/src/medium.dart';

Future<void> main(List<String> arguments) async {
  var graph = BuildGraph(Medium.web);
  await graph.initialize();
  await graph.build();

  if (arguments.contains('--serve')) {
    await graph.serve();
  }
}
