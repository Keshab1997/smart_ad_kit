import 'package:flutter/foundation.dart';

/// Supported AdMob formats managed by `smart_ad_kit`.
enum SmartAdFormat {
  banner,
  interstitial,
  rewarded,
  appOpen,
}

/// Platform-aware AdMob unit IDs with automatic Google test ID fallback in
/// debug/profile builds so you never accidentally serve production ads during
/// development or QA.
@immutable
class AdUnitIds {
  const AdUnitIds({
    this.androidBanner,
    this.iosBanner,
    this.androidInterstitial,
    this.iosInterstitial,
    this.androidRewarded,
    this.iosRewarded,
    this.androidAppOpen,
    this.iosAppOpen,
  });

  /// Official Google AdMob test ad unit IDs for Android & iOS.
  ///
  /// Source: https://developers.google.com/admob/android/test-ads
  const AdUnitIds.googleTest()
      : androidBanner = googleTestAndroidBanner,
        iosBanner = googleTestIosBanner,
        androidInterstitial = googleTestAndroidInterstitial,
        iosInterstitial = googleTestIosInterstitial,
        androidRewarded = googleTestAndroidRewarded,
        iosRewarded = googleTestIosRewarded,
        androidAppOpen = googleTestAndroidAppOpen,
        iosAppOpen = googleTestIosAppOpen;

  static const String googleTestAndroidBanner =
      'ca-app-pub-3940256099942544/6300978111';
  static const String googleTestIosBanner =
      'ca-app-pub-3940256099942544/2934735716';
  static const String googleTestAndroidInterstitial =
      'ca-app-pub-3940256099942544/1033173712';
  static const String googleTestIosInterstitial =
      'ca-app-pub-3940256099942544/4411468910';
  static const String googleTestAndroidRewarded =
      'ca-app-pub-3940256099942544/5224354917';
  static const String googleTestIosRewarded =
      'ca-app-pub-3940256099942544/1712485313';
  static const String googleTestAndroidAppOpen =
      'ca-app-pub-3940256099942544/9257395921';
  static const String googleTestIosAppOpen =
      'ca-app-pub-3940256099942544/5575463023';

  final String? androidBanner;
  final String? iosBanner;
  final String? androidInterstitial;
  final String? iosInterstitial;
  final String? androidRewarded;
  final String? iosRewarded;
  final String? androidAppOpen;
  final String? iosAppOpen;

  /// Resolves the unit ID for [format] on [platform].
  ///
  /// When [useTestIds] is `true`, always returns Google's official test ID for
  /// that format/platform (even if a production ID was configured).
  String? resolve(
    SmartAdFormat format, {
    required TargetPlatform platform,
    required bool useTestIds,
  }) {
    if (platform != TargetPlatform.android && platform != TargetPlatform.iOS) {
      return null;
    }
    final isAndroid = platform == TargetPlatform.android;
    if (useTestIds) {
      return switch (format) {
        SmartAdFormat.banner =>
          isAndroid ? googleTestAndroidBanner : googleTestIosBanner,
        SmartAdFormat.interstitial =>
          isAndroid ? googleTestAndroidInterstitial : googleTestIosInterstitial,
        SmartAdFormat.rewarded =>
          isAndroid ? googleTestAndroidRewarded : googleTestIosRewarded,
        SmartAdFormat.appOpen =>
          isAndroid ? googleTestAndroidAppOpen : googleTestIosAppOpen,
      };
    }

    final raw = switch (format) {
      SmartAdFormat.banner => isAndroid ? androidBanner : iosBanner,
      SmartAdFormat.interstitial =>
        isAndroid ? androidInterstitial : iosInterstitial,
      SmartAdFormat.rewarded => isAndroid ? androidRewarded : iosRewarded,
      SmartAdFormat.appOpen => isAndroid ? androidAppOpen : iosAppOpen,
    };
    if (raw == null || raw.trim().isEmpty) return null;
    return raw.trim();
  }
}
