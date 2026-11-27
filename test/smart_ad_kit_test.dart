import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_ad_kit/smart_ad_kit.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AdUnitIds safety', () {
    test('always resolves Google test IDs when useTestIds is true', () {
      const ids = AdUnitIds(
        androidBanner: 'ca-app-pub-1111/banner',
        androidInterstitial: 'ca-app-pub-1111/inter',
        androidRewarded: 'ca-app-pub-1111/reward',
        androidAppOpen: 'ca-app-pub-1111/open',
      );

      expect(
        ids.resolve(
          SmartAdFormat.banner,
          platform: TargetPlatform.android,
          useTestIds: true,
        ),
        AdUnitIds.googleTestAndroidBanner,
      );
      expect(
        ids.resolve(
          SmartAdFormat.interstitial,
          platform: TargetPlatform.android,
          useTestIds: false,
        ),
        'ca-app-pub-1111/inter',
      );
      expect(
        ids.resolve(
          SmartAdFormat.banner,
          platform: TargetPlatform.linux,
          useTestIds: true,
        ),
        isNull,
      );
    });
  });

  group('SmartAdController interstitial capping & grace period', () {
    test('enforces grace period, action threshold, cooldown, and session cap',
        () async {
      var now = DateTime(2026, 11, 27, 10, 0);
      final backend = FakeAdBackend();
      final controller = SmartAdController(
        backend: backend,
        clock: () => now,
        config: const SmartAdConfig(
          unitIds: AdUnitIds(
            androidInterstitial: 'ca-app-pub-9999/prod-inter',
          ),
          newUserGracePeriod: Duration(minutes: 10),
          actionsBetweenInterstitials: 3,
          minInterstitialInterval: Duration(seconds: 90),
          maxInterstitialsPerSession: 2,
        ),
      );

      await controller.init();

      // Debug mode safety: backend must receive Google test ID, never prod ID.
      expect(
        backend.lastInterstitialUnitId,
        AdUnitIds.googleTestAndroidInterstitial,
      );
      expect(controller.isInterstitialReady, isTrue);

      // 1) Inside 10-minute new-user grace period -> suppressed.
      expect(
        await controller.recordActionAndMaybeShowInterstitial(),
        InterstitialStatus.skippedGracePeriod,
      );

      // Advance past grace period.
      now = now.add(const Duration(minutes: 11));

      // 2) Action threshold: 1st and 2nd actions skip; 3rd shows!
      expect(
        await controller.recordActionAndMaybeShowInterstitial(),
        InterstitialStatus.skippedActionThreshold,
      );
      expect(
        await controller.recordActionAndMaybeShowInterstitial(),
        InterstitialStatus.skippedActionThreshold,
      );
      expect(
        await controller.recordActionAndMaybeShowInterstitial(),
        InterstitialStatus.shown,
      );
      expect(backend.interstitialShowCalls, 1);

      // 3) Cooldown: even with ignoreActionThreshold, 30s later must skip.
      now = now.add(const Duration(seconds: 30));
      expect(
        await controller.recordActionAndMaybeShowInterstitial(
          ignoreActionThreshold: true,
        ),
        InterstitialStatus.skippedCooldown,
      );

      // 4) Past cooldown -> 2nd interstitial shows, hitting session cap (2).
      now = now.add(const Duration(seconds: 65));
      expect(
        await controller.recordActionAndMaybeShowInterstitial(
          ignoreActionThreshold: true,
        ),
        InterstitialStatus.shown,
      );
      expect(backend.interstitialShowCalls, 2);

      // 5) Session cap reached -> suppressed.
      now = now.add(const Duration(minutes: 5));
      expect(
        await controller.recordActionAndMaybeShowInterstitial(
          ignoreActionThreshold: true,
        ),
        InterstitialStatus.skippedSessionCap,
      );

      controller.dispose();
    });

    test('enforces App Open cooldown', () async {
      var now = DateTime(2026, 11, 27, 10, 0);
      final backend = FakeAdBackend();
      final controller = SmartAdController(
        backend: backend,
        clock: () => now,
        config: const SmartAdConfig(
          newUserGracePeriod: Duration.zero,
          minAppOpenInterval: Duration(hours: 4),
          preloadAppOpen: true,
        ),
      );
      await controller.init();

      expect(await controller.maybeShowAppOpen(), isTrue);
      now = now.add(const Duration(hours: 2));
      expect(await controller.maybeShowAppOpen(), isFalse);
      now = now.add(const Duration(hours: 3));
      expect(await controller.maybeShowAppOpen(), isTrue);
      expect(backend.appOpenShowCalls, 2);

      controller.dispose();
    });
  });

  group('SmartBannerAd & remote kill-switch', () {
    testWidgets('renders banner and collapses immediately on kill-switch',
        (tester) async {
      final backend = FakeAdBackend();
      final controller = SmartAdController(
        backend: backend,
        config: const SmartAdConfig(newUserGracePeriod: Duration.zero),
      );
      await controller.init();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: SmartBannerAd(controller: controller),
            body: const Center(child: Text('Home')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('smart_ad_kit_fake_banner')), findsOneWidget);
      expect(backend.bannerLoadCalls, 1);

      // Flip remote kill-switch (e.g. app_pulse_kit ads_enabled = false).
      controller.syncWithRemoteFlag(false);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('smart_ad_kit_fake_banner')), findsNothing);
      expect(backend.disposedBanners, 1);

      controller.dispose();
    });
  });

  group('Rewarded prompt (Bangla) & VIP auto-grant', () {
    testWidgets('shows Bangla prompt and grants reward after watching ad',
        (tester) async {
      final backend = FakeAdBackend(rewardAmount: 5, rewardType: 'hints');
      final controller = SmartAdController(
        backend: backend,
        config: const SmartAdConfig(newUserGracePeriod: Duration.zero),
      );
      await controller.init();

      RewardedResult? captured;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  captured = await controller.showRewardedWithPrompt(
                    context,
                    strings: const AdStrings.bn(),
                  );
                },
                child: const Text('Unlock'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();

      expect(find.text('ফ্রি আনলক করবেন?'), findsOneWidget);
      await tester.tap(find.text('বিজ্ঞাপন দেখুন'));
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(captured!.granted, isTrue);
      expect(captured!.status, RewardedStatus.earned);
      expect(captured!.rewardAmount, 5);
      expect(backend.rewardedShowCalls, 1);

      // Now enable VIP ad-free mode -> grants instantly without dialog!
      await controller.setAdFree(true);
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();

      expect(find.text('ফ্রি আনলক করবেন?'), findsNothing);
      expect(captured!.granted, isTrue);
      expect(
        captured!.status,
        RewardedStatus.grantedBecauseAdFreeOrDisabled,
      );

      controller.dispose();
    });

    testWidgets('AdDiagnosticsSheet displays state and toggles kill-switch',
        (tester) async {
      final backend = FakeAdBackend();
      final controller = SmartAdController(backend: backend);
      await controller.init();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdDiagnosticsSheet(
              controller: controller,
              strings: const AdStrings.bn(),
            ),
          ),
        ),
      );

      expect(find.text('অ্যাডমব ডায়াগনস্টিকস'), findsOneWidget);
      expect(find.text('TEST IDS'), findsOneWidget);
      expect(controller.adsEnabled, isTrue);

      await tester.tap(find.text('বিজ্ঞাপন চালু আছে (Kill-Switch)'));
      await tester.pump();
      expect(controller.adsEnabled, isFalse);

      controller.dispose();
    });
  });
}
