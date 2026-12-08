# Architecture and SDK verification

## Architecture overview

```text
Cordova / OutSystems JavaScript
  window.Lytics (www/Lytics.js)
        | cordova.exec(service: LyticsPlugin, action, JSON arguments)
        v
Cordova native bridge
  Android: LyticsPlugin.kt       iOS: LyticsPlugin.swift
        |                             |
        v                             v
Lytics Android SDK             Lytics iOS SDK
  identity / queue / profile     identity / queue / profile
        |                             |
        +---------- Lytics API --------+
```

- **JavaScript layer:** exports the public API as `window.Lytics`; adapts Cordova's success/error callbacks to Promises and performs no tracking itself.
- **Cordova bridge:** routes each named action to the platform implementation. Native validation errors are returned as rejected Promises.
- **Android integration:** the Kotlin plugin translates JSON to the SDK's `LyticsEvent`, `LyticsIdentityEvent`, and `LyticsConsentEvent`; it initializes with `Lytics.init`, uses `Lytics.getProfile` in an IO coroutine, and translates SDK user data back to JSON.
- **iOS integration:** the Swift plugin invokes the verified `Lytics.shared` methods. Swift Package Manager resolves the official SDK and `AnyCodable`; asynchronous profile retrieval uses the SDK's async `getProfile`.
- **OutSystems integration:** the plugin is installed as a Cordova dependency. A Client Action JavaScript node calls the same `window.Lytics` Promises; no OutSystems runtime or server component is included.

## SDK verification

The method names below were checked against the official mobile SDK documentation and the pinned SDK source tags: Android `0.0.1-alpha.1`, iOS `0.0.1`. They are the corresponding native calls made by this bridge.

Some option names in the rolling documentation do not match the pinned Android source model. The bridge follows the tagged configuration types: `autoTrackActivityScreens`, `autoTrackFragmentScreens`, `autoTrackAppOpens`, and `maxUploadRetryAttempts`. It does not invent the docs-only `trackScreenViews`, `trackPushNotifications`, `trackDeepLinks`, or `maxRetryCount` configuration fields. Likewise, iOS uses the tagged `maxUploadRetryAttempts` configuration member.

