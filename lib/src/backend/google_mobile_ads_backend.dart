import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../models/ad_result.dart';
import 'ad_backend.dart';

/// Production [AdBackend] powered by `google_mobile_ads`.
///
/// Automatically guards against unsupported platforms (Web, Linux, Windows,
/// macOS) so apps and desktop previews never crash on missing platform channels.
class GoogleMobileAdsBackend implements AdBackend {
  GoogleMobileAdsBackend({
    this.consentTimeout = const Duration(seconds: 6),
  });

  final Duration consentTimeout;

  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;
  AppOpenAd? _appOpenAd;
  bool _initialized = false;

  @override
  TargetPlatform get platform => defaultTargetPlatform;

  @override
  bool get isPlatformSupported =>
      !kIsWeb &&
      (platform == TargetPlatform.android || platform == TargetPlatform.iOS);

  @override
  bool get isInterstitialReady => _interstitialAd != null;

  @override
  bool get isRewardedReady => _rewardedAd != null;

  @override
  bool get isAppOpenReady => _appOpenAd != null;

  @override
  Future<void> initialize({required List<String> testDeviceIds}) async {
    if (!isPlatformSupported || _initialized) return;
    _initialized = true;
    await MobileAds.instance.initialize();
    if (testDeviceIds.isNotEmpty) {
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(testDeviceIds: testDeviceIds),
      );
    }
  }

  @override
  Future<AdConsentStatus> requestConsent() async {
    if (!isPlatformSupported) return AdConsentStatus.skipped;
    final completer = Completer<AdConsentStatus>();
    final params = ConsentRequestParameters();

    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        params,
        () {
          ConsentForm.loadAndShowConsentFormIfRequired((formError) async {
            if (completer.isCompleted) return;
            if (formError != null) {
              completer.complete(AdConsentStatus.error);
              return;
            }
            try {
              final status =
                  await ConsentInformation.instance.getConsentStatus();
              if (!completer.isCompleted) {
                completer.complete(
                  status == ConsentStatus.notRequired
                      ? AdConsentStatus.notRequired
                      : AdConsentStatus.obtained,
                );
              }
            } catch (_) {
              if (!completer.isCompleted) {
                completer.complete(AdConsentStatus.obtained);
              }
            }
          });
        },
        (error) {
          if (!completer.isCompleted) {
            completer.complete(AdConsentStatus.error);
          }
        },
      );

      return await completer.future.timeout(
        consentTimeout,
        onTimeout: () => AdConsentStatus.skipped,
      );
    } catch (_) {
      return AdConsentStatus.error;
    }
  }

  @override
  Future<BannerAdHandle?> loadBanner({
    required String adUnitId,
    required int widthDp,
  }) async {
    if (!isPlatformSupported) return null;

    AdSize size = AdSize.banner;
    if (widthDp > 0) {
      try {
        final adaptive =
            await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
          widthDp,
        );
        if (adaptive != null) {
          size = adaptive;
        }
      } catch (_) {
        size = AdSize.banner;
      }
    }

    final completer = Completer<BannerAdHandle?>();
    late final BannerAd banner;
    banner = BannerAd(
      adUnitId: adUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!completer.isCompleted) {
            completer.complete(_GoogleBannerHandle(ad as BannerAd));
          }
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (!completer.isCompleted) {
            completer.complete(null);
          }
        },
      ),
    );
    await banner.load();
    return completer.future;
  }

  @override
  Future<bool> loadInterstitial({required String adUnitId}) async {
    if (!isPlatformSupported) return false;
    if (_interstitialAd != null) return true;

    final completer = Completer<bool>();
    await InterstitialAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          if (!completer.isCompleted) completer.complete(true);
        },
        onAdFailedToLoad: (error) {
          _interstitialAd = null;
          if (!completer.isCompleted) completer.complete(false);
        },
      ),
    );
    return completer.future;
  }

  @override
  Future<bool> showInterstitial() async {
    final ad = _interstitialAd;
    if (ad == null) return false;
    _interstitialAd = null;

    final completer = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!completer.isCompleted) completer.complete(false);
      },
    );
    await ad.show();
    return completer.future;
  }

  @override
  Future<bool> loadRewarded({required String adUnitId}) async {
    if (!isPlatformSupported) return false;
    if (_rewardedAd != null) return true;

    final completer = Completer<bool>();
    await RewardedAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          if (!completer.isCompleted) completer.complete(true);
        },
        onAdFailedToLoad: (error) {
          _rewardedAd = null;
          if (!completer.isCompleted) completer.complete(false);
        },
      ),
    );
    return completer.future;
  }

  @override
  Future<RewardedResult> showRewarded() async {
    final ad = _rewardedAd;
    if (ad == null) {
      return const RewardedResult(status: RewardedStatus.notReady);
    }
    _rewardedAd = null;

    var earned = false;
    num amount = 0;
    var type = '';
    final completer = Completer<RewardedResult>();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!completer.isCompleted) {
          completer.complete(
            earned
                ? RewardedResult(
                    status: RewardedStatus.earned,
                    rewardAmount: amount,
                    rewardType: type,
                  )
                : const RewardedResult(
                    status: RewardedStatus.dismissedWithoutReward,
                  ),
          );
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!completer.isCompleted) {
          completer.complete(
            const RewardedResult(status: RewardedStatus.notReady),
          );
        }
      },
    );

    await ad.show(
      onUserEarnedReward: (ad, reward) {
        earned = true;
        amount = reward.amount;
        type = reward.type;
      },
    );
    return completer.future;
  }

  @override
  Future<bool> loadAppOpen({required String adUnitId}) async {
    if (!isPlatformSupported) return false;
    if (_appOpenAd != null) return true;

    final completer = Completer<bool>();
    await AppOpenAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpenAd = ad;
          if (!completer.isCompleted) completer.complete(true);
        },
        onAdFailedToLoad: (error) {
          _appOpenAd = null;
          if (!completer.isCompleted) completer.complete(false);
        },
      ),
    );
    return completer.future;
  }

  @override
  Future<bool> showAppOpen() async {
    final ad = _appOpenAd;
    if (ad == null) return false;
    _appOpenAd = null;

    final completer = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!completer.isCompleted) completer.complete(false);
      },
    );
    await ad.show();
    return completer.future;
  }

  @override
  void dispose() {
    _interstitialAd?.dispose();
    _interstitialAd = null;
    _rewardedAd?.dispose();
    _rewardedAd = null;
    _appOpenAd?.dispose();
    _appOpenAd = null;
  }
}

class _GoogleBannerHandle implements BannerAdHandle {
  _GoogleBannerHandle(this._ad);

  final BannerAd _ad;
  bool _disposed = false;

  @override
  double get width => _ad.size.width.toDouble();

  @override
  double get height => _ad.size.height.toDouble();

  @override
  Widget buildWidget(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: AdWidget(ad: _ad),
    );
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _ad.dispose();
  }
}
