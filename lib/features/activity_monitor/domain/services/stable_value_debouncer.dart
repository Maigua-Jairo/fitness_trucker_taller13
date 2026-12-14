/// Debounce sobre un valor que cambia con frecuencia.
/// Devuelve el valor solo cuando:
///  1) se ha mantenido estable durante [hold], y
///  2) es distinto del último valor que ya se devolvió.
/// En otro caso devuelve null.
class StableValueDebouncer<T> {
  StableValueDebouncer({required this.hold});

  final Duration hold;

  T? _candidate;
  DateTime? _candidateSince;
  T? _announced;

  T? offer(T value, DateTime now, {bool immediate = false}) {
    if (value != _candidate) {
      _candidate = value;
      _candidateSince = now;
    }

    if (immediate) {
      if (value == _announced) return null;
      _announced = value;
      return value;
    }

    final since = _candidateSince ?? now;
    if (now.difference(since) < hold) return null;
    if (value == _announced) return null;

    _announced = value;
    return value;
  }
}
