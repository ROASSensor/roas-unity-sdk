# Changelog

## 0.1.12

- **Automatic purchase reporting on iOS.** `Roas.Initialize(..., observePurchases: true)` (or the
  `RoasSettings` asset's new **iOS Observe Purchases** box) watches the App Store with StoreKit 2 on
  iOS 15+ and calls `VerifyPurchase(transactionId:)` for each new purchase and renewal, however it was
  made: Unity IAP, RevenueCat or StoreKit. It follows the native iOS SDK's rules (verified
  transactions only, none from before it was turned on, none revoked, one report per transaction,
  never `finish()`). New file `Runtime/Plugins/iOS/RoasPurchaseObserver.swift`; the iOS post-process
  now sets `SWIFT_VERSION` on UnityFramework when the project has none. Off by default. Not yet run
  on a device.

## 0.1.11

- **Uninstall measurement.** `Roas.RegisterPushToken(token)` sends the device's push token (the FCM
  registration token on Android, the APNs device token as hex text on iOS) so uninstalls can be estimated.
  Call it after `Initialize` and again whenever the token changes. A Firebase token on iOS is not sent.
  New EditMode tests for the token formatting; not yet exercised on a device.
- **Beacons name the SDK.** Every beacon now carries `sdk_name: "unity"` beside `sdk_version`. Unity is
  versioned apart from the native SDKs and its numbers collide with theirs, so without it the app's SDK
  page called a current Unity build (0.1.10) "older" than the native Android SDK (0.1.12). No API change.

## 0.1.10

- **Google ad consent (Android).** `Roas.SetGoogleConsent(adUserData, adPersonalization)` relays the two
  Google consent-mode answers from your consent banner, persisted and held until `Initialize` if called
  first, and every beacon carries them once set. Needed for people in the EU, the EEA and the UK when you
  measure Google App campaigns; mirrors the native Android SDK's `setGoogleConsent` (0.1.11). A no-op on
  iOS. On Android, `VerifyPurchase` now also carries the advertising id, as the native SDK does.
  Checked on an Android emulator against the collector: both flags arrive on the first beacon, and a
  refusal arrives as `false`, not as an absent key. **Not yet exercised: the advertising id on a verified
  purchase** (it needs a device with Play Services and a real purchase).
- New EditMode tests: `RoasGoogleConsentTests`.

## 0.1.9

- **Meta's own install referrer (Android, optional).** `Roas.Initialize(..., metaAppId: ...)` (or
  the settings asset's *Android Meta App Id*) makes the first launch also read Meta's referrer from
  the Facebook / Instagram / Facebook Lite app and send it beside Google Play's, so an install after
  an ad was only viewed, or tapped in an earlier session, is no longer credited to nothing. Mirrors
  the native Android SDK's 0.1.12 `MetaInstallReferrerReader`. The game's manifest needs three
  `<queries>` entries (README). Verified on Unity 2022.3.50f1: the 40 EditMode tests pass, an IL2CPP
  Android build compiles, and on an x86-64 emulator against a stand-in for the Facebook app the
  full read credited a click, a view and Google Play's query-string shape correctly and dropped a
  stale click, an empty answer and a missing app. **Not yet seen: what Meta's real app returns.**
- **Fixed every beacon reporting `sdk_version` 0.1.5.** The constant was not bumped with 0.1.6 to
  0.1.8, so the collector and the Testing stream saw the wrong build.
- New EditMode tests: `RoasMetaReferrerTests`.

## 0.1.8

- **Fixed every game that kept the default collector host sending nothing.** The default
  was `https://api.roassensor.com`, which has never had DNS, so every beacon failed with a
  network error and retried forever. The default is now `https://core.roassensor.com`. Because
  `baseUrl` is serialized, an existing `RoasSettings.asset` still holds the old string, so the
  runtime maps it (and a blank field) to the real host, the inspector rewrites it the next time
  the asset is loaded in the editor, and beacons a device queued against the dead host are sent
  to the current one instead of waiting forever. A host you chose yourself is left alone.
  `Roas.Initialize(..., baseUrl: ...)` applies the same rule.
