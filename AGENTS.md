# AGENTS.md — `smart_ad_kit`

Reusable Flutter AdMob monetization kit (`Keshab1997/smart_ad_kit`).

## Checks

- Fast gate: `python3 tool/preflight.py`
- Full package verification:
  - `flutter analyze --fatal-infos`
  - `flutter test`
- Never commit secrets, real AdMob keys, or `pubspec.lock` for library packages.
- Never run `flutter build apk|aab|web` locally just to verify Dart changes.
