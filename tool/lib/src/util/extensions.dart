extension MapExtensions<K, V> on Map<K, V> {
  Iterable<(K, V)> get pairs =>
      entries.map((entry) => (entry.key, entry.value));
}

extension RegExpExtensions on RegExp {
  String? match1(String input) {
    var match = firstMatch(input);
    if (match == null) return null;
    return match[1]!;
  }

  (String, String)? match2(String input) {
    var match = firstMatch(input);
    if (match == null) return null;
    return (match[1]!, match[2]!);
  }

  (String, String, String)? match3(String input) {
    var match = firstMatch(input);
    if (match == null) return null;
    return (match[1]!, match[2]!, match[3]!);
  }

  (String, String, String, String)? match4(String input) {
    var match = firstMatch(input);
    if (match == null) return null;
    return (match[1]!, match[2]!, match[3]!, match[4]!);
  }
}
