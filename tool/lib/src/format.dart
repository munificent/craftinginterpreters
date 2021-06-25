/// The book format being rendered to.
enum Format {
  /// HTML for the web.
  web,

  /// XML for importing into InDesign.
  print,

  /// ePUB.
  eBook,
}

extension FormatExtension on Format {
  bool get isWeb => this != Format.print;
  bool get isPrint => this == Format.print;
}
