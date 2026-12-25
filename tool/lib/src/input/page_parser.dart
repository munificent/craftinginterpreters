import 'dart:io';

import 'package:tool/src/util/extensions.dart';

import '../model/code_tag.dart';
import '../model/page.dart';
import '../util/text.dart';

final _codePattern = RegExp(r'^\^code ([-a-z0-9]+)( \(([^)]+)\))?$');
final _headingPattern = RegExp(r'^(#{1,3}) ');
final _beforePattern = RegExp(r'(\d+) before');
final _afterPattern = RegExp(r'(\d+) after');

/// Parses the contents of the Markdown file for [page] to extract its metadata,
/// code tags, section headings, etc.
PageFile parsePage(Page page) {
  var headings = <String, Heading>{};
  var codeTagsByName = <String, CodeTag>{};
  String? designNote;
  var hasChallenges = false;

  var headingIndex = 0;
  var subheadingIndex = 0;

  var lines = File(page.markdownPath).readAsLinesSync();
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];

    if (_codePattern.firstMatch(line) case var match?) {
      var codeTag = _createCodeTag(
        page,
        codeTagsByName.length,
        match[1]!,
        match[3],
      );
      codeTagsByName[codeTag.name] = codeTag;
      continue;
    }

    if (_headingPattern.match1(line) case var headingType?) {
      // Keep track of the headings so we can add section navigation for them.
      var level = headingType.length;
      var name = line.substring(level).trim().pretty;

      if (level == 2) {
        headingIndex += 1;
        subheadingIndex = 0;
      } else if (level == 3) {
        subheadingIndex += 1;
      }

      var heading = Heading(
        level,
        headingIndex,
        level == 3 ? subheadingIndex : null,
        name,
      );

      if (heading.isChallenges) hasChallenges = true;
      if (heading.isDesignNote) {
        designNote = heading.name.substring('Design Note: '.length);
      }

      headings[line] = heading;
    }
  }

  //  # Validate that every snippet for the chapter is included.
  //  for name, snippet in snippets.items():
  //    if name != 'not-yet' and name != 'omit' and snippet != False:
  //      errors.append("Unused snippet {}".format(name))
  //
  //  # Show any errors at the top of the file.
  //  if errors:
  //    error_markdown = ""
  //    for error in errors:
  //      error_markdown += "**Error: {}**\n\n".format(error)
  //    contents = error_markdown + contents
  //
  return PageFile(lines, headings, hasChallenges, designNote, codeTagsByName);
}

CodeTag _createCodeTag(Page page, int index, String name, String? options) {
  // Parse the location annotations after the name, if present.
  var showLocation = true;
  var beforeCount = 0;
  var afterCount = 0;

  if (options != null) {
    for (var option in options.split(', ')) {
      if (option == 'no location') {
        showLocation = false;
        continue;
      }

      if (_beforePattern.match1(option) case var count?) {
        beforeCount = int.parse(count);
        continue;
      }

      if (_afterPattern.match1(option) case var count?) {
        afterCount = int.parse(count);
        continue;
      }

      throw "Unknown code option '$option'";
    }
  }

  return CodeTag(page, name, index, beforeCount, afterCount, showLocation);
}
