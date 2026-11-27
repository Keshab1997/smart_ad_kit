# Changelog

## 0.1.0

- Initial release of `smart_ad_kit`:
  - `AdUnitIds` with automatic official Google test unit IDs in debug/profile builds.
  - `SmartAdController` with new-user grace period, action threshold, cooldown, session cap, App Open 4h cooldown, remote kill-switch (`syncWithRemoteFlag`), persistent VIP `setAdFree`, and non-blocking UMP GDPR consent.
  - `SmartBannerAd` adaptive banner widget with smooth auto-collapse & disposal.
  - `AdStrings.en()` and `AdStrings.bn()` (বাংলা) rewarded unlock dialog & diagnostics UI.
  - `AdDiagnosticsSheet` Material 3 debug sheet.
  - `GoogleMobileAdsBackend` (platform-guarded) + `FakeAdBackend` for deterministic tests.
