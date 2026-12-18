/// Value equality for the theme entities, in twenty lines and no dependency.
///
/// The equality is load-bearing rather than decorative: a caller that polls a
/// console holds the spec it last built a [ThemeData] from and compares the
/// next one against it, so identity equality would rebuild every theme on
/// every poll. Specs parsed from two different encodings of the same theme --
/// `.rfwtxt` on device, JSON from the console -- are also compared to each
/// other to prove the two agree.
///
/// Hand-written `==` and `hashCode` across sixteen classes, one of them with
/// twenty-five fields, is where a silently forgotten field lives. A package
/// for it would be a dependency every importer of this one inherits, for code
/// that fits on a screen.
abstract class ThemeValue {
  const ThemeValue();

  /// The fields this value is made of, in a fixed order.
  List<Object?> get props;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThemeValue &&
          other.runtimeType == runtimeType &&
          _sameProps(props, other.props);

  @override
  int get hashCode => Object.hashAll(props);

  /// Spelled out, because these are compared in tests and a failure that says
  /// only `ThemeSpec != ThemeSpec` names nothing.
  @override
  String toString() => '$runtimeType(${props.join(', ')})';
}

bool _sameProps(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) {
    return false;
  }
  for (int i = 0; i < a.length; i += 1) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
