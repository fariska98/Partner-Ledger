import 'dart:async';

/// For each [outer] event, listens to `inner(event)` and forwards its values,
/// cancelling the previous inner stream first ("switchMap").
///
/// Unlike `Stream.asyncExpand`, this does not wait for the previous inner
/// stream to finish — which matters when inner streams are endless
/// listeners such as Firestore snapshots.
Stream<R> switchLatest<T, R>(Stream<T> outer, Stream<R> Function(T value) inner) {
  late StreamController<R> ctrl;
  StreamSubscription<T>? outerSub;
  StreamSubscription<R>? innerSub;

  ctrl = StreamController<R>(
    onListen: () {
      outerSub = outer.listen(
        (value) {
          innerSub?.cancel();
          innerSub = inner(value).listen(ctrl.add, onError: ctrl.addError);
        },
        onError: ctrl.addError,
        onDone: () async {
          await innerSub?.cancel();
          await ctrl.close();
        },
      );
    },
    onPause: () {
      outerSub?.pause();
      innerSub?.pause();
    },
    onResume: () {
      outerSub?.resume();
      innerSub?.resume();
    },
    onCancel: () async {
      await innerSub?.cancel();
      await outerSub?.cancel();
    },
  );
  return ctrl.stream;
}