- **Fixed `Roas.Track()` losing an event over one bad property.** A `NaN` or infinity was
  written as the bare word `NaN`, which is not JSON, so the server refused the whole event.
  Properties are now cleaned the way the Android and iOS SDKs clean them: NaN, infinity and
  null are dropped, `DateTime` / `DateTimeOffset` become ISO-8601 UTC, a `Uri` and unknown
  types become strings, and nested dictionaries and lists are cleaned recursively. Every other
  beacon body writes NaN as `null` as a backstop.
- New EditMode tests: `RoasHostsTests`, `RoasJsonTests`.

## 0.1.7

- **Fixed iOS batchmode builds requiring manual Xcode steps after every export.**
  `RoasIOSPostProcessBuild` ran at `callbackOrder 0`, but `com.unity.purchasing`'s
  own post-process runs at a higher order and rewrites the `.pbxproj`, discarding the
  AdSupport / AppTrackingTransparency / AdServices / StoreKit framework additions.
  Bumped to `callbackOrder 100` so the package post-process always runs last.
- **Fixed every iOS batchmode build failing to sign on a free Personal Team account.**
  `com.unity.purchasing` adds the In-App Purchase capability to every target's
  `systemCapabilities` block automatically. A Personal Team cannot create a provisioning
  profile that includes IAP, so Xcode refused to build until the capability was removed by
  hand. `RoasIOSPostProcessBuild` now strips all `com.apple.InAppPurchase` entries from
  the `.pbxproj` in the same pass as the framework additions, since this SDK verifies
  receipts server-side and never needs the StoreKit entitlement.
- `RoasTestProjectIOSPostProcess` (TestProject-only) bumped to `callbackOrder 101`
  to maintain its ordering after the package post-process.

## 0.1.6

### TestProject (not part of the published package)

- **Added an on-device purchase test button.** The previous `[ContextMenu]`
  methods on `RoasSmokeTest` / `RoasPurchaseTest` only work in the Unity Editor
  Inspector; they are silently absent on a real device build. Added a UI Canvas +
  Button to `unity roas test.unity` wired to `RoasSmokeTest.TestVerifyPurchaseAndroid`,
  so `Roas.VerifyPurchase()` can now be triggered by a tap on the device rather
  than requiring the Editor.
- **Purchase path verified on a real Android device (Xiaomi, Android 15).** Tapping
  the button reaches `POST /api/tracking/mobile/purchase` with the correct signed
  payload; the collector responds 422 (no Play service account on the test site),
  which is the designed response. The full client-to-server chain — HMAC-signed
  beacon, transport, collector parse — is confirmed working. The only remaining
  step for a real money booking is adding a Play service account to the site.


## 0.1.5

