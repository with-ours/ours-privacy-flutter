// What an opt-out promises: a new visitor ID, and no event recorded before it
// is sent afterwards, even when storage fails part-way.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ours_privacy/ours_privacy.dart';
import 'package:ours_privacy/src/testing.dart';

import 'helpers/facade_harness.dart';

class _FailableStorage extends FacadeStorage {
  bool Function(String key) fails = (_) => false;

  @override
  Future<void> setItem(String key, String value) {
    if (fails(key)) throw StateError('storage is full');
    return super.setItem(key, value);
  }

  @override
  Future<void> removeItem(String key) {
    if (fails(key)) throw StateError('storage is full');
    return super.removeItem(key);
  }
}

void main() {
  const token = 'opt-out-token';
  late FacadeHarness h;
  late _FailableStorage storage;

  setUp(() {
    h = FacadeHarness();
    h.respond = facadeIndexedSuccess;
    storage = _FailableStorage();
  });

  tearDown(() => h.dispose());

  Future<OursPrivacy> start({String? visitorId}) async {
    final op = h.create();
    await op.init(token, storage: storage, visitorId: visitorId);
    return op;
  }

  String stored() => jsonEncode(storage.values);
  String sent() => jsonEncode(h.bodies);

  test('PC-04 opt-out rotates the visitor ID', () async {
    final op = await start(visitorId: 'before-opt-out');
    await op.optOutTracking();
    final rotated = op.getVisitorId();
    expect(rotated, isNotEmpty);
    expect(rotated, isNot('before-opt-out'));

    await h.restart();
    h.appState.currentState = OursAppState.resumed;
    final restarted = await start();
    expect(restarted.getVisitorId(), rotated);
    expect(restarted.hasOptedOutTracking(), isTrue);
  });

  test('PC-05 events after opt-out carry is_manually_set_id = true', () async {
    final op = await start();
    await op.optOutTracking();
    final rotated = op.getVisitorId();
    await op.optInTracking();
    await op.flush();

    expect(h.bodies, isNotEmpty);
    for (final body in h.bodies) {
      expect(body['is_manually_set_id'], isTrue);
      expect([
        for (final item in body['data']! as List) (item as Map)['visitor_id'],
      ], everyElement(rotated));
    }
  });

  test('clears queued events when saving the decision fails', () async {
    final op = await start(visitorId: 'before-opt-out');
    op.updateDefaultEventProperties({'plan': 'secret-plan'});
    await op.track('secret-event');
    expect(stored(), contains('secret-event'));

    storage.fails = (key) => key.contains('_OPT_OUT');
    await expectLater(
      op.optOutTracking(),
      throwsA(isA<OursPrivacyException>()),
    );
    expect(op.hasOptedOutTracking(), isTrue);
    expect(stored(), isNot(contains('secret-event')));

    storage.fails = (_) => false;
    await op.optInTracking();
    await op.track('after');
    await op.flush();
    expect(sent(), contains('after'));
    expect(sent(), isNot(contains('secret')));
    expect(sent(), isNot(contains('before-opt-out')));
  });

  test(
      'never sends events from before an opt-out whose queue could not be '
      'cleared', () async {
    final op = await start(visitorId: 'before-opt-out');
    await op.track('secret-event');

    storage.fails = (_) => true;
    await expectLater(
      op.optOutTracking(),
      throwsA(isA<OursPrivacyException>()),
    );
    storage.fails = (_) => false;
    await op.optInTracking();
    await op.track('after');
    await op.flush();

    expect(sent(), contains('after'));
    expect(sent(), isNot(contains('secret-event')));
    expect(sent(), isNot(contains('before-opt-out')));
    expect(stored(), isNot(contains('secret-event')));
  });

  for (final (name, fails) in <(String, bool Function(String))>[
    ('the visitor ID', (key) => key.endsWith('_DEVICE_ID')),
    (
      'every identity key',
      (key) =>
          key.endsWith('_DEVICE_ID') ||
          key.endsWith('_IS_MANUALLY_SET_ID') ||
          key.endsWith('_OPT_OUT_ROTATED_V1'),
    ),
  ]) {
    test(
        'never resumes under the old visitor ID after a restart when saving '
        '$name failed', () async {
      final op = await start(visitorId: 'before-opt-out');
      storage.fails = fails;
      await expectLater(
        op.optOutTracking(),
        throwsA(isA<OursPrivacyException>()),
      );
      expect(op.getVisitorId(), isNot('before-opt-out'));

      await h.restart();
      storage.fails = (_) => false;
      final restarted = await start();
      expect(restarted.hasOptedOutTracking(), isTrue);
      expect(restarted.getVisitorId(), isNot('before-opt-out'));
      await restarted.optInTracking();
      await restarted.flush();
      expect(sent(), contains(r'$opt_in'));
      expect(sent(), isNot(contains('before-opt-out')));
    });
  }

  test('keeps tracking closed until the new visitor ID is saved', () async {
    final op = await start(visitorId: 'before-opt-out');
    storage.fails = (key) => key.endsWith('_DEVICE_ID');
    await expectLater(
      op.optOutTracking(),
      throwsA(isA<OursPrivacyException>()),
    );
    await expectLater(op.optInTracking(), throwsA(isA<OursPrivacyException>()));
    expect(op.hasOptedOutTracking(), isTrue);

    storage.fails = (_) => false;
    await op.optInTracking();
    final rotated = op.getVisitorId();
    expect(rotated, isNot('before-opt-out'));
    await h.restart();
    final restarted = await start();
    expect(restarted.getVisitorId(), rotated);
    expect(restarted.hasOptedOutTracking(), isFalse);
  });

  test(
    'replaces the visitor ID once for an opt-out stored by an older version',
    () async {
      await start(visitorId: 'before-opt-out');
      await h.restart();
      storage.values['OURSPRIVACY_${token}_OPT_OUT'] = 'true';
      storage.values['OURSPRIVACY_${token}_OPT_OUT_DECISION_V1'] = 'true';

      final upgraded = (await start()).getVisitorId();
      expect(upgraded, isNot('before-opt-out'));
      await h.restart();
      expect((await start()).getVisitorId(), upgraded);
    },
  );

  test(
    'keeps the visitor ID when tracking is only opted out by default',
    () async {
      final op = h.create();
      await op.init(token, storage: storage, optOutTrackingByDefault: true);
      final visitorId = op.getVisitorId();
      await h.restart();
      final restarted = h.create();
      await restarted.init(
        token,
        storage: storage,
        optOutTrackingByDefault: true,
      );
      await restarted.optInTracking();
      expect(restarted.getVisitorId(), visitorId);
    },
  );

  test('keeps an ID chosen while opted out across restarts', () async {
    final op = await start();
    await op.optOutTracking();
    await op.setVisitorId('chosen-while-out');
    await h.restart();
    final restarted = await start();
    expect(restarted.getVisitorId(), 'chosen-while-out');
    await restarted.optInTracking();
    expect(restarted.getVisitorId(), 'chosen-while-out');
  });

  test(
      'never replays automatic events left in the outbox by a failed '
      'opt-out', () async {
    h.appState.currentState = OursAppState.paused;
    final op = h.create();
    await op.init(
      token,
      storage: storage,
      visitorId: 'before-opt-out',
      trackAutomaticEvents: true,
    );
    // The queue refuses the automatic events, so they wait in the outbox.
    storage.fails = (key) => key.endsWith('_QUEUE');
    h.appState.emit(OursAppState.resumed);
    await facadeSettle();
    expect(stored(), contains(r'$mobile_app_open'));

    storage.fails = (key) => key.endsWith('_MOBILE_SESSION_V1');
    await expectLater(
      op.optOutTracking(),
      throwsA(isA<OursPrivacyException>()),
    );
    await expectLater(op.optInTracking(), throwsA(isA<OursPrivacyException>()));
    expect(op.hasOptedOutTracking(), isTrue);

    storage.fails = (_) => false;
    await op.optInTracking();
    await op.flush();
    expect(sent(), contains(r'$opt_in'));
    expect(sent(), contains(r'$mobile_first_open'));
    expect(sent(), isNot(contains('before-opt-out')));
  });
}
