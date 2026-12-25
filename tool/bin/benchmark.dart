import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:tool/src/util/extensions.dart';

void main(List<String> arguments) {
  if (arguments.isEmpty) {
    print('Usage: benchmark.dart [interpreters...] <benchmark>');
    exit(1);
  }

  var interpreters = ['build/clox'];
  var benchmark = arguments.last;
  if (arguments.length > 1) {
    interpreters = arguments.sublist(0, arguments.length - 1);
  }

  if (interpreters.length > 1) {
    _runComparison(interpreters, benchmark);
  } else {
    _runBenchmark(interpreters[0], benchmark);
  }
}

void _runBenchmark(String interpreter, String benchmark) {
  var trial = 1;
  var best = 9999.0;

  for (;;) {
    var elapsed = _runTrial(interpreter, benchmark);
    if (elapsed < best) best = elapsed;

    var bestSeconds = best.toStringAsFixed(2);
    print('trial #$trial  $interpreter   best ${bestSeconds}s');
    trial++;
  }
}

/// Runs the benchmark once and returns the elapsed time.
double _runTrial(String interpreter, String benchmark) {
  var result = Process.runSync(interpreter, [
    p.join('test', 'benchmark', '$benchmark.lox'),
  ]);
  var outLines = const LineSplitter().convert(result.stdout as String);

  // Remove the trailing last empty line.
  if (outLines.last == '') outLines.removeLast();

  // The benchmark should print the elapsed time last.
  return double.parse(outLines.last);
}

void _runComparison(List<String> interpreters, String benchmark) {
  var trial = 1;
  var best = {for (var interpreter in interpreters) interpreter: 9999.0};

  for (;;) {
    // Run each interpreter and update the best time found so far.
    for (var (interpreter, time) in best.pairs) {
      var elapsed = _runTrial(interpreter, benchmark);
      if (elapsed < time) best[interpreter] = elapsed;
    }

    // Find which interpreters have the best and worst overall times.
    var bestTime = 9999.0;
    var worstTime = 0.0;
    var bestInterpreter = '';
    for (var (interpreter, time) in best.pairs) {
      if (time < bestTime) {
        bestTime = time;
        bestInterpreter = interpreter;
      }
      if (time > worstTime) {
        worstTime = time;
      }
    }

    // Turn the time measurement into an effort measurement in units where 1
    // "work" is just the total thing the benchmark does.
    var worstWork = 1.0 / worstTime;

    print('trial #$trial');
    for (var (interpreter, time) in best.pairs) {
      String suffix;
      if (interpreter == bestInterpreter) {
        var bestWork = 1.0 / time;
        var workRatio = bestWork / worstWork;
        var faster = 100 * (workRatio - 1.0);
        suffix = '${faster.toStringAsFixed(4)}% faster';
      } else {
        var ratio = time / bestTime;
        suffix = '${ratio.toStringAsFixed(4)}x time of best';
      }
      var bestString = time.toStringAsFixed(4);
      print('  ${interpreter.padRight(30)}   best ${bestString}s  $suffix');
    }

    trial++;
  }
}
