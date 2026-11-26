import 'dart:async';

import 'package:exp_tracker/core/streams.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mirrors the session stream: auth state (user id or null) → an endless
/// profile listener for that user. Sign-out must get through even though the
/// profile listener never completes.
void main() {
  late StreamController<String?> auth;
  late List<StreamController<String>> profiles;

  Stream<String?> profileFor(String? uid) {
    if (uid == null) return Stream.value(null);
    final c = StreamController<String>();
    profiles.add(c);
    c.add('profile:$uid'); // like a Firestore snapshot; never closes
    return c.stream;
  }

  setUp(() {
    auth = StreamController<String?>();
    profiles = [];
  });

  test('asyncExpand swallows sign-out (the bug)', () async {
    final seen = <String?>[];
    final sub = auth.stream.asyncExpand(profileFor).listen(seen.add);
    auth.add('u1');
    await pumpEventQueue();
    auth.add(null); // sign out
    await pumpEventQueue();
    expect(seen, ['profile:u1']); // null never arrives -> UI stays signed in
    await sub.cancel();
  });

  test('switchLatest delivers sign-out and cancels the old listener', () async {
    final seen = <String?>[];
    final sub = switchLatest(auth.stream, profileFor).listen(seen.add);
    auth.add('u1');
    await pumpEventQueue();
    auth.add(null); // sign out
    await pumpEventQueue();
    expect(seen, ['profile:u1', null]);
    expect(profiles.single.hasListener, isFalse); // old profile listener cancelled

    auth.add('u2'); // sign in as someone else
    await pumpEventQueue();
    expect(seen.last, 'profile:u2');

    profiles.first.add('late update for u1'); // stale listener must not leak through
    await pumpEventQueue();
    expect(seen.last, 'profile:u2');
    await sub.cancel();
  });
}