- **Fixed iOS purchase attribution: the visitor id was generated lowercase.**
  `RoasStorage.VisitorId` used `Guid.NewGuid().ToString("N")`, which .NET renders
  in *lowercase* hex, so the vid was `"rs" + 32 lowercase`. The rest of the system
  uses `"rs" + 32 UPPERCASE` (the native iOS SDK's `UUID().uuidString` is uppercase,
  and the collector reconstructs the vid from StoreKit's returned `appAccountToken`
  with `.upper()`). The consequence was iOS-only and silent: an install stored a
  lowercase vid, but the verified purchase came back reconstructed as uppercase, so
  the sale matched no install and booked as organic — real revenue that never
  attributed to the campaign that earned it, under-reporting iOS ROAS. Fixed by
  generating the vid uppercase (`.ToUpperInvariant()`). Android was unaffected
  (Play's `obfuscatedAccountId` round-trips the exact string with no case change).
  Found by a cross-check against the collector's `appAccountToken` reconstruction
  before live Unity testing, not by this repo's own (Editor-only) pass.
- **Fixed every beacon reporting `sdk_version: "0.1.0"`.** The constant in
  `RoasDeviceInfo` was never bumped past the first release, so every touchpoint
  from 0.1.1-0.1.4 misreported its build in the collector and the Testing stream.
  Set to the real version, with a comment that it must track `package.json` (Unity
  has no runtime read of the manifest outside the Editor).

## 0.1.4

- **Fixed a crash on every Android launch** (found and fixed by a customer integrating
  this SDK into a production game, not by this repo's own testing). The 0.1.2 fix for
  the main-thread-blocking issue below moved `AdvertisingId()`/`AppSetId()` onto a
  `Task.Run` background thread — but a `.NET` ThreadPool thread is not attached to the
  JVM, and any `AndroidJavaObject` call from an unattached thread aborts the process
  (`SIGABRT`), which no C# `try`/`catch` can intercept. Fixed by wrapping the JNI work
  in each background task with `AndroidJNI.AttachCurrentThread()` /
  `DetachCurrentThread()`, the standard Unity pattern for calling into Android from a
  thread Unity didn't create. This repo's own device testing (Mono scripting backend)
  never hit this; it's unclear whether that's luck, a Mono-vs-IL2CPP difference, or
  device-specific — the fix is correct regardless of why our own pass missed it.
- **Fixed `Roas.Initialize`/`Identify`/`ReportFirstOpen` sending `external_id: ""`**
  (same report): a `RoasSettings` asset serializes an *unset* string field as `""`,
  never `null`, so `customerUserId != null` was true even for a blank field — sending
  an empty `external_id` the collector rejects with HTTP 400 on every launch after the
  first. Fixed by checking `!string.IsNullOrEmpty(customerUserId)` in all three places
  instead.

## 0.1.3

- **Fixed a real delivery-ordering bug** in `RoasTransport`: `Send()` enqueues a beacon
  unconditionally and then calls `Flush()`, but `Flush()` is a no-op while a previous flush
  is already running (`if (_flushing) return;`), and that earlier flush only ever processes
  the queue snapshot it took when it started. Confirmed on a real iOS device: a deep link's
  beacon, enqueued while the ordinary session-resume `identify()` calls were already
  mid-flush, sat in the persisted queue for an entire extra app background/foreground cycle
  before anything unrelated happened to call `Send()`/`Flush()` again and finally pushed it
  out. `FlushCoroutine` now loops until a pass neither delivers anything nor finds the queue
  empty, instead of a single pass, so nothing enqueued mid-flush is left stranded.
- Real OS-level deep link delivery (a genuine tap on a registered URL scheme, not a direct
  `HandleDeepLink()` call) is now verified end-to-end on both Android and iOS, confirmed by
  reading the resulting `TouchPoint` rows from the backend, not just a device log line. This
  had never actually been exercised before: every previous device build this project did
  packaged the wrong (blank, auto-generated) scene -- see the TestProject-only
  `RoasBuildScript` fix below -- so `RoasSmokeTest`'s code, deep-link handling included, was
  never running on-device at all until now, on either platform.

### TestProject (not part of the published package)

- Fixed `RoasBuildScript.ScenePath` pointing at a path that never existed
  (`Assets/Scenes/SmokeTest.unity`); `EnsureScene()` silently auto-created a blank scene
  there on every build, so every Android and iOS device build this project ever made
  packaged that blank scene instead of the real one with `SmokeTest` (`RoasSmokeTest` +
  `RoasPurchaseTest`) attached. Found by noticing `RoasSmokeTest`'s own baseline log line
  had never once appeared in any on-device log this project produced, despite working
  correctly every time in Editor Play Mode (which uses whatever scene is actually open,
  bypassing this constant entirely).

## 0.1.2

- **Fixed a real production-safety bug**: Android's `RoasAndroidBridge.AdvertisingId()` and
  `AppSetId()` were being called synchronously on Unity's main thread during `Initialize()`
  and `Identify()`. Both make a blocking Binder IPC call to Play Services — `AppSetId()`
  specifically has its own 5-second internal timeout — so on a slow device this risked a
  startup hitch or, in the worst case, brushing against Android's ANR threshold. The native
  Kotlin SDK has always backgrounded this for exactly this reason; the Unity port never got
  that treatment until now. Fixed by adding a thread-safe main-thread dispatcher
  (`RoasRuntime.RunOnMainThread`) and running both native reads on a background
  `System.Threading.Tasks.Task` before hopping back to the main thread to build and send the
  beacon (PlayerPrefs/UnityWebRequest/StartCoroutine all require the main thread, so only the
  blocking native calls themselves move off it). Found by direct code review when asked
  point-blank whether the SDK was safe to integrate into a real production game — not found
  by testing, since neither device used in this session's verification pass was slow enough
  to make the hitch obvious.
- iOS's equivalent native reads (IDFA/IDFV/Apple Search Ads token) were left as-is: they are
  documented as fast, local, non-network calls with no comparable blocking risk, unlike
  Android's App Set Id.

## 0.1.1

- Fixed `RoasDeviceIntegrity` referencing the nonexistent `RuntimePlatform.IPhoneSimulator`
  (CS0117) — Unity has no separate enum value for the Simulator; folded into a
  `SystemInfo.deviceModel` heuristic instead. Found via a real device build.
- Fixed `RoasBuildScript`'s output path resolving one directory too high
  (`Path.Combine` double-applying `..`).
- Build-verified on iOS: `RoasNative.mm` and the framework auto-linking postprocess step both
  compile and link successfully in a real Xcode project exported from Unity.
- Build-verified on Android: `RoasAndroidBridge.cs` (previously compiled on no target at all)
  compiles cleanly and produces a working `.aab` via `RoasBuildScript.BuildAndroid()`.
- Runtime-verified against a real backend on a real Android device: install/session/identify/
  track/deep-link all confirmed correct by reading actual DB rows; real GAID and App Set Id
  hashes confirmed landing correctly via Play Services reflection. Install Referrer correctly
  reports unavailable on a sideloaded build (expected -- no Play Store install to source it from).
- Fixed `RoasSensorDependencies.xml` containing illegal `--` sequences inside its XML comment,
  which silently broke EDM4U's parser (no build-time error, just missing dependencies at
  runtime) -- found by decompiling a built APK's dex and finding none of the expected classes.
- Fixed EDM4U's Android Resolver aborting entirely with `DirectoryNotFoundException` when
  `Assets/Plugins/Android` didn't already exist; that folder is now pre-created.
- Worked around EDM4U's "Resolve" menu reliably enabling Gradle templates but not reliably
  patching `**DEPS**` with dependency coordinates across repeated attempts -- `RoasBuildScript`
  now patches it directly as a safety net.
- Fixed a missing iOS app icon causing a hard build failure on newer Xcode (26+); the build
  script now generates a placeholder icon automatically.
- Runtime-verified on real iOS hardware: install/session/deferred-link/identify all confirmed
  delivered; real IDFV, real Apple Search Ads status, and real IDFA (hashed) all confirmed
  landing correctly, with the identity graph correctly merging all three into one identity.

## 0.1.0

Initial release. Unity port of the ROASSensor Android/iOS SDK contract:

- Install reporting, session tracking (30-min idle + local-midnight, on-device sequencing,
  foreground-time accumulation), identity binding, PII hashing (email/phone, byte-parity with
  the backend and every other SDK), funnel events, fast purchase verification, deep-link
  forwarding.
- HMAC-SHA256 beacon signing with server-clock-offset self-correction.
- Offline-durable delivery queue (`PlayerPrefs`-backed).
- Android: advertising id (GAID), App Set Id, Play Install Referrer, root/emulator signals.
- iOS: IDFA, IDFV, App Tracking Transparency, Apple Search Ads token, SKAdNetwork /
  AdAttributionKit conversion values, jailbreak signals.
- Editor tooling: settings asset creation, automatic Xcode framework linking, EDM4U Android
  dependency resolution.

Not yet ported: Vivo/Huawei/Xiaomi/Samsung OEM install-referrer fallbacks.
