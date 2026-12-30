import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:percolator/percolator.dart';
import 'package:pool/pool.dart';

import '../model/snippet2.dart';
import '../util/term.dart' as term;

class CompileSnippetBuilder extends Builder<Snippet2> {
  final Pool _pool = Pool(Platform.numberOfProcessors);

  final Map<String, List<String>> _chapterTags;

  CompileSnippetBuilder(this._chapterTags);

  @override
  bool matches(Key key, Snippet2 snippet) {
    // Must be one of the snippets that we expect to compile.
    var chapter = _chapterTags[snippet.tag.chapter.title];
    if (chapter == null) return false;
    return chapter.contains(snippet.tag.name);
  }

  @override
  Future<void> build(BuildContext context, Key key, Snippet2 snippet) async {
    print('Compiling ${snippet.tag}...');

    var tag = snippet.tag;
    var buildName = '${tag.chapter.shortName}-${tag.directory}';
    var sourceDir = p.join(
      'gen',
      'snippets',
      tag.chapter.shortName,
      tag.directory,
    );

    var makeArguments = [
      '-f',
      'util/c.make',
      'NAME=$buildName',
      'MODE=release',
      'SOURCE_DIR=$sourceDir',
      'SNIPPET=true',
    ];

    var result = await _pool.withResource(
      () => Process.run('make', makeArguments),
    );

    if (result.exitCode == 0) {
      print("${term.green('PASS')} ${tag.chapter.title} / ${tag.name}");
    } else {
      print("${term.red('FAIL')} ${tag.chapter.title} / ${tag.name}");
      print(result.stdout);
      print(result.stderr);
      print('');
    }
  }
}
