/// The book format being rendered to.
enum Medium {
  /// HTML for the web.
  web,

  /// XML for importing into InDesign.
  print,

  /// ePUB eBook.
  ePub,

  /// Kindle eBook.
  kindle;

  bool get isWeb => this == .web;
  bool get isPrint => this == .print;
  bool get isEBook => this == .ePub || this == .kindle;
}
