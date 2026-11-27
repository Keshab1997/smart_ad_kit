import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backend/ad_backend.dart';
import 'backend/google_mobile_ads_backend.dart';
import 'models/ad_result.dart';
import 'models/ad_strings.dart';
import 'models/ad_unit_ids.dart';
import 'models/smart_ad_config.dart';

/// Central controller for AdMob monetization with:
/// - automatic Google test unit IDs in debug/profile builds,
/// - interstitial action counter, cooldown, session cap & new-user grace period,
/// - 1-line remote kill-switch (`setAdsEnabled`) & VIP/Pro mode (`setAdFree`),
/// - non-blocking UMP GDPR consent handling,
/// - automatic background preloading.
class SmartAdController extends ChangeNotifier {
  SmartAdController({
    SmartAdConfig config = const SmartAdConfig(),
    AdBackend? backend,
    DateTime Function()? clock,
  })  : config = config,
        _backend = backend ?? GoogleMobileAdsBackend(),
        _clock = clock ?? DateTime.now,
        _adsEnabled = config.adsEnabled,
        _adFree = config.adFree;

  final SmartAdConfig config;
  final AdBackend _backend;
  final DateTime Function() _clock;

  bool _initialized = false;
  bool _adsEnabled;
  bool _adFree;
  AdConsentStatus _consentStatus = AdConsentStatus.unknown;
  DateTime? _firstSeenAt;
  DateTime? _lastInterstitialAt;
  DateTime? _lastAppOpenAt;
  int _interstitialsShownThisSession = 0;
  int _actionsSinceLastInterstitial = 0;
  bool _loadingInterstitial = false;
  bool _loadingRewarded = false;
  bool _loadingAppOpen = false;
  bool _disposed = false;

  bool get isInitialized => _initialized;
  bool get isPlatformSupported => _backend.isPlatformSupported;
  bool get adsEnabled => _adsEnabled;
  bool get adFree => _adFree;
  bool get usingTestAds => config.shouldUseTestAds;
  bool get canServeAds => isPlatformSupported && _adsEnabled && !_adFree;
  AdConsentStatus get consentStatus => _consentStatus;
  bool get isInterstitialReady => _backend.isInterstitialReady;
  bool get isRewardedReady => _backend.isRewardedReady;
  bool get isAppOpenReady => _backend.isAppOpenReady;

  String get _firstSeenKey => '${config.storagePrefix}_first_seen_ms';
  String get _adFreeKey => '${config.storagePrefix}_ad_free';

  /// Initializes persistence, optional UMP consent, AdMob SDK, and preloads.
  /// Safe to call more than once (idempotent).
  Future<void> init() async {
    if (_initialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedFirstSeen = prefs.getInt(_firstSeenKey);
      if (savedFirstSeen != null) {
        _firstSeenAt = DateTime.fromMillisecondsSinceEpoch(savedFirstSeen);
      } else {
        final now = _clock();
        _firstSeenAt = now;
        await prefs.setInt(_firstSeenKey, now.millisecondsSinceEpoch);
      }
      if (prefs.containsKey(_adFreeKey)) {
        _adFree = prefs.getBool(_adFreeKey) ?? _adFree;
      }
    } catch (_) {
      _firstSeenAt ??= _clock();
    }

    if (isPlatformSupported) {
      if (config.requestConsentOnInit) {
        _consentStatus = await _backend.requestConsent();
      } else {
        _consentStatus = AdConsentStatus.skipped;
      }
      await _backend.initialize(testDeviceIds: config.testDeviceIds);
    } else {
      _consentStatus = AdConsentStatus.skipped;
    }

    _initialized = true;
    _safeNotify();

    if (canServeAds) {
      await preloadAll();
    }
  }

  /// Toggles the global remote kill-switch (ideal for `app_pulse_kit`).
  ///
  /// Example:
  /// ```dart
  /// adController.setAdsEnabled(
  ///   pulse.flags.isEnabled('ads_enabled', defaultValue: true),
  /// );
  /// ```
  void setAdsEnabled(bool enabled) {
    if (_adsEnabled == enabled) return;
    _adsEnabled = enabled;
    _safeNotify();
    if (canServeAds && _initialized) {
      unawaited(preloadAll());
    }
  }

  /// Alias for [setAdsEnabled] when syncing from `app_pulse_kit` feature flags.
  void syncWithRemoteFlag(bool adsEnabledFromRemote) =>
      setAdsEnabled(adsEnabledFromRemote);

