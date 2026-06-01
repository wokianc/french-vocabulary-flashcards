# French Vocabulary Mobile App

Flutter mobile client for the local French Vocabulary server.

## Current Scope

- M03 server discovery, manual connection fallback, login/register, session refresh, logout, and 3-device-limit error handling.
- Existing M00/M02/M07 foundations include app shell, local SQLite repositories, API contract models, and design tokens.
- iOS deployment target is 18.0; no iOS 26-only API is required.

## Verification

```bash
flutter analyze
flutter test
flutter build apk --debug
```

On iOS-capable macOS, also run an iOS simulator smoke build.
