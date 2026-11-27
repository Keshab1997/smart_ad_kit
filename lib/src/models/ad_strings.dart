import 'package:flutter/foundation.dart';

/// User-facing strings for rewarded unlock dialogs and snackbars.
///
/// Ships with ready-made English (`AdStrings.en()`) and Bengali
/// (`AdStrings.bn()`) presets.
@immutable
class AdStrings {
  const AdStrings({
    required this.rewardDialogTitle,
    required this.rewardDialogBody,
    required this.watchAdButton,
    required this.cancelButton,
    required this.adNotReadyMessage,
    required this.rewardNotCompletedMessage,
    required this.debugTitle,
    required this.debugKillSwitchLabel,
    required this.debugAdFreeLabel,
  });

  /// English preset.
  const AdStrings.en()
      : rewardDialogTitle = 'Unlock for free?',
        rewardDialogBody =
            'Watch a short video ad to unlock this feature right away.',
        watchAdButton = 'Watch Ad',
        cancelButton = 'Not now',
        adNotReadyMessage =
            'Ad is still loading. Please try again in a moment.',
        rewardNotCompletedMessage =
            'Please finish watching the ad to unlock the reward.',
        debugTitle = 'AdMob Diagnostics',
        debugKillSwitchLabel = 'Ads Enabled (Kill-Switch)',
        debugAdFreeLabel = 'Ad-Free / VIP Mode';

  /// Bengali (বাংলা) preset.
  const AdStrings.bn()
      : rewardDialogTitle = 'ফ্রি আনলক করবেন?',
        rewardDialogBody =
            'ছোট একটি বিজ্ঞাপন দেখলে এই ফিচারটি এখনই ফ্রি আনলক হয়ে যাবে।',
        watchAdButton = 'বিজ্ঞাপন দেখুন',
        cancelButton = 'পরে',
        adNotReadyMessage =
            'বিজ্ঞাপনটি এখনও লোড হচ্ছে। একটু পরে আবার চেষ্টা করুন।',
        rewardNotCompletedMessage =
            'রিওয়ার্ড আনলক করতে বিজ্ঞাপনটি পুরোটা দেখুন।',
        debugTitle = 'অ্যাডমব ডায়াগনস্টিকস',
        debugKillSwitchLabel = 'বিজ্ঞাপন চালু আছে (Kill-Switch)',
        debugAdFreeLabel = 'অ্যাড-ফ্রি / ভিআইপি মোড';

  final String rewardDialogTitle;
  final String rewardDialogBody;
  final String watchAdButton;
  final String cancelButton;
  final String adNotReadyMessage;
  final String rewardNotCompletedMessage;
  final String debugTitle;
  final String debugKillSwitchLabel;
  final String debugAdFreeLabel;
}
