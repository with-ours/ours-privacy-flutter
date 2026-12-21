// Debug logs end up in device consoles, crash reports and support tickets, so
// they must never carry event data, identifiers, URLs, tokens or raw errors.
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ours_privacy/ours_privacy.dart';

import 'helpers/facade_harness.dart';

const _token = 'secret-token';
const _secrets = [
  'secret',
  'patient',
  'example.com',
  'before-link',
  'after-link',
];

class _FailableStorage extends FacadeStorage {
  bool Function(String key) fails = (_) => false;

  @override
  Future<void> setItem(String key, String value) {
    if (fails(key)) throw StateError('secret failure for $key');
    return super.setItem(key, value);
  }
}

void main() {
  late FacadeHarness h;
  late _FailableStorage storage;

  setUp(() {
    h = FacadeHarness();
    h.respond = facadeIndexedSuccess;
    storage = _FailableStorage();
  });

  tearDown(() => h.dispose());

  String logs() => h.logs.join('\n');

  void expectNoSecrets() {
    for (final secret in _secrets) {
      expect(logs(), isNot(contains(secret)));
    }
  }

  Future<OursPrivacy> start() async {
    final op = h.create();
    await op.init(
      _token,
      storage: storage,
      visitorId: 'before-link',
      serverURL: 'https://example.com/collect',
    );
    op.setLoggingEnabled(true);
    h.suspendPeriodicNetworkFlush(_token);
    return op;
  }

  test('logs an event from track to upload without its data', () async {
    final op = await start();
    await op.track(
      'secret-event',
      {'diagnosis': 'secret-diagnosis'},
      {'email': 'patient@secret.test'},
    );
    await op.identify({'externalId': 'patient-7'});
    await op.trackDeepLink(
      'https://example.com/?ours_visitor_id=after-link&q=secret',
    );
    await op.flush();

    expect(h.requests, isNotEmpty);
    expect(logs(), contains('Tracking an event'));
    expect(logs(), contains('Event added to queue'));
    expect(logs(), contains('batch sent successfully'));
    expectNoSecrets();
  });

  test('logs why an upload failed without the raw error', () async {
    final op = await start();
    h.respond = (_) =>
        throw http.ClientException('cannot reach https://example.com/secret');
    await op.track('secret-event');
    final flushed = op.flush();
    await h.clock.advance(200000);
    await flushed;

    expect(logs(), contains('API request failed: '));
    expectNoSecrets();
  });

  test('logs the HTTP status of a failed upload', () async {
    final op = await start();
    await op.track('secret-event');
    h.respond = (_) async => http.Response('', 400);
    storage.fails = (key) => key.endsWith('_QUEUE');
    await op.flush();
    expect(logs(), contains('Failed to save rejected batch removal: '));

    storage.fails = (_) => false;
    h.respond = (_) async => http.Response('', 503);
    final flushed = op.flush();
    await h.clock.advance(200000);
    await flushed;
    expect(logs(), contains('HTTP 503'));
    expectNoSecrets();
  });

  test('logs a failed call without the raw storage error', () async {
    final op = await start();
    storage.fails = (key) => key.endsWith('_QUEUE');
    await op.track('secret-event');

    expect(logs(), contains('SDK call failed: OursPrivacyException'));
    expectNoSecrets();
  });
}