  /// Enables or disables Pro / VIP ad-free mode and optionally persists it.
  Future<void> setAdFree(bool adFree, {bool persist = true}) async {
    if (_adFree == adFree && !persist) return;
    _adFree = adFree;
    _safeNotify();
    if (persist) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_adFreeKey, adFree);
      } catch (_) {
        // Ignore storage failures so UI never breaks.
      }
    }
    if (canServeAds && _initialized) {
      unawaited(preloadAll());
    }
  }

  /// Resolves the active ad unit ID for [format] (respecting debug test mode).
  String? resolveUnitId(SmartAdFormat format) {
    return config.unitIds.resolve(
      format,
      platform: _backend.platform,
      useTestIds: config.shouldUseTestAds,
    );
  }

  /// Whether the user is still inside the new-install onboarding grace period.
  bool get isInGracePeriod {
    final first = _firstSeenAt;
    if (first == null || config.newUserGracePeriod <= Duration.zero) {
      return false;
    }
    return _clock().difference(first) < config.newUserGracePeriod;
  }

  /// Preloads enabled full-screen ad formats in the background.
  Future<void> preloadAll() async {
    if (!canServeAds) return;
    final futures = <Future<void>>[];
    if (config.preloadInterstitial) futures.add(preloadInterstitial());
    if (config.preloadRewarded) futures.add(preloadRewarded());
    if (config.preloadAppOpen) futures.add(preloadAppOpen());
    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  Future<bool> preloadInterstitial() async {
    if (!canServeAds || _loadingInterstitial) return isInterstitialReady;
    if (isInterstitialReady) return true;
    final unitId = resolveUnitId(SmartAdFormat.interstitial);
    if (unitId == null) return false;
    _loadingInterstitial = true;
    try {
      final loaded = await _backend.loadInterstitial(adUnitId: unitId);
      _safeNotify();
      return loaded;
    } finally {
      _loadingInterstitial = false;
    }
  }

  Future<bool> preloadRewarded() async {
    if (!canServeAds || _loadingRewarded) return isRewardedReady;
    if (isRewardedReady) return true;
    final unitId = resolveUnitId(SmartAdFormat.rewarded);
    if (unitId == null) return false;
    _loadingRewarded = true;
    try {
      final loaded = await _backend.loadRewarded(adUnitId: unitId);
      _safeNotify();
      return loaded;
    } finally {
      _loadingRewarded = false;
    }
  }

  Future<bool> preloadAppOpen() async {
    if (!canServeAds || _loadingAppOpen) return isAppOpenReady;
    if (isAppOpenReady) return true;
    final unitId = resolveUnitId(SmartAdFormat.appOpen);
    if (unitId == null) return false;
    _loadingAppOpen = true;
    try {
      final loaded = await _backend.loadAppOpen(adUnitId: unitId);
      _safeNotify();
      return loaded;
    } finally {
      _loadingAppOpen = false;
    }
  }

  /// Loads a banner handle for [SmartBannerAd]. Returns `null` when ads are
  /// disabled, ad-free, unsupported, or unit ID is not configured.
  Future<BannerAdHandle?> loadBanner({required int widthDp}) async {
    if (!canServeAds) return null;
    if (!_initialized) {
      await init();
      if (!canServeAds) return null;
    }
    final unitId = resolveUnitId(SmartAdFormat.banner);
    if (unitId == null) return null;
    return _backend.loadBanner(adUnitId: unitId, widthDp: widthDp);
  }

  /// Records a natural transition action (e.g., finished a quiz, saved a PDF)
  /// and shows an interstitial ONLY if all protection rules pass:
  /// 1. Platform supported, `adsEnabled == true`, and `adFree == false`
  /// 2. Outside new-user grace period
  /// 3. Session cap not reached
  /// 4. Action threshold reached (`actionsBetweenInterstitials`)
  /// 5. Minimum cooldown elapsed (`minInterstitialInterval`)
  /// 6. Interstitial is preloaded and ready (never blocks UI to fetch!)
  Future<InterstitialStatus> recordActionAndMaybeShowInterstitial({
    bool ignoreActionThreshold = false,
    bool ignoreCooldown = false,
  }) async {
    if (!isPlatformSupported) {
      return InterstitialStatus.skippedUnsupportedPlatform;
    }
    if (!_adsEnabled) return InterstitialStatus.skippedDisabled;
    if (_adFree) return InterstitialStatus.skippedAdFree;
    if (isInGracePeriod) return InterstitialStatus.skippedGracePeriod;
    if (_interstitialsShownThisSession >= config.maxInterstitialsPerSession) {
      return InterstitialStatus.skippedSessionCap;
    }

    _actionsSinceLastInterstitial++;
    if (!ignoreActionThreshold &&
        _actionsSinceLastInterstitial < config.actionsBetweenInterstitials) {
      _safeNotify();
      return InterstitialStatus.skippedActionThreshold;
    }

    final now = _clock();
    final last = _lastInterstitialAt;
    if (!ignoreCooldown &&
        last != null &&
        now.difference(last) < config.minInterstitialInterval) {
      _safeNotify();
      return InterstitialStatus.skippedCooldown;
    }

    if (!isInterstitialReady) {
      unawaited(preloadInterstitial());
      return InterstitialStatus.skippedNotReady;
    }

    final shown = await _backend.showInterstitial();
    if (!shown) {
      unawaited(preloadInterstitial());
      return InterstitialStatus.skippedNotReady;
    }

    _interstitialsShownThisSession++;
    _actionsSinceLastInterstitial = 0;
    _lastInterstitialAt = _clock();
    _safeNotify();

    if (config.preloadInterstitial) {
      unawaited(preloadInterstitial());
    }
    return InterstitialStatus.shown;
  }

  /// Shows a rewarded ad.
  ///
  /// When [grantIfAdsDisabledOrAdFree] is `true` (default), VIP users and users
  /// when remote ads are turned off receive the reward immediately instead of
  /// being blocked from a feature.
  Future<RewardedResult> showRewarded({
    bool grantIfAdsDisabledOrAdFree = true,
    void Function(RewardedResult result)? onRewardEarned,
  }) async {
    if (!_adsEnabled || _adFree) {
      if (grantIfAdsDisabledOrAdFree) {
        const granted = RewardedResult(
          status: RewardedStatus.grantedBecauseAdFreeOrDisabled,
        );
        onRewardEarned?.call(granted);
        return granted;
      }
      return const RewardedResult(status: RewardedStatus.notReady);
    }

    if (!isPlatformSupported) {
      return const RewardedResult(status: RewardedStatus.unsupportedPlatform);
    }

    if (!isRewardedReady) {
      final loaded = await preloadRewarded();
      if (!loaded) {
        return const RewardedResult(status: RewardedStatus.notReady);
      }
    }

    final result = await _backend.showRewarded();
    _safeNotify();

    if (config.preloadRewarded) {
      unawaited(preloadRewarded());
    }
    if (result.granted) {
      onRewardEarned?.call(result);
    }
    return result;
  }

  /// Shows a friendly EN/বাংলা confirmation dialog before triggering a rewarded
  /// ad. If the user is VIP (`adFree`) or remote ads are disabled, skips the
  /// dialog and grants the reward immediately.
  Future<RewardedResult> showRewardedWithPrompt(
    BuildContext context, {
    AdStrings strings = const AdStrings.en(),
    String? title,
    String? body,
    bool showFeedbackSnackbar = true,
    void Function(RewardedResult result)? onRewardEarned,
  }) async {
    if (!_adsEnabled || _adFree) {
      return showRewarded(
        grantIfAdsDisabledOrAdFree: true,
        onRewardEarned: onRewardEarned,
      );
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.play_circle_outline_rounded, size: 32),
        title: Text(title ?? strings.rewardDialogTitle),
        content: Text(body ?? strings.rewardDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.ondemand_video_rounded, size: 18),
            label: Text(strings.watchAdButton),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return const RewardedResult(status: RewardedStatus.cancelledByUser);
    }

    final result = await showRewarded(onRewardEarned: onRewardEarned);
    if (showFeedbackSnackbar && context.mounted && !result.granted) {
      final message = result.status == RewardedStatus.dismissedWithoutReward
          ? strings.rewardNotCompletedMessage
          : strings.adNotReadyMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
    return result;
  }

  /// Shows an App Open ad if ready and outside both the grace period and
  /// [SmartAdConfig.minAppOpenInterval] (default 4 hours).
  Future<bool> maybeShowAppOpen() async {
    if (!canServeAds || isInGracePeriod) return false;
    final now = _clock();
    final last = _lastAppOpenAt;
    if (last != null && now.difference(last) < config.minAppOpenInterval) {
      return false;
    }
    if (!isAppOpenReady) {
      unawaited(preloadAppOpen());
      return false;
    }
    final shown = await _backend.showAppOpen();
    if (shown) {
      _lastAppOpenAt = _clock();
      _safeNotify();
    }
    if (config.preloadAppOpen) {
      unawaited(preloadAppOpen());
    }
    return shown;
  }

  /// Returns an inspectable diagnostic snapshot for debug sheets & logs.
  AdDiagnosticsSnapshot diagnostics() {
    return AdDiagnosticsSnapshot(
      initialized: _initialized,
      platformSupported: isPlatformSupported,
      adsEnabled: _adsEnabled,
      adFree: _adFree,
      usingTestIds: usingTestAds,
      consentStatus: _consentStatus,
      interstitialReady: isInterstitialReady,
      rewardedReady: isRewardedReady,
      appOpenReady: isAppOpenReady,
      interstitialsShownThisSession: _interstitialsShownThisSession,
      actionsSinceLastInterstitial: _actionsSinceLastInterstitial,
      inGracePeriod: isInGracePeriod,
      lastInterstitialAt: _lastInterstitialAt,
      lastAppOpenAt: _lastAppOpenAt,
    );
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _backend.dispose();
    super.dispose();
  }
}
