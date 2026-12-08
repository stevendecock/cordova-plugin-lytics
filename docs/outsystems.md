# OutSystems 11 integration

This plugin is a standard Cordova plugin; targeting OutSystems 11 (O11) instead of OutSystems Developer Cloud (ODC) does not change its JavaScript API or native bridge. For O11, the selected Mobile Apps Build Service (MABS) version determines the Cordova, Gradle, and iOS dependency toolchains.

## Installation

1. Add the plugin to the O11 mobile app's (or Forge component's) Extensibility Configurations, pinned to a release tag:

   ```json
   {
       "plugin": {
           "url": "https://github.com/stevendecock/cordova-plugin-lytics.git#1.0.0-beta.1"
       }
   }
   ```

   Always reference a tag rather than a branch so that MABS builds are reproducible.
2. Select MABS 12.1 (the current supported release; Cordova Android 14.0 and Cordova iOS 7.1 with CocoaPods) or MABS 13.0 (in beta since December 2, 2026; Cordova Android 15.1 and Cordova iOS 8.2 with Swift Package Manager). Both support O11.
3. The plugin enables Kotlin through the `GradlePluginKotlinEnabled` preference, the same mechanism used by OutSystems-supported Kotlin plugins. MABS 12.1 compiles it with Kotlin 1.9.24; MABS 13 ignores the preference and uses the built-in Kotlin support of Android Gradle Plugin 9.
4. The Lytics iOS SDK requires iOS 14 or later. MABS 13 apps have a higher minimum iOS version (iOS 16), which takes precedence.
5. Rebuild the native app after adding or changing the plugin. A browser preview does not load native Cordova plugins.

The Android SDK dependency is an alpha-tagged JitPack artifact; iOS uses the verified `0.0.1` SDK release through CocoaPods or SPM depending on Cordova iOS version. Confirm the Android SDK version with Lytics before production rollout.

## JavaScript node example

In a Client Action, add a JavaScript node after the app has loaded its Cordova plugins. The API key should come from a protected app configuration value rather than source code.

```javascript
await window.Lytics.initialize({
    apiKey: $parameters.LyticsApiKey,
    defaultStream: 'mobile_app',
    requireConsent: true,
    primaryIdentityKey: '_uid',
    defaultTable: 'user',
    enableSandbox: false,
    logLevel: 'error'
});
```

The JavaScript node supports `await`. To track user-provided data after a consent decision:

```javascript
await window.Lytics.setConsent({
    name: 'privacy-preference',
    consent: {
        documents: [$parameters.PrivacyDocumentId],
        consented: $parameters.TrackingAllowed
    }
});

if ($parameters.TrackingAllowed) {
    await window.Lytics.trackEvent('content_viewed', {
        content_id: $parameters.ContentId
    });
}
```

Use the OutSystems JavaScript node's **Arguments** and **Output** mappings to pass values into and out of JavaScript. Do not rely on `window.Lytics` in server-side actions or web preview.

## Recommended Forge actions

For applications that need reusable actions, package a small wrapper module with these Client Actions:

- **Initialize Lytics**: accept the protected API token and common SDK options; call `Lytics.initialize` during app startup. Repeated calls (for example, after an app update reloads the WebView) resolve without error and keep the configuration from the first call.
- **Identify User**: accept an identifier map and optional profile attributes; call `Lytics.identify` after login.
- **Track Event** and **Track Screen**: validate event/screen names and forward only approved properties.
- **Set Consent**, **Opt In**, and **Opt Out**: connect these actions directly to the application's consent UX.
- **Flush Events** and **Reset Lytics**: call at sign-out or test-reset boundaries where needed.
- **Get Lytics Profile** and **Get Current Identifier**: map returned JSON to a Structure only if the app needs strongly typed outputs.

Keep the wrapper thin: the native SDK owns identity persistence, event queues, session handling, and profile requests. Do not expose API tokens or personal identifiers in client logs.

## MABS considerations

- MABS 12.1 uses Cordova iOS 7.1 and installs the `LyticsSDK` CocoaPod. MABS 13 defaults to SPM: Cordova iOS 8.2 skips the `nospm` pod and links the plugin's `Package.swift`, whose package and product are named after the plugin id as Cordova requires. MABS 13 is in beta; use MABS 12.1 for production builds until 13 reaches general availability. [MABS versions and support status](https://success.outsystems.com/support/release_notes/mobile_apps_build_service_versions/) · [MABS 13 release notes](https://success.outsystems.com/support/release_notes/mobile_apps_build_service_versions/mabs_13_release_notes/)
- Pinning this plugin does not make the SDK version immutable in OutSystems' generated build unless the package files are included in the published plugin source. Keep `Package.swift` with the plugin and verify the resolved SDK version from the build logs.
- MABS controls the Android/Gradle toolchain. The plugin's Gradle reference only adds the JitPack repository; it does not add Gradle plugins or a `buildscript` classpath, so it does not conflict with the MABS-provided Kotlin setup.
- The plugin adds the Android network permissions. It does not request advertising tracking permission, register push notifications, or intercept deep links.
- The CocoaPods spec is used only with Cordova iOS versions before 8; Cordova iOS 8+ uses the pinned Swift package. If the O11 app's MABS extensibility settings force CocoaPods, verify that all included plugins support that package manager.
- Validate release and debug builds on both platforms; this repository cannot run Xcode or a MABS cloud build locally.
