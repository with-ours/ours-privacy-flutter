// serverURL trailing slashes are stripped, and an empty serverURL keeps the
// URL already in use, both for the init option and for setServerURL.
import 'package:flutter_test/flutter_test.dart';
import 'package:ours_privacy/ours_privacy.dart';

import 'helpers/facade_harness.dart';

const _token = 'server-url-token';

void main() {
  late FacadeHarness h;

  setUp(() {
    h = FacadeHarness();
    h.respond = facadeIndexedSuccess;
  });

  tearDown(() => h.dispose());

  Future<String> sentURL(OursPrivacy op) async {
    await op.track('server_url_check');
    await op.flush();
    return h.requests.last.url.toString();
  }

  test('PC-16 a trailing slash on the serverURL init option is stripped',
      () async {
    final op = h.create();
    await op.init(
      _token,
      storage: InMemoryStorage(),
      serverURL: 'https://x.test/',
    );

    expect(await sentURL(op), 'https://x.test/ingest');
  });

  test('PC-16 setServerURL strips every trailing slash', () async {
    final op = h.create();
    await op.init(_token, storage: InMemoryStorage());
    op.setServerURL('https://x.test/proxy//');

    expect(await sentURL(op), 'https://x.test/proxy/ingest');
  });

  test('PC-16 setServerURL with an empty URL keeps the previous URL', () async {
    final op = h.create();
    await op.init(
      _token,
      storage: InMemoryStorage(),
      serverURL: 'https://x.test',
    );
    op.setServerURL('');

    expect(await sentURL(op), 'https://x.test/ingest');
    expect(
      h.logs.where((line) => line.startsWith('warning: ')),
      hasLength(1),
    );
  });

  test('PC-16 a serverURL of only slashes is treated as empty', () async {
    final op = h.create();
    await op.init(
      _token,
      storage: InMemoryStorage(),
      serverURL: '/',
    );
    expect(await sentURL(op), 'https://cdn.oursprivacy.com/ingest');

    op.setServerURL('https://x.test');
    op.setServerURL('//');
    expect(await sentURL(op), 'https://x.test/ingest');
  });
}
