# cordova-plugin-lytics

Apache Cordova bridge for the native Lytics (Contentstack CDP) SDKs on Android and iOS. The plugin is intended for Cordova and OutSystems mobile applications and exposes Promise-based JavaScript methods.

## Requirements and verified SDK pins

| Platform | Pinned SDK | Native requirements |
| --- | --- | --- |
| Android | `com.github.lytics:android-sdk:0.0.1-alpha.1` from JitPack | Cordova Android 13+ |
| iOS | `LyticsSDK` 0.0.1 from CocoaPods on Cordova iOS 7.1; Swift package 0.0.1 on Cordova iOS 8+ | iOS 14+ |

These are the newest version tags found in the official SDK repositories during implementation. The Android tag is explicitly an alpha, and the public documentation does not specify a current fixed release number. Confirm the Android SDK version with Lytics before releasing an application. The plugin pins verified tags instead of tracking a moving branch or an unverified JitPack version.

Cordova iOS 7.1 uses the published `LyticsSDK` 0.0.1 CocoaPods spec. Cordova iOS 8+ uses the official Swift package instead; the CocoaPods entry is marked `nospm` so it is skipped where Cordova supports Swift Package Manager.

## Install

```sh
cordova plugin add https://github.com/stevendecock/cordova-plugin-lytics.git#1.0.0-beta.1
```

The plugin is not published to npm; install it from a release tag. See [Releases](https://github.com/stevendecock/cordova-plugin-lytics/releases) for available versions.

The application must use Cordova Android 13+ and Cordova iOS 7.1+ and set its iOS deployment target to 14.0 or later. Android internet and network-state permissions and the JitPack repository are added by the plugin.

## JavaScript API

The plugin adds `window.Lytics`. Every method returns a Promise.

```javascript
await Lytics.initialize({
    apiKey: window.LYTICS_API_KEY,
    defaultStream: 'mobile_app',
    primaryIdentityKey: '_uid',
    anonymousIdentityKey: '_uid',
    defaultTable: 'user',
    requireConsent: true,
    uploadInterval: 10,
    maxQueueSize: 10,
    sessionDuration: 1200,
    enableSandbox: false,
    logLevel: 'error',
    android: {
        autoTrackActivityScreens: false,
        autoTrackFragmentScreens: false,
        autoTrackAppOpens: false
    },
    ios: {
        trackApplicationLifecycleEvents: false
    }
});

await Lytics.identify({
    identifiers: { email: 'person@example.com' },
    attributes: { first_name: 'Person' },
    name: 'login'
});
await Lytics.trackEvent('purchase', { amount: 19.99 });
await Lytics.trackScreen('home', { section: 'dashboard' });
await Lytics.setConsent({
    name: 'privacy-preference',
    consent: { documents: ['privacy-notice-v1'], consented: true }
});
await Lytics.flush();
```

See [API reference and limitations](docs/architecture.md), the [OutSystems guide](docs/outsystems.md), and the platform build guides ([Android](docs/android-build.md), [iOS](docs/ios-build.md)).

### Promise behavior

Promises reject invalid input, calls made before initialization, SDK profile errors, and native bridge errors. For event and consent methods, resolution means the native SDK accepted the operation; it does not mean an upload completed or the server accepted the event. `flush()` asks the SDK to dispatch its queue and resolves when that request has been issued because both SDKs expose fire-and-forget dispatch methods. A flush immediately after tracking can race the SDK's asynchronous queue insertion and is not a barrier guaranteeing delivery of those latest events.

### API data shapes

- `identify(identity)` requires `identity.identifiers` and optionally accepts `attributes`, `stream`, `name`, and `shouldSend`.
- `setConsent(input)` requires `input.consent`; optional fields are `identifiers`, `attributes`, `stream`, `name`, and `shouldSend`. If `consent.consented` is a boolean, it also sets the SDK opt-in state.
- `getCurrentIdentifier()` returns the string under the configured `primaryIdentityKey` (default `_uid`). It does not retrieve a server-side ID.
- `getProfile()` requests the configured profile table using the current primary identity. The SDK's profile API requires that identity to be present.
- `reset()` clears SDK-stored user data and opts out. It does not stop the SDK; the original configuration stays in effect.

### Repeated initialization

`initialize()` can safely be called more than once, such as on every app start or after a WebView reload. If the SDK is already running, the call validates the options and resolves, but the new options are ignored because the native SDKs cannot be reconfigured until the app process restarts.

## Security and privacy

Obtain user consent in the application before enabling collection when required by applicable policy. Do not commit the API token to source control; inject it through the app's configuration. Profile data and identifiers can contain personal data and should be handled accordingly.

## Validation

This repository contains the plugin source and project manifests but not an Xcode or Android project. Validate integration with the build commands and device checks in the platform documentation. CI should exercise Cordova plugin installation and a native build on macOS and an Android build environment.

## License

MIT. The native Lytics SDKs are distributed under their own licenses; see their upstream repositories.
