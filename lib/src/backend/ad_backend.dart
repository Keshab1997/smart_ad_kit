import 'package:flutter/material.dart';

import '../models/ad_result.dart';

/// Handle to a loaded banner ad that can be rendered inside [SmartBannerAd].
abstract class BannerAdHandle {
  double get width;
  double get height;
  Widget buildWidget(BuildContext context);
  void dispose();
}

/// Platform abstraction over Google Mobile Ads so [SmartAdController] and
/// [SmartBannerAd] remain 100% deterministic and testable on Linux/desktop/CI
/// without native Android/iOS channels.
abstract class AdBackend {
  bool get isPlatformSupported;
  TargetPlatform get platform;

  bool get isInterstitialReady;
  bool get isRewardedReady;
  bool get isAppOpenReady;

  Future<void> initialize({required List<String> testDeviceIds});
  Future<AdConsentStatus> requestConsent();

  Future<BannerAdHandle?> loadBanner({
    required String adUnitId,
    required int widthDp,
  });

  Future<bool> loadInterstitial({required String adUnitId});
  Future<bool> showInterstitial();

  Future<bool> loadRewarded({required String adUnitId});
  Future<RewardedResult> showRewarded();

  Future<bool> loadAppOpen({required String adUnitId});
  Future<bool> showAppOpen();

  void dispose();
}

/// Deterministic in-memory [AdBackend] for unit & widget tests (and preview
/// sandboxes where native AdMob channels are unavailable).
class FakeAdBackend implements AdBackend {
  FakeAdBackend({
    this.isPlatformSupported = true,
    this.platform = TargetPlatform.android,
    this.shouldLoadBanner = true,
    this.shouldLoadInterstitial = true,
    this.shouldLoadRewarded = true,
    this.shouldLoadAppOpen = true,
    this.shouldEarnReward = true,
    this.rewardAmount = 1,
    this.rewardType = 'coins',
    this.consentToReturn = AdConsentStatus.obtained,
  });

  @override
  bool isPlatformSupported;

  @override
  TargetPlatform platform;

  bool shouldLoadBanner;
  bool shouldLoadInterstitial;
  bool shouldLoadRewarded;
  bool shouldLoadAppOpen;
  bool shouldEarnReward;
  num rewardAmount;
  String rewardType;
  AdConsentStatus consentToReturn;

  int initializeCalls = 0;
  int consentCalls = 0;
  int bannerLoadCalls = 0;
  int interstitialLoadCalls = 0;
  int interstitialShowCalls = 0;
  int rewardedLoadCalls = 0;
  int rewardedShowCalls = 0;
  int appOpenLoadCalls = 0;
  int appOpenShowCalls = 0;
  int disposedBanners = 0;

  String? lastBannerUnitId;
  String? lastInterstitialUnitId;
  String? lastRewardedUnitId;
  String? lastAppOpenUnitId;

  bool _interstitialReady = false;
  bool _rewardedReady = false;
  bool _appOpenReady = false;

  @override
  bool get isInterstitialReady => _interstitialReady;

  @override
  bool get isRewardedReady => _rewardedReady;

  @override
  bool get isAppOpenReady => _appOpenReady;

  @override
  Future<void> initialize({required List<String> testDeviceIds}) async {
    initializeCalls++;
  }

  @override
  Future<AdConsentStatus> requestConsent() async {
    consentCalls++;
    return consentToReturn;
  }

  @override
  Future<BannerAdHandle?> loadBanner({
    required String adUnitId,
    required int widthDp,
  }) async {
    bannerLoadCalls++;
    lastBannerUnitId = adUnitId;
    if (!shouldLoadBanner) return null;
    return _FakeBannerHandle(
      width: widthDp > 0 ? widthDp.toDouble() : 320,
      height: 50,
      unitId: adUnitId,
      onDispose: () => disposedBanners++,
    );
  }

  @override
  Future<bool> loadInterstitial({required String adUnitId}) async {
    interstitialLoadCalls++;
    lastInterstitialUnitId = adUnitId;
    _interstitialReady = shouldLoadInterstitial;
    return _interstitialReady;
  }

  @override
  Future<bool> showInterstitial() async {
    if (!_interstitialReady) return false;
    _interstitialReady = false;
    interstitialShowCalls++;
    return true;
  }

  @override
  Future<bool> loadRewarded({required String adUnitId}) async {
    rewardedLoadCalls++;
    lastRewardedUnitId = adUnitId;
    _rewardedReady = shouldLoadRewarded;
    return _rewardedReady;
  }

  @override
  Future<RewardedResult> showRewarded() async {
    if (!_rewardedReady) {
      return const RewardedResult(status: RewardedStatus.notReady);
    }
    _rewardedReady = false;
    rewardedShowCalls++;
    if (shouldEarnReward) {
      return RewardedResult(
        status: RewardedStatus.earned,
        rewardAmount: rewardAmount,
        rewardType: rewardType,
      );
    }
    return const RewardedResult(
      status: RewardedStatus.dismissedWithoutReward,
    );
  }

  @override
  Future<bool> loadAppOpen({required String adUnitId}) async {
    appOpenLoadCalls++;
    lastAppOpenUnitId = adUnitId;
    _appOpenReady = shouldLoadAppOpen;
    return _appOpenReady;
  }

  @override
  Future<bool> showAppOpen() async {
    if (!_appOpenReady) return false;
    _appOpenReady = false;
    appOpenShowCalls++;
    return true;
  }

  @override
  void dispose() {
    _interstitialReady = false;
    _rewardedReady = false;
    _appOpenReady = false;
  }
}

class _FakeBannerHandle implements BannerAdHandle {
  _FakeBannerHandle({
    required this.width,
    required this.height,
    required this.unitId,
    required this.onDispose,
  });

  @override
  final double width;

  @override
  final double height;

  final String unitId;
  final VoidCallback onDispose;
  bool _disposed = false;

  @override
  Widget buildWidget(BuildContext context) {
    return Container(
      key: const Key('smart_ad_kit_fake_banner'),
      width: width,
      height: height,
      alignment: Alignment.center,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Text(
        'Test Banner ($unitId)',
        style: Theme.of(context).textTheme.labelSmall,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    onDispose();
  }
}
