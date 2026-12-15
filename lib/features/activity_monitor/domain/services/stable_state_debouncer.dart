import 'dart:async';

/// Debounce de estado estable.
///
/// En un stream de sensores el valor llega constantemente (5 veces por
/// segundo en esta app), así que un debounce "clásico" (emitir cuando el
/// stream deja de emitir) nunca dispararía. Aquí se aplica la misma idea al
/// **valor**: un estado candidato solo se emite cuando
///
///   1. se ha mantenido sin interrupciones durante [holdTime], y
///   2. es distinto del último estado emitido (anunciado).
///
/// Si en medio aparece otro estado, el cronómetro se reinicia. Así un pico de
/// "corriendo" de medio segundo mientras se camina nunca llega a la voz, y
/// tampoco se repite "Estás caminando" si ya se dijo.
class StableStateDebouncer<T> {
  Duration holdTime;

  T? _candidate;
  DateTime? _candidateSince;
  T? _lastEmitted;

  StableStateDebouncer(this.holdTime);

  T? get lastEmitted => _lastEmitted;
  T? get candidate => _candidate;

  /// Tiempo que el candidato actual lleva estable.
  Duration stableFor(DateTime now) => _candidateSince == null
      ? Duration.zero
      : now.difference(_candidateSince!);

  /// Registra una lectura. Devuelve el estado a anunciar o `null`.
  T? add(T state, DateTime now) {
    if (state != _candidate) {
      _candidate = state;
      _candidateSince = now;
    }
    if (_candidate != _lastEmitted &&
        now.difference(_candidateSince!) >= holdTime) {
      _lastEmitted = _candidate;
      return _lastEmitted;
    }
    return null;
  }

  void reset() {
    _candidate = null;
    _candidateSince = null;
    _lastEmitted = null;
  }

  /// Versión como [StreamTransformer] para usarlo directamente sobre un
  /// stream de estados.
  static StreamTransformer<T, T> transformer<T>(
    Duration holdTime, {
    DateTime Function()? clock,
  }) {
    final now = clock ?? DateTime.now;
    return StreamTransformer<T, T>.fromBind((source) {
      final debouncer = StableStateDebouncer<T>(holdTime);
      return source
          .map((s) => debouncer.add(s, now()))
          .where((s) => s != null)
          .cast<T>();
    });
  }
}
