/// Serializes local writes and sync commits without blocking callers on errors.
class SyncMutationGate {
  Future<void> _tail = Future<void>.value();

  Future<void> get idle => _tail;

  Future<T> run<T>(Future<T> Function() mutation) {
    final result = _tail.then((_) => mutation());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }
}
