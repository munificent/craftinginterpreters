import 'package:tool/src/model/book.dart';
import 'package:tool/src/split_chapter.dart';

void main(List<String> arguments) {
  var book = Book();
  for (var page in book.pages) {
    if (page.language == null) continue;
    splitChapter(book, page);
  }
}
