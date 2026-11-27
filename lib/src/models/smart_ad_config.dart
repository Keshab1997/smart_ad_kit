import 'package:flutter/foundation.dart';

import 'ad_unit_ids.dart';

/// Configuration for [SmartAdController].
@immutable
class SmartAdConfig {
  const SmartAdConfig({
    this.unitIds = const AdUnitIds.googleTest(),
    this.forceTestAds = false,
    this.allowLiveAdsInDebug = false,
    this.adsEnabled = true,
    this.adFree = false,
    this.minInterstitialInterval = const Duration(seconds: 90),
    this.actionsBetweenInterstitials = 3,
    this.maxInterstitialsPerSession = 6,
    this.newUserGracePeriod = const Duration(minutes: 10),
    this.minAppOpenInterval = const Duration(hours: 4),
    this.requestConsentOnInit = true,
    this.preloadInterstitial = true,
    this.preloadRewarded = true,
    this.preloadAppOpen = false,
    this.testDeviceIds = const <String>[],
    this.storagePrefix = 'smart_ad_kit',
  })  : assert(actionsBetweenInterstitials >= 1,
            'actionsBetweenInterstitials must be >= 1'),
        assert(maxInterstitialsPerSession >= 0,
            'maxInterstitialsPerSession must be >= 0');

  /// Production (or test) AdMob unit IDs.
  final AdUnitIds unitIds;

  /// Forces official Google test unit IDs even in release builds.
  final bool forceTestAds;

  /// By default (`false`), debug/profile builds ALWAYS use Google test unit IDs
  /// to protect your AdMob account from accidental invalid traffic.
  final bool allowLiveAdsInDebug;

  /// Global remote kill-switch (can be toggled live via `app_pulse_kit`).
  final bool adsEnabled;

  /// Set `true` for Pro / VIP / ad-free users.
  final bool adFree;

  /// Minimum cooldown between two interstitial impressions.
  final Duration minInterstitialInterval;

  /// Show an interstitial only on every N-th eligible action.
  final int actionsBetweenInterstitials;

  /// Maximum interstitial ads per app session (`0` disables interstitials).
  final int maxInterstitialsPerSession;

  /// Suppress interstitial and app-open ads for newly installed users during
  /// this initial onboarding grace period.
  final Duration newUserGracePeriod;

  /// Minimum cooldown between App Open ads.
  final Duration minAppOpenInterval;

  /// Runs Google UMP consent update (GDPR) non-blockingly during `init()`.
  final bool requestConsentOnInit;

  /// Automatically preloads an interstitial after `init()` and after dismissal.
  final bool preloadInterstitial;

  /// Automatically preloads a rewarded ad after `init()` and after dismissal.
  final bool preloadRewarded;

  /// Automatically preloads an App Open ad after `init()` and after dismissal.
  final bool preloadAppOpen;

  /// Optional AdMob test device IDs registered on `RequestConfiguration`.
  final List<String> testDeviceIds;

  /// Prefix used for `SharedPreferences` keys.
  final String storagePrefix;

  /// Effective decision on whether test unit IDs should be used right now.
  bool get shouldUseTestAds =>
      forceTestAds || (!allowLiveAdsInDebug && !kReleaseMode);
}
