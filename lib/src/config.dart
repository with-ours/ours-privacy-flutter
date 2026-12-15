// Port of javascript/oursprivacy-config.js. Process-wide, keyed by token.
import 'constants.dart';

/// Payload delivered to `onIngestRejected` after a durable mobile ingest
/// rejection.
class OursPrivacyIngestRejection {
  const OursPrivacyIngestRejection(
      {required this.distinctId, required this.code});

  final String distinctId;
  final String code;

  @override
  String toString() =>
      'OursPrivacyIngestRejection(distinctId: $distinctId, code: $code)';
}

typedef OursPrivacyIngestRejectedCallback = void Function(
    OursPrivacyIngestRejection rejection);

class _TokenConfig {
  bool loggingEnabled = false;
  String? serverURL;
  int? batchSize;
  Duration? flushInterval;
  bool isManuallySetId = false;
  OursPrivacyIngestRejectedCallback? onIngestRejected;
}

/// [serverURL] without trailing slashes, so `${serverURL}/ingest` never has
/// a double slash.
String normalizeServerURL(String serverURL) =>
    serverURL.replaceFirst(_trailingSlashes, '');

final RegExp _trailingSlashes = RegExp(r'/+$');

class OursPrivacyConfig {
  OursPrivacyConfig._();

  static final OursPrivacyConfig instance = OursPrivacyConfig._();

  final Map<String, _TokenConfig> _config = {};

  _TokenConfig _for(String token) =>
      _config.putIfAbsent(token, _TokenConfig.new);

  /// Storage keys are `OURSPRIVACY_<token>_...`; returns the configured
  /// token that owns [key], so storage errors log under that token's setting.
  String? getTokenForStorageKey(String key) {
    String? owner;
    for (final token in _config.keys) {
      if (key.startsWith('OURSPRIVACY_${token}_') &&
          (owner == null || token.length > owner.length)) {
        owner = token;
      }
    }
    return owner;
  }

  bool getLoggingEnabled(String token) =>
      _config[token]?.loggingEnabled ?? false;
  void setLoggingEnabled(String token, bool enabled) =>
      _for(token).loggingEnabled = enabled;

  String getServerURL(String token) =>
      _config[token]?.serverURL ?? defaultServerURL;

  /// Stores [serverURL] without trailing slashes. Returns false, keeping the
  /// current URL, when nothing is left.
  bool setServerURL(String token, String serverURL) {
    final normalized = normalizeServerURL(serverURL);
    if (normalized.isEmpty) return false;
    _for(token).serverURL = normalized;
    return true;
  }

  int getFlushBatchSize(String token) =>
      _config[token]?.batchSize ?? defaultBatchSize;

  /// Clamps to 1..[maxBatchSize] (iOS behavior; React Native documents it).
  void setFlushBatchSize(String token, int batchSize) =>
      _for(token).batchSize = batchSize.clamp(1, maxBatchSize);

  Duration getFlushInterval(String token) =>
      _config[token]?.flushInterval ?? defaultFlushInterval;
  void setFlushInterval(String token, Duration interval) =>
      _for(token).flushInterval = interval;

  bool getIsManuallySetId(String token) =>
      _config[token]?.isManuallySetId ?? false;
  void setIsManuallySetId(String token, bool value) =>
      _for(token).isManuallySetId = value;

  OursPrivacyIngestRejectedCallback? getOnIngestRejected(String token) =>
      _config[token]?.onIngestRejected;
  void setOnIngestRejected(
          String token, OursPrivacyIngestRejectedCallback? callback) =>
      _for(token).onIngestRejected = callback;

  /// Test hook: forget all per-token configuration.
  void resetForTesting() => _config.clear();
}
