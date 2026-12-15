using UnityEngine;

namespace RoasSensor
{
    /// <summary>
    /// Per-project configuration, read once at <see cref="Roas.AutoInitialize"/> time.
    ///
    /// ROASSensor's own docs are explicit that iOS and Android are separate app records with
    /// separate public keys and separate signing secrets — even for "the same app" — because
    /// they are two different store listings. This asset therefore carries one pair per
    /// platform rather than one shared pair, so a build never accidentally signs an Android
    /// beacon with the iOS secret or vice versa.
    ///
    /// Create via the Unity menu: ROASSensor → Create Settings Asset (writes to
    /// <c>Assets/Resources/RoasSettings.asset</c> so <see cref="Resources.Load"/> can find it
    /// without any manual wiring in a scene).
    /// </summary>
    [CreateAssetMenu(fileName = "RoasSettings", menuName = "ROASSensor/Settings", order = 1)]
    public sealed class RoasSettings : ScriptableObject
    {
        public const string ResourcePath = "RoasSettings";
        internal const string DefaultBaseUrl = Internal.RoasHosts.Default;

        [Header("Android")]
        [Tooltip("Setup -> your Android app -> Public key")]
        public string androidPublicKey;

        [Tooltip("Setup -> your Android app -> Beacon signing (optional). Do NOT commit a " +
                 "real secret into source control -- inject it at build time instead.")]
        public string androidAppSecret;

        [Tooltip("Optional. The Facebook app id of the Meta app that runs this game's install ads " +
                 "(the app whose Install Referrer Decryption Key you saved in ROASSensor, under " +
                 "Attribution). With it the first launch also reads Meta's own install referrer, " +
                 "which sees installs after an ad was only viewed or tapped in an earlier session. " +
                 "Needs the <queries> entries from the package README in the game's Android manifest. " +
                 "Digits only. Leave blank to read Google Play's referrer alone.")]
        public string androidMetaAppId;

        [Header("iOS")]
        [Tooltip("Setup -> your iOS app -> Public key")]
        public string iosPublicKey;

        [Tooltip("Setup -> your iOS app -> Beacon signing (optional). Do NOT commit a " +
                 "real secret into source control -- inject it at build time instead.")]
        public string iosAppSecret;

        [Tooltip("iOS 15+: report every purchase and renewal to ROAS Sensor automatically, however " +
                 "it was made (Unity IAP, RevenueCat, StoreKit), so each sale is tied to this install. " +
                 "Needs the App Store In-App Purchase key selected on the app's Revenue tab. Never " +
                 "finishes a transaction.")]
        public bool iosObservePurchases;

        [Header("Options")]
        [Tooltip("Call Roas.Initialize automatically on game start, as early as possible -- " +
                 "the Unity equivalent of calling Roas.initialize() from Application.onCreate. " +
                 "Turn this off to call Roas.Initialize(...) yourself.")]
        public bool autoInitialize = true;


        [Tooltip("Override the collector host. Leave blank for production.")]
        public string baseUrl = DefaultBaseUrl;

        [Tooltip("Your own user id, if already known at launch. Usually left blank and set " +
                 "later via Roas.Identify(customerUserId: ...).")]
        public string customerUserId;

        [Tooltip("Present the App Tracking Transparency prompt automatically on first " +
                 "launch (iOS only). Turn this off to call Roas.RequestTrackingAuthorization() " +
                 "yourself at a better moment -- e.g. after onboarding, per Apple's guidance.")]
        public bool requestTrackingAuthorizationOnLaunch = true;

        [Tooltip("Console verbosity. Debug is useful while integrating; leave at Error for a release build.")]
        public RoasLogLevel logLevel = RoasLogLevel.Error;

        internal string PublicKeyForCurrentPlatform()
        {
#if UNITY_ANDROID
            return androidPublicKey;
#elif UNITY_IOS
            return iosPublicKey;
#else
            return androidPublicKey; // editor/desktop testing default
#endif
        }

        // Android only: iOS has no equivalent of Meta's install-referrer provider.
        internal string MetaAppIdForCurrentPlatform()
        {
#if UNITY_ANDROID
            return androidMetaAppId;
#else
            return null;
#endif
        }

        internal string AppSecretForCurrentPlatform()
        {
#if UNITY_ANDROID
            return androidAppSecret;
#elif UNITY_IOS
            return iosAppSecret;
#else
            return androidAppSecret;
#endif
        }

        // Blank, or the dead default an asset saved before 0.1.8 still holds, both mean
        // production (see RoasHosts).
        internal string ResolvedBaseUrl() => Internal.RoasHosts.Normalize(baseUrl);

#if UNITY_EDITOR
        // Show the host the SDK will actually use: an asset saved before 0.1.8 holds the dead
        // default, so the inspector would keep displaying it. A host the developer chose is
        // left alone.
        private void OnValidate()
        {
            if (Internal.RoasHosts.IsDead(baseUrl)) baseUrl = DefaultBaseUrl;
        }
#endif
    }
}
