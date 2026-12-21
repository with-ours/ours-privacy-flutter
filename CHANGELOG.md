# Changelog

## 1.1.4

- `optOutTracking()` now replaces the visitor ID, so events after a later opt-in are not joined to the visitor who opted out. An app that is already opted out gets a new visitor ID on its first launch after the update.
- Opting out now always discards queued events, even when device storage fails.
- Debug logs no longer contain event names, properties, visitor IDs, tokens, or URLs.

## 1.1.3

- A request that gets no complete response within 30 seconds is now stopped and retried, so a hung connection no longer blocks later events.
- Events are never re-sent over plain HTTP when a server redirects an HTTPS request to an HTTP address.
- Storage failures are now logged when logging is enabled.

## 1.1.2

- The package now ships the standard Apache 2.0 licence text, with attribution moved to a `NOTICE` file, so pub.dev recognizes the licence. No change to the SDK.

## 1.1.1

- Tightens the continuous integration workflow. No change to the SDK.

## 1.1.0

- A visitor ID longer than 400 characters is ignored with a warning instead of being sent.
- Trailing slashes are removed from `serverURL`, and an empty `serverURL` is ignored, so requests no longer go to a `//` path.

## 1.0.1

- A visitor ID set with `setVisitorId()`, the `visitorId` option, a deep link, or `reset()` stays marked as manually set after the app restarts.

## 1.0.0

- Initial release of the Ours Privacy Flutter SDK for iOS and Android apps, written in Dart with no native setup. Requires Flutter 3.13+ (Dart 3.1+).
- Track events, identify users, and manage default event, user custom, and consent properties; events are batched, persisted across restarts, and sent every 10 seconds or on `flush()`.
- Opt in to canonical `$mobile_*` lifecycle events (first open, app open, session start/end, engagement, app update) with `trackAutomaticEvents: true`; call `trackScreen()` from a `NavigatorObserver` for screen views. Invalid screen labels are ignored with a warning.
- Consent controls: `optOutTrackingByDefault`, `optInTracking()`, and `optOutTracking()`, which discards unsent events and cancels uploads in progress.
- Web-to-app identity and attribution with `trackDeepLink()`, `setVisitorId()`, and `getVisitorId()`: `ours_visitor_id`, UTM parameters, and ad click IDs are read from links without sending the raw URL.
- No IDFA or advertising identifiers; no AppTrackingTransparency prompt is needed.
- Storage failures surface as `OursPrivacyException`. For tests, pass `storage: InMemoryStorage()` and `httpClient:` to `init()`, and call `close()` to stop the SDK's timers and lifecycle listener.
