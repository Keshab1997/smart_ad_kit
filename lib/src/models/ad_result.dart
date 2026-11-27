import 'package:flutter/foundation.dart';

/// Outcome of calling `SmartAdController.recordActionAndMaybeShowInterstitial`.
enum InterstitialStatus {
  shown,
  skippedDisabled,
  skippedAdFree,
  skippedGracePeriod,
  skippedActionThreshold,
  skippedCooldown,
  skippedSessionCap,
  skippedNotReady,
  skippedUnsupportedPlatform,
}

/// Outcome of calling `SmartAdController.showRewarded` or
/// `SmartAdController.showRewardedWithPrompt`.
enum RewardedStatus {
  earned,
  dismissedWithoutReward,
  grantedBecauseAdFreeOrDisabled,
  notReady,
  cancelledByUser,
  unsupportedPlatform,
}

/// Outcome of a rewarded ad request.
@immutable
class RewardedResult {
  const RewardedResult({
    required this.status,
    this.rewardAmount = 0,
    this.rewardType = '',
  });

  final RewardedStatus status;
  final num rewardAmount;
  final String rewardType;

  /// `true` when the user earned the reward OR was automatically granted access
  /// because ads are remotely disabled / user is VIP (`adFree`).
  bool get granted =>
      status == RewardedStatus.earned ||
      status == RewardedStatus.grantedBecauseAdFreeOrDisabled;
}

/// High-level UMP / GDPR consent state.
enum AdConsentStatus {
  unknown,
  notRequired,
  obtained,
  skipped,
  error,
}

/// Live snapshot of `SmartAdController` state for debug sheets and logs.
@immutable
class AdDiagnosticsSnapshot {
  const AdDiagnosticsSnapshot({
    required this.initialized,
    required this.platformSupported,
    required this.adsEnabled,
    required this.adFree,
    required this.usingTestIds,
    required this.consentStatus,
    required this.interstitialReady,
    required this.rewardedReady,
    required this.appOpenReady,
    required this.interstitialsShownThisSession,
    required this.actionsSinceLastInterstitial,
    required this.inGracePeriod,
    required this.lastInterstitialAt,
    required this.lastAppOpenAt,
  });

  final bool initialized;
  final bool platformSupported;
  final bool adsEnabled;
  final bool adFree;
  final bool usingTestIds;
  final AdConsentStatus consentStatus;
  final bool interstitialReady;
  final bool rewardedReady;
  final bool appOpenReady;
  final int interstitialsShownThisSession;
  final int actionsSinceLastInterstitial;
  final bool inGracePeriod;
  final DateTime? lastInterstitialAt;
  final DateTime? lastAppOpenAt;

  bool get canServeAds => platformSupported && adsEnabled && !adFree;
}
