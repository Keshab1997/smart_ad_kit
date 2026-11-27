import 'package:flutter/material.dart';

import '../models/ad_strings.dart';
import '../smart_ad_controller.dart';

/// Material 3 diagnostic bottom sheet showing live AdMob state (Test vs Live
/// IDs, ready status, session impressions, grace period, and kill-switch
/// toggles). Pairs neatly with `app_pulse_kit`'s `PulseDebugSheet`.
class AdDiagnosticsSheet extends StatelessWidget {
  const AdDiagnosticsSheet({
    super.key,
    required this.controller,
    this.strings = const AdStrings.en(),
  });

  final SmartAdController controller;
  final AdStrings strings;

  /// Convenience helper to present [AdDiagnosticsSheet] as a modal bottom sheet.
  static Future<void> show(
    BuildContext context, {
    required SmartAdController controller,
    AdStrings strings = const AdStrings.en(),
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AdDiagnosticsSheet(
        controller: controller,
        strings: strings,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final snap = controller.diagnostics();
        final theme = Theme.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.campaign_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        strings.debugTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Chip(
                      label: Text(snap.usingTestIds ? 'TEST IDS' : 'LIVE IDS'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(strings.debugKillSwitchLabel),
                  value: snap.adsEnabled,
                  onChanged: controller.setAdsEnabled,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(strings.debugAdFreeLabel),
                  value: snap.adFree,
                  onChanged: (value) => controller.setAdFree(value),
                ),
                const Divider(),
                _RowItem('Platform supported', '${snap.platformSupported}'),
                _RowItem('UMP consent', snap.consentStatus.name),
                _RowItem('In new-user grace period', '${snap.inGracePeriod}'),
                _RowItem('Interstitial ready', '${snap.interstitialReady}'),
                _RowItem('Rewarded ready', '${snap.rewardedReady}'),
                _RowItem('App Open ready', '${snap.appOpenReady}'),
                _RowItem(
                  'Interstitials this session',
                  '${snap.interstitialsShownThisSession} / ${controller.config.maxInterstitialsPerSession}',
                ),
                _RowItem(
                  'Actions since last interstitial',
                  '${snap.actionsSinceLastInterstitial} / ${controller.config.actionsBetweenInterstitials}',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RowItem extends StatelessWidget {
  const _RowItem(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
