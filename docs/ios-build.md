# iOS build and testing

## Requirements

- Cordova iOS 7.1 or later.
- iOS deployment target 14.0 or later, matching the official Lytics package.
- Xcode and Swift toolchain supported by the selected Cordova iOS release.
- Official `LyticsSDK` CocoaPod version `0.0.1` for Cordova iOS 7.1, or the official `lytics/ios-sdk` Swift package pinned to `0.0.1` for Cordova iOS 8+.

The `LyticsSDK` 0.0.1 pod is published in the CocoaPods Specs repository and is installed for Cordova iOS versions before 8. The plugin's pod declaration uses `nospm="true"`, so Cordova iOS 8+ resolves the pinned Swift package instead. Cordova iOS 8 links each plugin package by its plugin id, so `Package.swift` names its package and library product `com.stevendecock.cordova.lytics`. Both paths use the same upstream SDK tag and require iOS 14+.

## Build

From a Cordova app with the plugin installed:

```sh
cordova platform add ios
cordova prepare ios
cordova build ios
```

Open the generated workspace/project on macOS if Xcode signing or device deployment is needed. For Cordova iOS 8+, confirm that Swift Package Manager resolves `Lytics` at exactly `0.0.1`. For Cordova iOS 7.1, confirm that CocoaPods resolves `LyticsSDK` at exactly `0.0.1`. In both cases, the deployment target must remain at least 14.0.

## Runtime verification

1. Inject the API token from app configuration and call `Lytics.initialize`.
2. Verify initialization, then identify a test user and send test event/screen events.
3. Test consent and opt-out, and confirm the native consent gate behaves as configured.
4. Call `getCurrentIdentifier` and `getProfile` with a known profile lookup configuration.
5. Test `flush` and `reset`; inspect the Lytics SDK logs and event stream.
6. Test a clean install, upgrade, offline event queue, and app restart.

The native SDK handles asynchronous profile retrieval. Tracking and queue dispatch methods do not provide remote delivery receipts to the JavaScript Promise.