| Feature | Android SDK method | iOS SDK method | Documentation/source |
| --- | --- | --- | --- |
| Initialization and configuration | `Lytics.init(context, LyticsConfiguration(...))` | `Lytics.shared.start(apiToken:configure:)` | [Android guide](https://www.contentstack.com/docs/lytics/sdk-for-android), [iOS guide](https://www.contentstack.com/docs/lytics/sdk-for-ios), [Android `LyticsConfiguration`](https://github.com/lytics/android-sdk/blob/0.0.1-alpha.1/lytics-sdk/src/main/java/com/lytics/android/LyticsConfiguration.kt), [iOS `LyticsConfiguration`](https://github.com/lytics/ios-sdk/blob/0.0.1/Sources/Lytics/LyticsConfiguration.swift) |
| User identification | `Lytics.identify(LyticsIdentityEvent(...))` | `Lytics.shared.identify(...)` | [Android `Lytics.kt`](https://github.com/lytics/android-sdk/blob/0.0.1-alpha.1/lytics-sdk/src/main/java/com/lytics/android/Lytics.kt), [iOS `Lytics.swift`](https://github.com/lytics/ios-sdk/blob/0.0.1/Sources/Lytics/Lytics.swift) |
| Anonymous identity | SDK-generated `_uid` in `Lytics.currentUser` | SDK-generated `_uid` in `Lytics.shared.user` | [Android guide](https://www.contentstack.com/docs/lytics/sdk-for-android), [iOS guide](https://www.contentstack.com/docs/lytics/sdk-for-ios) |
| Event tracking | `Lytics.track(LyticsEvent(...))` | `Lytics.shared.track(name:properties:)` | [Android guide](https://www.contentstack.com/docs/lytics/sdk-for-android), [iOS guide](https://www.contentstack.com/docs/lytics/sdk-for-ios) |
| Screen tracking | `Lytics.screen(LyticsEvent(...))` | `Lytics.shared.screen(name:properties:)` | [Android guide](https://www.contentstack.com/docs/lytics/sdk-for-android), [iOS guide](https://www.contentstack.com/docs/lytics/sdk-for-ios) |
| Consent event | `Lytics.consent(LyticsConsentEvent(...))` | `Lytics.shared.consent(...)` | [Android guide](https://www.contentstack.com/docs/lytics/sdk-for-android), [iOS guide](https://www.contentstack.com/docs/lytics/sdk-for-ios) |
| Opt in / opt out | `Lytics.optIn()` / `Lytics.optOut()` | `Lytics.shared.optIn()` / `Lytics.shared.optOut()` | [Android guide](https://www.contentstack.com/docs/lytics/sdk-for-android), [iOS guide](https://www.contentstack.com/docs/lytics/sdk-for-ios) |
| Queue flush | `Lytics.dispatch()` | `Lytics.shared.dispatch()` | [Android `Lytics.kt`](https://github.com/lytics/android-sdk/blob/0.0.1-alpha.1/lytics-sdk/src/main/java/com/lytics/android/Lytics.kt), [iOS `Lytics.swift`](https://github.com/lytics/ios-sdk/blob/0.0.1/Sources/Lytics/Lytics.swift) |
| Reset | `Lytics.reset()` | `Lytics.shared.reset()` | [Android `Lytics.kt`](https://github.com/lytics/android-sdk/blob/0.0.1-alpha.1/lytics-sdk/src/main/java/com/lytics/android/Lytics.kt), [iOS `Lytics.swift`](https://github.com/lytics/ios-sdk/blob/0.0.1/Sources/Lytics/Lytics.swift) |
| Current local user | `Lytics.currentUser` | `Lytics.shared.user` (async) | [Android `Lytics.kt`](https://github.com/lytics/android-sdk/blob/0.0.1-alpha.1/lytics-sdk/src/main/java/com/lytics/android/Lytics.kt), [iOS `LyticsUser.swift`](https://github.com/lytics/ios-sdk/blob/0.0.1/Sources/Lytics/LyticsUser.swift) |
| Remote profile retrieval | `Lytics.getProfile()` (suspending) | `Lytics.shared.getProfile()` (async throws) | [Android `Lytics.kt`](https://github.com/lytics/android-sdk/blob/0.0.1-alpha.1/lytics-sdk/src/main/java/com/lytics/android/Lytics.kt), [iOS `Lytics.swift`](https://github.com/lytics/ios-sdk/blob/0.0.1/Sources/Lytics/Lytics.swift) |

## Initialization options

`initialize(options)` is idempotent. The native SDKs are process-wide singletons that cannot be reconfigured once started, so a repeated call (for example, after the WebView reloads) still validates `options` and then resolves without applying them; the configuration from the first successful call remains in effect until the app process restarts.

Shared options supported on both platforms:

| Option | Type | SDK mapping |
| --- | --- | --- |
| `apiKey` | non-empty string, required | Android `apiKey`; iOS `apiToken` |
| `defaultStream` | string | platform default stream |
| `primaryIdentityKey` | string | profile lookup and `getCurrentIdentifier()` key |
| `anonymousIdentityKey` | string | stored anonymous identifier key |
| `defaultTable` | string | profile lookup table |
| `requireConsent` | boolean | require explicit opt-in before event delivery |
| `uploadInterval` | number, seconds | Android milliseconds; iOS seconds |
| `maxQueueSize` | non-negative integer | event queue threshold |
| `maxLoadRetryAttempts` | non-negative integer | profile retrieval retries |
| `maxUploadRetryAttempts` | non-negative integer | event upload retries |
| `sessionDuration` | number, seconds | Android milliseconds; iOS seconds |
| `enableSandbox` | boolean | Android `sandboxMode`; iOS `enableSandbox` |
| `logLevel` | `error`, `info`, `debug`, or `none` | shared values supported by both SDKs |
| `collectionEndpoint` | absolute HTTPS URL | collection endpoint |
| `entityEndpoint` | absolute HTTPS URL | profile/entity endpoint |

Platform-specific settings use nested objects. Android accepts `android.autoTrackActivityScreens`, `android.autoTrackFragmentScreens`, `android.autoTrackAppOpens`, and `android.networkRequestTimeout` (milliseconds). iOS accepts `ios.trackApplicationLifecycleEvents`. Unknown options are rejected rather than ignored. Defaults for unspecified values are the documented native defaults, except the bridge uses `error` logging on Android to match iOS.

## Capability matrix

| Capability | Bridge support | Detail |
| --- | --- | --- |
| SDK initialization | Yes | Explicit `initialize(options)` |
| User identification | Yes | `identify(identity)` |
| Anonymous user tracking | Yes | Native SDK creates and persists its anonymous identifier |
| Event tracking | Yes | `trackEvent(name, properties)` |
| Screen tracking | Yes | Manual `trackScreen`; Android optionally supports activity/fragment auto-tracking |
| Consent management | Yes | `setConsent(input)` emits the SDK consent event |
| Opt-in / opt-out | Yes | `optIn()` and `optOut()`; `setConsent` updates state when `consent.consented` is boolean |
| Event queue flushing | Yes | `flush()` asks the SDK to dispatch; it cannot await server delivery |
| Session management | Partial | Native SDK session duration/lifecycle support is configurable; the bridge does not expose session identifiers or direct session controls |
| Deep links | No bridge method | iOS has native URL/user-activity event APIs, but Cordova link delegation is app-owned. No confirmed direct Android API is exposed by the pinned SDK docs/source. |
| Push notifications | No | The bridge does not manage notification registration, tokens, or open callbacks; no such feature is part of the confirmed cross-platform API. |
| Sandbox mode | Yes | `enableSandbox` maps to the native SDK's sandbox option |
| Logging | Yes | `logLevel` maps to SDK logging configuration |
| Profile retrieval | Yes | `getProfile()` loads the configured entity table using the current primary identity |
| Audience membership retrieval | No | Neither the verified SDK API surface nor the linked mobile docs document an audience-membership query. Profile retrieval is not treated as audience membership. |

## Operational semantics and known limitations

- The native tracking SDK methods enqueue work asynchronously. A resolved JavaScript Promise indicates that the bridge invoked the SDK; it does not certify network transmission or ingestion.
- `flush()` is fire-and-forget in both native SDKs. The Promise cannot report remote upload success.
- A `flush()` issued immediately after tracking can race the SDK's own asynchronous queue insertion; it is not a barrier guaranteeing that the just-submitted event was included.
- `setConsent` expects `{ consent: { ... } }`. When `consent.consented` is `true`, it opts in before emitting the consent event. When `false`, it emits the event before opting out. If native `requireConsent` is enabled while already opted out, the native SDK may drop the refusal event under its own consent gate.
- `getCurrentIdentifier()` returns the local string identifier under `primaryIdentityKey`. Profile retrieval requires that key to be present as a string; using the default `_uid` depends on the backend's profile lookup configuration.
- Android's `getProfile()` implementation can return the local user unchanged on a non-success HTTP response, as defined upstream. iOS throws on profile loading failures.
- `reset()` opts out and clears stored identity/profile state according to the native SDK. SDK initialization is a singleton and reset does not stop or reconfigure it.
- The pinned Android dependency is an alpha tag. The official SDK docs show dependency placeholders instead of a fixed supported release. Verify vendor support and test the exact resolved binary before production deployment.

## Sources

- [Lytics mobile SDK overview](https://www.contentstack.com/docs/lytics/sdks-mobile)
- [Lytics Android documentation](https://www.contentstack.com/docs/lytics/sdk-for-android)
- [Lytics iOS documentation](https://www.contentstack.com/docs/lytics/sdk-for-ios)
- [Official Android SDK repository](https://github.com/lytics/android-sdk)
- [Official iOS SDK repository](https://github.com/lytics/ios-sdk)
- [Cordova iOS Swift Package Manager guide](https://cordova.apache.org/docs/en/latest/guide/platforms/ios/plugin.html#supporting-swift-package-manager-spm)
