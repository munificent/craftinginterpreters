/// The context in which a line of code appears. The chain of types and
/// functions it's in.
class Location {
  final Location? parent;
  final String kind;
  String? _name; // TODO: Late?
  final String? signature;

  /// If [kind] is "method" or "function" then this tracks where we are
  /// declaring or defining the function.
  final bool isFunctionDeclaration;

  Location(
    this.parent,
    this.kind,
    this._name, {
    this.signature,
    this.isFunctionDeclaration = false,
  });

  String get name => _name!;

  set name(String value) {
    // Can only set the name if it's an unnamed typedef.
    assert(_name == null);
    _name = value;
  }

  bool get isFile => kind == 'file';

  bool get isFunction =>
      const {'constructor', 'function', 'method'}.contains(kind);

  int get depth {
    Location? current = this;
    var result = 0;
    while (current != null) {
      result++;
      current = current.parent;
    }
    return result;
  }

  @override
  String toString() {
    var result = '$kind $name';
    if (signature != null) result += '($signature)';
    if (parent != null) result = '$parent > $result';
    return result;
  }

  /// Generates a string of HTML that describes a snippet at this location,
  /// when following the [preceding] location.
  String? toHtml(Location? preceding, List<String> removed) {
    // Note: The order of these is highly significant.
    switch (parent) {
      case _ when kind == 'new':
        return 'create new file';

      case _ when kind == 'top':
        return 'add to top of file';

      case var parent? when kind == 'class' && parent.kind == 'class':
        return 'nest inside class <em>${parent.name}</em>';

      //  Hack. There's one place where we add a new overload and that shouldn't
      //  be treated as in the same function. But we can't always look at the
      //  signature because there's another place where a change signature would
      //  confuse the build script. So just check for the one-off case here.
      case _
          when isFunction &&
              preceding == this &&
              name == 'resolve' &&
              signature == 'Expr expr':
        return 'add after <em>${preceding!.name}</em>(${preceding.signature})';

      // We're still inside a function.
      case _ when isFunction && preceding == this:
        return 'in <em>$name</em>()';

      // Hack. We don't appear to be in the middle of a function, but we are
      // replacing lines, so assume we're replacing the entire function.
      case _ when isFunction && removed.isNotEmpty:
        return '$kind <em>$name</em>()';

      case _ when preceding == null:
        return null;

      // We're nested inside a type.
      case _ when parent == preceding && !preceding.isFile:
        return 'in ${preceding.kind} <em>${preceding.name}</em>';

      // We're still inside a type.
      case _ when preceding == this && !isFile:
        return 'in $kind <em>$name</em>';

      // We aren't inside a function, but we do know the preceding one.
      case _ when preceding.isFunction:
        return 'add after <em>${preceding.name}</em>()';

      // We aren't inside any function, but we do know what we follow.
      case _ when !preceding.isFile:
        return 'add after ${preceding.kind} <em>${preceding.name}</em>';

      // If we get here, there isn't a useful location to show. The snippet will
      // have enough surrounding context to make it clear. This is usually stuff
      // like imports or includes near the top of the file.
      default:
        return null;
    }
  }

  /// Generates a string of InDesign XML that describes a snippet at this
  /// location, when following the [preceding] location.
  ///
  /// This is similar to [toHtml] but uses different tags and places the
  /// signatures inside the tags instead of outside.
  String? toXml(Location preceding, List<String> removed) {
    // Note: The order of these is highly significant.
    switch (parent) {
      case _ when kind == 'new':
        return 'create new file';
      case _ when kind == 'top':
        return 'add to top of file';

      case var parent? when kind == 'class' && parent.kind == 'class':
        return 'nest inside class '
            '<location-type>${parent.name}</location-type>';

      //  Hack. There's one place where we add a new overload and that shouldn't
      //  be treated as in the same function. But we can't always look at the
      //  signature because there's another place where a change signature would
      //  confuse the build script. So just check for the one-off case here.
      case _
          when isFunction &&
              preceding == this &&
              name == 'resolve' &&
              signature == 'Expr expr':
        return 'add after <location-fn>${preceding.name}'
            '(${preceding.signature})</location-fn>';

      // We're still inside a function.
      case _ when isFunction && preceding == this:
        return 'in <location-fn>$name()</location-fn>';

      // Hack. We don't appear to be in the middle of a function, but we are
      // replacing lines, so assume we're replacing the entire function.
      case _ when isFunction && removed.isNotEmpty:
        return '$kind <location-fn>$name()</location-fn>';

      // We're nested inside a type.
      case _ when parent == preceding && !preceding.isFile:
        return 'in ${preceding.kind} '
            '<location-type>${preceding.name}</location-type>';

      // We're still inside a type.
      case _ when preceding == this && !isFile:
        return 'in $kind <location-type>$name</location-type>';

      // We aren't inside a function, but we do know the preceding one.
      case _ when preceding.isFunction:
        return 'add after <location-fn>${preceding.name}()</location-fn>';

      // We aren't inside any function, but we do know what we follow.
      case _ when !preceding.isFile && preceding.isFunction:
        return 'add after ${preceding.kind} '
            '<location-fn>${preceding.name}()</location-fn>';
      case _ when !preceding.isFile:
        return 'add after ${preceding.kind} '
            '<location-type>${preceding.name}</location-type>';

      // If we get here, there isn't a useful location to show. The snippet will
      // have enough surrounding context to make it clear. This is usually stuff
      // like imports or includes near the top of the file.
      default:
        return null;
    }
  }

  @override
  bool operator ==(Object other) {
    // Note: Signature is deliberately not considered part of equality. There's
    // a case in calls-and-functions where the signature of a function changes
    // and it confuses the build script if we treat the signatures as
    // significant.
    return other is Location && kind == other.kind && name == other.name;
  }

  @override
  int get hashCode => kind.hashCode ^ name.hashCode;

  /// Discard as many children as needed to get to [depth] parents.
  Location popToDepth(int depth) {
    Location? current = this;
    var locations = <Location>[];
    while (current != null) {
      locations.add(current);
      current = current.parent;
    }

    // If we are already shallower, there is nothing to pop.
    if (locations.length < depth + 1) return this;

    return locations[locations.length - depth - 1];
  }
}
