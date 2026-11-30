// Visitor IDs longer than 400 characters are ignored with a warning, whether
// they come from setVisitorId, the visitorId init option, or an
// ours_visitor_id deep link parameter.
import 'package:flutter_test/flutter_test.dart';
import 'package:ours_privacy/ours_privacy.dart';

import 'helpers/facade_harness.dart';

const _token = 'visitor-length-token';
final _tooLong = 'v' * 401;
final _longest = 'v' * 400;

void main() {
  late FacadeHarness h;

  setUp(() {
    h = FacadeHarness();
    h.respond = facadeIndexedSuccess;
  });

  tearDown(() => h.dispose());

  List<String> warnings() => [
        for (final line in h.logs)
          if (line.startsWith('warning: ') && line.contains('400')) line,
      ];

  test('PC-14 setVisitorId ignores a visitor ID over 400 characters', () async {
    final op = h.create();
    await op.init(_token, storage: InMemoryStorage());
    final generated = op.getVisitorId();

    await op.setVisitorId(_tooLong);
    await op.track('after_set');
    await op.flush();

    expect(op.getVisitorId(), generated);
    expect(h.sentEvents.single['visitor_id'], generated);
    expect(h.bodies.single['is_manually_set_id'], isFalse);
    expect(warnings(), hasLength(1));
  });

  test('PC-14 setVisitorId accepts a visitor ID of exactly 400 characters',
      () async {
    final op = h.create();
    await op.init(_token, storage: InMemoryStorage());

    await op.setVisitorId(_longest);
    await op.track('after_set');
    await op.flush();

    expect(op.getVisitorId(), _longest);
    expect(h.sentEvents.single['visitor_id'], _longest);
    expect(h.bodies.single['is_manually_set_id'], isTrue);
    expect(warnings(), isEmpty);
  });

  test(
      'PC-14 the visitorId init option ignores a visitor ID over 400 '
      'characters', () async {
    final op = h.create();
    await op.init(_token, storage: InMemoryStorage(), visitorId: _tooLong);
    await op.track('after_init');
    await op.flush();

    expect(op.getVisitorId(), matches(facadeUuidV4));
    expect(h.sentEvents.single['visitor_id'], op.getVisitorId());
    expect(h.bodies.single['is_manually_set_id'], isFalse);
    expect(warnings(), hasLength(1));
  });

  test(
      'PC-14 a deep link ours_visitor_id over 400 characters is ignored, '
      'and the deep link is still tracked', () async {
    final op = h.create();
    await op.init(_token, storage: InMemoryStorage());
    final generated = op.getVisitorId();

    await op.trackDeepLink(
      'myapp://open?ours_visitor_id=$_tooLong&utm_source=email',
    );
    await op.flush();

    expect(op.getVisitorId(), generated);
    final item = h.sentEvents.single;
    expect(item['event'], r'$deep_link_opened');
    expect(item['visitor_id'], generated);
    expect(defaultPropsOf(item)['utm_source'], 'email');
    expect(h.bodies.single['is_manually_set_id'], isFalse);
    expect(warnings(), hasLength(1));
  });
}
