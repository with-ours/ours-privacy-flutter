// Storage failures log under the token that owns the key, like the other
// SDKs' debug logs, so setLoggingEnabled(true) shows them.
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:ours_privacy/src/config.dart';
import 'package:ours_privacy/src/storage.dart';
import 'package:ours_privacy/src/testing.dart';

class _FailingStorage implements OursPrivacyStorage {
  @override
  Future<String?> getItem(String key) => Future.error(StateError('disk'));
  @override
  Future<void> setItem(String key, String value) =>
      Future.error(StateError('disk'));
  @override
  Future<void> removeItem(String key) => Future.error(StateError('disk'));
}

void main() {
  const token = 'storage-log-token';
  const key = 'OURSPRIVACY_${token}_DEVICE_ID';
  late List<String> printed;
  final originalDebugPrint = debugPrint;

  setUp(() {
    resetOursPrivacyForTesting();
    printed = [];
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) printed.add(message);
    };
  });

  tearDown(() {
    debugPrint = originalDebugPrint;
    resetOursPrivacyForTesting();
  });

  final calls = <String, Future<void> Function(StorageAdapter)>{
    'getItem': (adapter) => adapter.getItem(key),
    'setItem': (adapter) => adapter.setItem(key, 'x'),
    'removeItem': (adapter) => adapter.removeItem(key),
  };

  for (final entry in calls.entries) {
    test('logs a failed ${entry.key} for the token that owns the key',
        () async {
      OursPrivacyConfig.instance.setLoggingEnabled(token, true);
      await entry.value(StorageAdapter(_FailingStorage()));
      expect(printed, [contains('storage')]);
    });
  }

  test('stays quiet when that token has logging off', () async {
    await StorageAdapter(_FailingStorage()).getItem(key);
    expect(printed, isEmpty);
  });
}
