# Android build and testing

## Requirements

- Cordova Android 13 or later.
- Android SDK and Gradle versions supported by the selected Cordova Android platform.
- Kotlin enabled through the `GradlePluginKotlinEnabled` preference, which the plugin sets. Cordova Android 13/14 then apply the platform's Kotlin Gradle plugin; Android Gradle Plugin 9 toolchains (such as MABS 13) compile Kotlin natively and ignore the preference. The bridge compiles with Kotlin 1.9.24 and 2.2.20.
- The official Lytics Android SDK tag `0.0.1-alpha.1`, resolved from `https://jitpack.io`.

The native SDK documentation states Android 8+ support; Cordova Android's own minimum API level may be higher and is authoritative for the generated application.

## Build

From a Cordova app with the plugin installed:

```sh
cordova platform add android
cordova prepare android
cordova build android
```

Check that the generated manifest contains `INTERNET` and `ACCESS_NETWORK_STATE`, and that Gradle resolves `com.github.lytics:android-sdk:0.0.1-alpha.1` from JitPack. The plugin's Gradle reference only adds the JitPack repository; Kotlin compilation is provided by the Cordova platform.

## Runtime verification

1. Provide the Lytics API token through the app's secure configuration and call `Lytics.initialize`.
2. Check that the native Lytics SDK initializes; invalid configuration is returned as a rejected Promise.
3. Call `identify`, `trackEvent`, and `trackScreen`; confirm them in SDK debug output or the configured Lytics stream.
4. Exercise `setConsent` with both boolean values and verify no events are sent after opt-out.
5. Call `getCurrentIdentifier`, `getProfile`, `flush`, and `reset` on a test device.
6. Test offline queuing, reconnect, process restart, and reset behavior against the pinned SDK.

`flush()` only initiates SDK dispatch. Use the SDK logs or Lytics ingestion tools to verify delivery.
