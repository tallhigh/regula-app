/// Yasak SDK listesinin tek kaynağı: reklam, atıf, analitik, uzaktan hata
/// izleme, abonelik aracısı SDK'ları ve `google_fonts`.
///
/// `check_banned_packages.dart` bu listeyi okur. Kurallar için
/// `docs/dependencies.md` dosyasına bakın.
///
/// `com.google.android.datatransport` bilerek listede değildir: Play Billing
/// bu kütüphaneyi kendisi getirir. İzinlerini release manifest denetimi tutar.
///
/// `datatransport` üç `com.google.firebase:firebase-encoders*` parçası da
/// getirir. Bunlar yalnızca veri kodlar, ağ kodu içermez. Tam adlarıyla izinlidir
/// ([allowedMavenArtifacts]), `com.google.firebase` grubunun kalanı yasaktır.
library;

/// Dart paketleri (`pubspec.lock`), tam ad.
const bannedPubNames = <String>{
  'advertising_id',
  'amplitude_flutter',
  'analytics',
  'app_tracking_transparency',
  'applovin_max',
  'appodeal_flutter',
  'apphud',
  'braze_plugin',
  'cloud_firestore',
  'cloud_functions',
  'clevertap_plugin',
  'countly_flutter',
  'facebook_app_events',
  'flutter_branch_sdk',
  'flutter_uxcam',
  'flutter_smartlook',
  'clarity_flutter',
  'embrace',
  'glassfy_flutter',
  'google_fonts',
  'google_mobile_ads',
  'google_analytics',
  'iaphub_flutter',
  'instabug_flutter',
  'ironsource_mediation',
  'matomo_tracker',
  'moengage_flutter',
  'newrelic_mobile',
  'purchases_flutter',
  'purchases_ui_flutter',
  'qonversion_flutter',
  'raygun4flutter',
  'rollbar_flutter',
  'segment_analytics',
  'sentry',
  'singular_flutter_sdk',
  'superwallkit_flutter',
  'unity_ads_plugin',
};

/// Dart paket ailesi ön ekleri.
const bannedPubPrefixes = <String>[
  'adapty_',
  'adjust_',
  'amplitude_',
  'appsflyer_',
  'bugsnag_',
  'datadog_',
  'firebase_',
  'mixpanel_',
  'onesignal_',
  'posthog_',
  'sentry_',
];

/// CocoaPods adları (`Podfile.lock`), tam ad. Alt spec (`A/B`) köke indirilir.
const bannedPodNames = <String>{
  'Adjust',
  'Amplitude',
  'Analytics',
  'Branch',
  'BranchSDK',
  'BrazeKit',
  'Clarity',
  'Heap',
  'Instabug',
  'Mixpanel',
  'Mixpanel-swift',
  'PostHog',
  'Qonversion',
  'Segment',
  'Singular-SDK',
  'UXCam',
};

/// CocoaPods ad ön ekleri.
const bannedPodPrefixes = <String>[
  'Adapty',
  'AmplitudeSwift',
  'AppLovin',
  'AppsFlyer',
  'Apphud',
  'Appodeal',
  'Bugsnag',
  'CleverTap',
  'Countly',
  'Datadog',
  'Embrace',
  'FBAEM',
  'FBAudienceNetwork',
  'FBSDK',
  'Firebase',
  'Flurry',
  'Glassfy',
  'Google-Mobile-Ads',
  'GoogleAnalytics',
  'GoogleAppMeasurement',
  'GoogleDataTransport',
  'GoogleTagManager',
  'IronSource',
  'Kochava',
  'Leanplum',
  'MoEngage',
  'NewRelic',
  'OneSignal',
  'PurchasesHybridCommon',
  'RevenueCat',
  'Rollbar',
  'Sentry',
  'Smartlook',
  'SuperwallKit',
  'UnityAds',
];

/// Swift Package Manager depo adresi parçaları (`Package.resolved`).
const bannedSwiftLocations = <String>[
  'github.com/adaptyteam/',
  'github.com/adjust/',
  'github.com/amplitude/',
  'github.com/applovin/',
  'github.com/appsflyersdk/',
  'github.com/branchmetrics/',
  'github.com/bugsnag/',
  'github.com/countly/',
  'github.com/datadog/',
  'github.com/facebook/facebook-ios-sdk',
  'github.com/firebase/',
  'github.com/getsentry/',
  'github.com/google/googleappmeasurement',
  'github.com/google/googledatatransport',
  'github.com/googleads/',
  'github.com/instabug/',
  'github.com/microsoft/appcenter',
  'github.com/mixpanel/',
  'github.com/newrelic/',
  'github.com/onesignal/',
  'github.com/posthog/',
  'github.com/revenuecat/',
  'github.com/rollbar/',
  'github.com/segmentio/',
];

/// Maven grupları. Grubun kendisi ve alt grupları yasaktır.
const bannedMavenGroups = <String>[
  'ch.acra',
  'com.adjust',
  'com.amplitude',
  'com.android.installreferrer',
  'com.appodeal',
  'com.apphud',
  'com.applovin',
  'com.appsflyer',
  'com.braze',
  'com.bugsnag',
  'com.clevertap',
  'com.datadoghq',
  'com.facebook.android',
  'com.flurry',
  'com.glassfy',
  'com.google.android.ads',
  'com.google.firebase',
  'com.heapanalytics',
  'com.iaphub',
  'com.instabug',
  'com.ironsource',
  'com.kochava',
  'com.leanplum',
  'com.microsoft.appcenter',
  'com.microsoft.clarity',
  'com.mixpanel',
  'com.moengage',
  'com.newrelic',
  'com.onesignal',
  'com.posthog',
  'com.qonversion',
  'com.revenuecat',
  'com.rollbar',
  'com.segment',
  'com.singular',
  'com.smartlook',
  'com.superwall',
  'com.unity3d.ads',
  'com.uxcam',
  'io.adapty',
  'io.appmetrica',
  'io.branch',
  'io.embrace',
  'io.qonversion',
  'io.sentry',
  'ly.count',
];

/// Yasak gruplardan izinli `grup:artifact` adları. Tam ad, ön ek değil.
const allowedMavenArtifacts = <String>{
  'com.google.firebase:firebase-encoders',
  'com.google.firebase:firebase-encoders-json',
  'com.google.firebase:firebase-encoders-proto',
};

/// Grubu karışık olan Maven ailelerinde `grup:artifact` ön ekleri.
const bannedMavenArtifactPrefixes = <String>[
  'com.google.android.gms:play-services-ads',
  'com.google.android.gms:play-services-analytics',
  'com.google.android.gms:play-services-measurement',
  'com.google.android.gms:play-services-tagmanager',
];

bool isBannedPub(String name) =>
    bannedPubNames.contains(name) || bannedPubPrefixes.any(name.startsWith);

bool isBannedPod(String name) {
  final root = name.split('/').first;
  return bannedPodNames.contains(root) ||
      bannedPodPrefixes.any(root.startsWith);
}

bool isBannedSwiftLocation(String location) {
  final lower = location.toLowerCase().replaceAll(':', '/');
  return bannedSwiftLocations.any(lower.contains);
}

bool isBannedMaven(String coordinate) {
  if (allowedMavenArtifacts.contains(coordinate)) return false;
  final group = coordinate.split(':').first;
  return bannedMavenGroups.any((g) => group == g || group.startsWith('$g.')) ||
      bannedMavenArtifactPrefixes.any(coordinate.startsWith);
}
