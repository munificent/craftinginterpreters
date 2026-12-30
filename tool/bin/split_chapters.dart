import 'package:tool/src/build_graph.dart';

void main(List<String> arguments) async {
  var graph = BuildGraph.splitChapters();
  await graph.initialize();
  await graph.build();
}
