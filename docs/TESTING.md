# docs/TESTING.md

## 2026-05-14 Backend Sync Restore Tombstones

- Scope: continued the backend-only next-round test plan with 20 checks across health, LAN boundary, auth/session/device limits, no-active-library safety, sync validation, latest-wins, restore/default propagation, live backend process behavior, and iPhone smoke cleanup. UI polish was intentionally out of scope.
- Fixes: backend sync now accepts text override restore-default payloads (`override_text: null`) as delete tombstones; pull now emits delete/restore tombstones for text overrides and group removals; stale older override/removal changes cannot revive state after a restore.
- Security hardening: protected `/api/mobile/library/*` responses now receive `Cache-Control: no-store`; W20 security coverage asserts this for authenticated version and manifest responses.
- Windows-LAN: `http://192.168.31.52:8765` passed health/info/security-header checks, remote admin blocking, mobile unauthenticated 401, mobile registration/session, three-device cap, no-active-library handling, unknown-card sync rejection, and sync pull reachability. The server still reports `library_version=not_built`, so active-library download/import remains blocked on Windows until an active library is built there.
- Backend verification: sync focused passed 14 tests; W20 security passed 13 tests; core backend focused passed 59 tests; compileall passed; full backend regression passed 186 tests with 7 skipped.
- Live backend verification: local Uvicorn with W19 demo active library passed 11/11 API checks for text override restore tombstone, stale override rejection, group removal restore tombstone, and stale removal rejection.
- iPhone verification: iPhone 17 Pro simulator `06554D01-44FB-4151-AFB6-8F79B2348B65` passed `flutter drive` app smoke with 3 tests. The simulator was shut down after the run, and `xcrun simctl list devices booted` showed no booted iOS devices.
- Root checks: final `python3 scripts/check_template.py` and `python3 scripts/check_app_clean.py APP` passed with 0 errors / 0 warnings; touched backend files passed `git diff --ignore-space-at-eol --check`.
- QA report: `docs/qa/QA_2026-05-14_backend_sync_restore_tombstones.md`.

## 2026-05-14 Backend Probe Round 2

- Scope: planned and executed 20 backend/internal probes across Web/Admin backend services, mobile backend-facing logic, and the live Windows LAN server. UI polish was intentionally left out of scope.
- Web/Admin backend: Python 3.13 temp-venv focused service batch passed 112 tests; full backend regression passed 184 tests with 7 skipped.
- Mobile backend-facing logic: temp-copy `flutter analyze --no-pub` passed; focused backend/internal Flutter batch passed 65 tests; full mobile suite passed 194 tests.
- Windows-LAN: `http://192.168.31.52:8765` passed health/info, unauthenticated 401 checks, register/session/refresh/logout, sync pull/push rejection safety, and 3-device active-session cap with the fourth login rejected as expected.
- Result: no new backend code-level defect was found in this round. The only blocked probe is live active-library download/import because the Windows server currently reports `has_active_library=false` and `library_version=not_built`.
- Root checks: `python3 scripts/check_template.py` and `python3 scripts/check_app_clean.py APP` passed with 0 errors / 0 warnings.
- QA report: `docs/qa/QA_2026-05-14_backend_probe_round2.md`.

## 2026-05-14 Mobile Backend Resilience, Live Server, and iOS Smoke

- Scope: tested and improved Flutter mobile backend/internal logic only: SQLite repositories, sync queue, sync API, library import/download, sessions, settings persistence, learning data loading, and live Windows server reachability. UI polish was intentionally not changed.
- Fixes: mobile library and sync HTTP clients now map socket/HTTP/TLS/handshake/IO failures and malformed successful JSON responses into existing typed failures; streamed library bundle downloads clean partial files after stream failures.
- Windows-LAN: `http://192.168.31.52:8765` was reachable. Temporary mobile registration/session/logout passed; library version reported `has_active_library=false`; sync push/pull endpoints were reachable, with the synthetic test-card push rejected because the server has no active content library.
- Mobile verification: local temp-copy `flutter analyze --no-pub` passed; new focused regression batch passed 8 tests; backend/internal focused batch passed 83 tests; full mobile suite passed 194 tests.
- iOS: `flutter build ios --simulator --no-pub` passed. `flutter drive` stalled while waiting for the driver extension, so fallback `flutter test --no-pub integration_test/app_smoke_test.dart -d CE612578-7E6F-4E52-992E-0D0EBE14B484 --timeout 120s` passed 2 scenarios on iPhone 17. The simulator was shut down after the run.
- Root checks: `python3 scripts/check_template.py` and `python3 scripts/check_app_clean.py APP` passed with 0 errors / 0 warnings. `git diff --check` passed for touched APP files and the new QA report; the broader doc diff still reports pre-existing trailing whitespace elsewhere in `docs/TESTING.md` / `docs/PROJECT_STATE.md`.
- QA report: `docs/qa/QA_2026-05-14_mobile_backend_resilience_live_ios.md`.

## 2026-05-14 Window 03 Mac Mobile iOS Learning UX Performance

- Scope: ran `Tests temp/03_MAC_MOBILE_IOS_LEARNING_UX_PERFORMANCE.md` on Mac for the Flutter mobile iOS-first learning UX/performance surface. No APP production code changes were needed.
- Environment: Flutter 3.41.9 / Dart 3.11.5 via `/opt/homebrew/bin/flutter`, Xcode 26.5, CocoaPods 1.16.2, iOS 26.5 simulators. Android SDK is incomplete on this Mac (`adb` missing), so Android was not rerun here.
- Source-folder checks: root `python3 scripts/check_template.py` passed; `cd APP/mobile_app && flutter pub get` passed; `flutter analyze` passed with no issues.
- Synced-folder note: direct `flutter test` inside the synced workspace worktree hit a Flutter native-assets `.dart_tool/hooks_runner/shared/objective_c/.lock` timeout and stale Windows hook cache. Generated caches were removed, then the exact mobile source was copied to `/tmp/french_vocab_mobile_mac_test` for test/build execution.
- Mobile tests: task-03 focused learning/UI batch passed 69 tests; full mobile suite passed 188 tests.
- iOS build/smoke: `flutter build ios --simulator --no-pub` passed; `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_smoke_test.dart -d CE612578-7E6F-4E52-992E-0D0EBE14B484` passed on iPhone 17 simulator with 3 integration tests.
- Visual evidence: iPhone 17 learning first page, iPhone 17e dashboard, iPhone 17 Pro Max dashboard, and iPhone 17 large-text dashboard screenshots were saved under `docs/qa/window03_ios17*.png`.
- Not covered: physical iPhone audio, Mac-to-Windows LAN/mDNS task-04 handoff, complete manual gesture matrix on every simulator size, and Android-on-Mac.
- QA report: `docs/qa/QA_2026-05-14_window03_mac_mobile_ios_learning_ux_performance.md`.

## 2026-05-14 Window 04 Mac/iPhone Mobile Sync Offline E2E Checkpoint

- Scope: executed the Mac/iPhone subset of `Tests temp/04_MAC_MOBILE_SERVER_SYNC_OFFLINE_E2E.md` after installing persistent Mac dependencies for the new machine.
- Toolchain installed/confirmed: Homebrew at `/opt/homebrew`, Flutter 3.41.9 / Dart 3.11.5, CocoaPods 1.16.2, PowerShell 7.6.1, and Xcode 26.5. Flutter/Dart mirrors were configured in `/Users/wokian/.zprofile` and `/Users/wokian/.zshrc`.
- Flutter tests: direct execution from the SMB/synced project mount hit Flutter native-assets lock timeouts, so the current mobile source was copied to `/Users/wokian/AI/APP_lang_mobile_test_copy` for test/build execution. Focused auth/library/sync/settings/database tests passed 73 tests; full mobile suite passed 188 tests; `flutter analyze` passed.
- iOS: `flutter build ios --simulator` passed and built `Runner.app`; `flutter drive --target=integration_test/app_smoke_test.dart` passed on iPhone 17 Pro simulator `06554D01-44FB-4151-AFB6-8F79B2348B65`.
- Windows-LAN: URL handoff file contained `http://192.168.31.52:8765`, but Mac `curl /api/health`, `/api/server/info`, `/api/mobile/library/version`, and `nc` all failed with connection refused. mDNS discovery found no `_french_vocab_server._tcp.local` service during the check window, so live Windows server iOS E2E remains blocked.
- Cleanup/root checks: removed the temporary Flutter crash log from `APP/mobile_app`; final `python3 scripts/check_template.py` and `python3 scripts/check_app_clean.py APP` passed with 0 errors / 0 warnings.
- QA report: `docs/qa/QA_2026-05-14_window04_mac_mobile_server_sync_offline_e2e.md`.

## 2026-05-14 Window 04 Windows/Android Live Sync E2E Subset

- Scope: continued the deep test plan with the Windows-executable subset of `Tests temp/04_MAC_MOBILE_SERVER_SYNC_OFFLINE_E2E.md`; no APP production-code fixes were needed.
- Full local quality gate: `BACKEND_PYTHON=<AI_WORK_TEMP>\backend-qa-venv\Scripts\python.exe python scripts/run_local_quality_gate.py --install-frontend` passed. Backend result: 191 pytest tests. Frontend result: lint/typecheck/Vitest/build passed with 62 tests / 9 files. Mobile result: analyze, 187 Flutter tests, and debug APK build passed. APP clean passed with 0 errors / 0 warnings.
- Live server: temporary FastAPI runtime `<AI_WORK_TEMP>\window04_live_e2e\live_runtime` was seeded with W19 active library `20260514T042729Z_b6ffb664` (`w19-demo`, 6 cards / 3 groups) and exposed on `0.0.0.0:8765`. Windows LAN handoff URL was written to `Tests temp/runtime/windows_backend_server_url.txt`; Android emulator tests used `http://10.0.2.2:8765`.
- Android E2E: launched `Pixel_API_35_QA` as `emulator-5554`. `android_local_server_smoke_test.dart`, `android_live_ui_e2e_test.dart`, and `android_live_server_ui_test.dart` all passed through `flutter drive`, covering health/info, register/login, library version/manifest/bundle download, live import, UI study, sync, database reopen/offline persistence, and session-controller restart persistence.
- Safety/stability checks: plaintext temp runtime/server logs had no password, bearer token, session token, authorization header, traceback, or fatal error. Android logcat scan over the last 800 lines found no app fatal crash or token/password hit. Temporary server and emulator were stopped after the run.
- Not covered: iOS simulator/device build, Mac-to-Windows LAN run, mDNS discovery, and physical-device audio output remain for the Mac/iOS task window.
- QA report: `docs/qa/QA_2026-05-14_window04_windows_android_live_sync_e2e.md`.

## 2026-05-14 Window 02 Web Admin UX Performance Checkpoint

- Scope: completed `Tests temp/02_WINDOWS_WEB_ADMIN_UX_PERFORMANCE.md` for the current Web/Admin surface in slow case-by-case mode. P0, P1, and P2 catalogs are covered; modal focus trap is not applicable until a real modal/dialog exists.
- Added frontend regressions for W02-P0-SHELL-002 health/dashboard failure recovery, W02-P0-IMP-001 corrupt workbook retry recovery, W02-P0-IMP-002 duplicate `card_key` group blocking, W02-P0-IMP-003 Build Library double-submit prevention, W02-P0-PLAN-001 Import Plan persistence, W02-P0-VAL-001 validation filters/clear, W02-P0-USER-001 secret redaction, W02-P0-BACK-001 restore guard, W02-P0-A11Y-001 reset-panel focus return, W02-P1-REQ-002 runtime upload preflight, W02-P1-LOG-001 log redaction, W02-P1-DL-001 non-empty export downloads, and W02-P1-STATE-001 slow-response stale state.
- Fixes: Import Plan writes now update local summaries from write responses without an immediate extra list fetch; Import Plan export now uses controlled Blob downloads with filename parsing; Validation now has `Clear filters` and duplicate-location filtering; displayable HTTP errors and server log rows redact password/session/csrf/token-looking values; reset password focus moves into the panel and returns to the trigger; top status/table/plan-name text wraps deliberately under long-content pressure.
- Browser QA: Playwright live pass against `http://127.0.0.1:5173` covered Dashboard, Import Library, Import Plans, Validation, Users, Devices, Backups, Settings, and Logs at desktop 1440 and mobile 390. Result: 0 console warnings/errors, 0 unexpected 4xx/5xx, 0 unhandled API routes, and no non-table mobile horizontal overflow. Download QA produced non-empty JSON/XLSX/CSV artifacts; long-content 390px stress passed after CSS fix with document overflow 0; visible-control naming audit found 0 unnamed controls. P2 rough timings were captured for Vite dev and FastAPI production static serving; production parity covered all 9 workspaces at desktop/mobile with 0 console/network failures. Screenshots saved as `docs/qa/window02_desktop_1440_*.png`, `docs/qa/window02_mobile_390_*.png`, and `docs/qa/window02_long_content_*_mobile_390_after.png`; metrics saved as `docs/qa/window02_p2_perf_vite_dev.json` and `docs/qa/window02_p2_prod_fastapi_parity.json`.
- Verification: `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test -- --run`, `npm.cmd run build`, and `npm.cmd audit --audit-level=moderate` passed. Latest full Vitest result: 62 tests / 9 files; build JS gzip: 79.83 kB; audit: 0 vulnerabilities.
- Root checks: `python scripts/check_template.py`, `python scripts/check_app_clean.py APP`, and `git diff --check` passed; Git printed existing LF-to-CRLF notices only.
- Residual note: Vite dev request counts show React StrictMode double effects; production FastAPI parity measured one API response per endpoint visit and no runaway polling. True modal/dialog focus trap remains not applicable because no modal/dialog exists in the current Web/Admin surface.
- QA report: `docs/qa/QA_2026-05-14_window02_windows_web_admin_ux_performance.md`.

## 2026-05-14 Window 01 Windows Web Server Security Stability Complete

- Scope: completed `Tests temp\01_WINDOWS_WEB_SERVER_SECURITY_STABILITY.md` for the Web/Admin backend/server surface. Covered P0 security/auth/import/library/backup/sync/rate cases, P1 performance/DB/backup/log/HTTP cases, and P2 mDNS/fuzz/doc cases.
- Environment: task venv `<AI_WORK_TEMP>\window01_backend\venv`, Python 3.13.13, pip 26.1.1, `FRENCH_VOCAB_SERVER_MDNS_ENABLED=0`, temp runtimes under `<AI_WORK_TEMP>\window01_backend`.
- Added regression coverage: Window 01 named tests now cover LAN mobile API vs localhost admin boundary, origin filtering, common-path security headers, log redaction, auth device-limit partial writes, auth response secret redaction, malicious ZIP rollback, corrupt/legacy workbook isolation, W19 active bundle integrity, blocked build preservation, bad backup restore rollback, mixed valid/invalid sync pushes, unknown sync entity rejection, timezone latest-wins, bounded rate-limit bucket storage, 1000-card builds, repeated bundle cleanup, repeated backup growth, unknown public/cloud/payment/share route 404s, and upload path fuzz cases.
- Existing coverage used for checklist items: migration idempotency, failed migration rollback, dashboard truth, and mDNS failure health behavior.
- Product fixes: dashboard/server log redaction now covers cookie/csrf/access/refresh/generic token/password/authorization fields; resource ZIP uploads reject duplicate normalized member paths before commit; sync `changes` forbids unknown entity fields; sync push logs count pre-repository validation rejections. Other cases were test-only coverage additions.
- Verification: focused new SYNC/RATE/PERF/BACK/HTTP/FUZZ set passed 13 tests; Window 01 backend gate passed 154 tests; full backend `python -m pytest -q` passed 191 tests. Final root hygiene is recorded in the QA report.
- Not covered in this Window 01 pass: frontend/mobile gates and real LAN device smoke.
- QA report: `docs/qa/QA_2026-05-14_window01_windows_web_server_security_stability.md`.

## 2026-05-14 Full Quality Gate Generated Directory Fix

- Scope: reran the project quality gate from root through backend, frontend, mobile, and Android debug build; then added boundary-focused tests for the parts most likely to affect responsiveness and robustness.
- Fix: `scripts/check_template.py` now skips generated dependency/build directories during APP suspicious-file scanning. This fixed the full local gate failure caused by normal Flutter/Node generated logs/stamps after builds.
- Full local quality gate: `BACKEND_PYTHON=<AI_WORK_TEMP>\backend-qa-venv\Scripts\python.exe python scripts\run_local_quality_gate.py` passed after the check-template fix. Backend result: 160 tests. Frontend result: lint, typecheck, 53 Vitest tests / 8 files, and production build passed. Mobile result: analyze, 187 Flutter tests, and debug APK build passed. APP clean passed with 0 warnings.
- Extra checks: backend boundary suite passed 48 tests; frontend import/backup/navigation suite passed 14 tests; mobile library import/sync/settings/learning suite passed 36 tests.
- Not covered: iOS simulator/device build on Windows and hosted GitHub Actions execution.
- QA report: `docs/qa/QA_2026-05-14_full_quality_gate_generated_dir_fix.md`.

## 2026-05-14 Full End-To-End Retest With Live Android E2E

- Scope: reran root checks, Web/Admin backend/frontend, Flutter mobile, Android debug build, app smoke, and live server E2E after the latest continue-testing request.
- Web/Admin: backend full `pytest` passed 160 tests; frontend `npm install`, lint, typecheck, Vitest, build, and audit passed. Vitest result was 53 tests / 8 files, and npm audit reported 0 vulnerabilities.
- Mobile: `flutter pub get`, `flutter analyze`, full `flutter test --concurrency=1 --timeout 90s --reporter compact`, and `flutter build apk --debug` passed. Flutter result was 187 tests.
- Android: `flutter drive` app smoke passed 2 scenarios on `Pixel_API_35_QA` / `emulator-5554`; a temporary FastAPI server with W19 demo active library then passed `android_local_server_smoke_test.dart`, `android_live_ui_e2e_test.dart`, and `android_live_server_ui_test.dart` through `adb reverse` at `http://127.0.0.1:18765`.
- Cleanup/root checks: generated APP artifacts were removed; final `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` passed with 0 errors / 0 warnings; `git diff --check` exited 0 with Git line-ending notices only.
- Not covered: iOS simulator/device build, physical-device audio output, and hosted CI.
- QA report: `docs/qa/QA_2026-05-14_full_end_to_end_retest_live_e2e.md`.

## 2026-05-14 Full Project Retest After Mobile Stability Fixes

- Scope: reran the project from root to Android E2E after the latest continue-testing request, with emphasis on robustness, responsiveness, and avoiding long fixed waits in mobile tests.
- Full local quality gate: `BACKEND_PYTHON=<AI_WORK_TEMP>\backend-qa-venv\Scripts\python.exe python scripts\run_local_quality_gate.py --install-frontend` passed. Backend result: 160 pytest tests. Frontend result: `npm install`, lint, typecheck, 53 Vitest tests / 8 files, and production build passed with 0 npm vulnerabilities. Mobile result: analyze, 187 Flutter tests, and debug APK build passed.
- Android E2E: launched `Pixel_API_35_QA` as `emulator-5554`; `integration_test\app_smoke_test.dart` passed 2 scenarios. A temporary FastAPI server on port 8765 plus `adb reverse` to `http://127.0.0.1:8765` passed `android_local_server_smoke_test.dart`, `android_live_ui_e2e_test.dart`, and `android_live_server_ui_test.dart`.
- Result: no new production-code failures were found in this pass; the previously stabilized smoke/live E2E paths stayed green and faster. Generated-artifact cleanup was the only required remediation.
- Cleanup/root checks: removed Flutter/Gradle generated caches plus frontend `node_modules` and `dist` after verification. Final `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` passed with 0 errors / 0 warnings.
- Not covered: iOS simulator/device build and physical-device audio output on Windows.
- QA report: `docs/qa/QA_2026-05-14_full_project_retest_after_mobile_stability.md`.

## 2026-05-14 Mobile End-To-End Retest And Stability Fixes

- Scope: continued the mobile QA/optimization pass from start to finish after the latest "run everything and fix problems" request.
- Fixes: Settings now keeps Download Library user-visible when session/controller busy state is set and reports explicit login/import/sync feedback; Android `app_smoke_test.dart` no longer overrides the real emulator viewport; shared app smoke keeps compact viewport coverage for widget tests only; `android_live_ui_e2e_test.dart` now has an explicit 120s timeout and shorter stable pumps.
- Mobile checks: `flutter pub get`, `flutter analyze --no-pub`, focused `settings_screen_test.dart`, full `flutter test --no-pub --concurrency=1 --timeout 90s --reporter expanded`, and `flutter build apk --debug --no-pub` passed. Full Flutter result: 187 tests passed.
- Android E2E: `app_smoke_test.dart` passed 2 scenarios on `emulator-5554`; `android_local_server_smoke_test.dart` passed the local FastAPI contract through `adb reverse` and `http://127.0.0.1:8765`; `android_live_ui_e2e_test.dart` passed real register/import/study/sync/reopen; `android_live_server_ui_test.dart` passed controller connect/login, live bundle import, real-card study, sync, and restart persistence.
- Issues found and fixed during the run: `app_smoke_test.dart` initially hung with `FlutterRenderer: Width is zero` after forced test viewport metrics on Android; `android_live_ui_e2e_test.dart` initially hit a 20s did-not-complete timeout from long fixed pumps plus real import/sync setup; one ADB session dropped and was recovered by relaunching `Pixel_API_35_QA`.
- Cleanup/root checks: removed generated `build/.cxx` and `.dart_tool/flutter_build` caches after APK verification; final `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` passed with 0 errors / 0 warnings.
- Not covered: iOS simulator/device build and physical-device audio output on Windows.
- QA report: `docs/qa/QA_2026-05-14_mobile_end_to_end_retest_stability.md`.

## 2026-05-14 Full Regression Android Live Recheck

- Scope: reran root quality gate, Web/Admin backend/frontend, Mobile Flutter, Android debug build, and Android emulator live E2E after the latest continue-testing request.
- Fixes: hardened `AuthApiClient.fetchServerInfo` against transient/manual-connection network failures, tightened Login manual-connection validation/keyboard handling, and stabilized the heavy Android live-server runtime test by syncing through the real sync engine instead of waiting on a fragile Settings toast/text update.
- Full local quality gate: `python scripts\run_local_quality_gate.py --install-frontend` passed after generated-artifact cleanup. Backend result: 160 pytest tests. Frontend result: lint/typecheck/Vitest/build passed with 53 tests / 8 files and 0 npm vulnerabilities. Mobile result: analyze, 187 Flutter tests, and debug APK build passed. APP clean check passed with 0 errors / 0 warnings.
- Android E2E: `flutter test integration_test\app_smoke_test.dart -d emulator-5554 --reporter compact` passed 2 scenarios. The live server suite using `scripts\run_android_live_e2e.ps1` passed `android_local_server_smoke_test.dart`, `android_live_ui_e2e_test.dart`, and `android_live_server_ui_test.dart` against `http://127.0.0.1:8765` through `adb reverse`.
- E2E server: temporary FastAPI runtime `<AI_WORK_TEMP>\full_regression_android_suite_20260514_011623`; server logs confirmed health, server info, auth, library version/manifest/bundle, sync full, sync push, and sync pull.
- Not covered: iOS simulator/device build and physical-device audio output on Windows.
- QA report: `docs/qa/QA_2026-05-14_full_regression_android_live_recheck.md`.

## 2026-05-14 Full Regression Robustness Recheck

- Scope: reran root checks, Web/Admin backend, Web/Admin frontend, Mobile Flutter tests, Android debug build, and Android app smoke fallback after the latest continue-testing request.
- Backend checks: `<AI_WORK_TEMP>\backend-venv\Scripts\python.exe -m pytest` from `APP/local_web_admin_server/backend` passed 160 tests.
- Frontend checks: `npm.cmd install`, `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test -- --run`, `npm.cmd run build`, and `npm.cmd audit --audit-level=moderate` passed. Vitest result was 53 tests / 8 files; audit reported 0 vulnerabilities.
- Mobile checks: `flutter pub get`, `flutter analyze`, `flutter test --concurrency=1 --timeout 90s --reporter compact`, and `flutter build apk --debug` passed. Flutter test result was 184 tests; Android debug APK generation passed.
- Android smoke: `flutter test integration_test\app_smoke_test.dart -d emulator-5554` still failed in this Windows setup with did-not-complete / `No tests were found`; `flutter drive --driver=test_driver\integration_test.dart --target=integration_test\app_smoke_test.dart -d emulator-5554 --no-pub --android-project-cache-dir "<AI_WORK_TEMP>\mobile_gradle_project_cache"` passed once after relaunching `Pixel_API_35_QA`. A later post-manifest rerun built the APK but the emulator disappeared from ADB during install.
- Fix verified by build: `android:enableOnBackInvokedCallback="true"` was added to the Android manifest to address Android 13+ back-dispatcher warnings seen during smoke.
- Cleanup/root checks: final generated cleanup dry-run was clean; `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` both passed with 0 errors / 0 warnings; `git diff --check` exited 0 with Git LF-to-CRLF notices only.
- Not covered: iOS simulator/device build on Windows and hosted GitHub Actions execution.
- QA report: `docs/qa/QA_2026-05-14_full_regression_robustness.md`.

## 2026-05-14 Full Stack Regression And Mobile Stability

- Scope: reran root checks, Web/Admin backend, Web/Admin frontend, Flutter mobile tests, Android debug build, and Android E2E after the continued full-test request.
- Fixes: added streamed mobile bundle download-to-file, installed a production fallback error widget with test-safe global handler restoration, and refreshed Card Edit pending sync count after save/restore without duplicate reads.
- Backend checks: `pip check`, `compileall`, and `pytest backend\tests -q` passed with 157 backend tests.
- Frontend checks: after rerunning `npm ci` with the temp npm cache to recover from a missing `node_modules` state in the synced folder, lint, typecheck, Vitest, audit, and build passed. Vitest result: 50 tests / 7 files; audit: 0 vulnerabilities.
- Mobile checks: `flutter pub get`, `flutter analyze`, and sequential `flutter test --no-pub --concurrency=1 --timeout 90s --reporter compact` passed with 184 tests.
- Android checks: E: synced-folder APK build failed with Gradle/Kotlin/D8 interruption and daemon connection reset, but the same source copied to `<LOCAL_TEMP>\mobile_app_build_20260514_000234` built a debug APK and passed app smoke, local server contract smoke, full live server UI E2E, and gated live UI E2E on `emulator-5554`.
- Cleanup/root hygiene: temporary FastAPI server stopped, emulator killed, stale E: Flutter/Gradle processes stopped, and generated-artifact cleanup was run after verification.
- Not covered: iOS build/simulator and physical-device audio output on Windows.
- QA report: `docs/qa/QA_2026-05-14_full_stack_regression_mobile_stability.md`.

## 2026-05-14 Full Local Quality Gate

- Scope: full start-to-finish verification after the latest robustness/performance hardening work; no APP code fixes were needed because the complete gate passed.
- Backend checks: `<AI_WORK_TEMP>\backend-qa-venv\Scripts\python.exe -m pytest` from `APP/local_web_admin_server/backend` passed 160 tests.
- Frontend checks: `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test`, and `npm.cmd run build` passed in the source frontend folder; Vitest result was 53 tests / 8 files.
- Mobile checks: `flutter pub get`, `flutter analyze`, `flutter test`, and `flutter build apk --debug` passed; Flutter result was 184 tests and Android debug APK generation passed.
- Root/local quality gate: `python scripts/check_template.py` and `python scripts/check_app_clean.py APP` passed with 0 errors / 0 warnings; `BACKEND_PYTHON=<backend-qa-venv python> python scripts/run_local_quality_gate.py` passed end-to-end.
- Not covered: iOS simulator/device build on Windows and hosted GitHub Actions execution.
- QA report: `docs/qa/QA_2026-05-14_full_quality_gate.md`.

## 2026-05-13 Top Suggested Optimization Implementation

- Scope: implemented the next Web/Admin optimization set covering admin session fail-closed writes, bounded rate-limit buckets, runtime limit diagnostics, frontend upload preflight, and CI quality-gate wiring.
- Backend checks: focused `python -m pytest tests/test_health.py tests/test_server_dashboard.py tests/test_w20_security.py` passed 20 tests; full `python -m pytest` passed 159 tests.
- Frontend checks: `npm.cmd install` reported dependencies up to date and 0 vulnerabilities; `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test -- --run`, and `npm.cmd run build` passed after fixing the preflight race/limit-source failures found during the first test run. Vitest result was 53 tests / 8 files.
- Cleanup/root checks: `python scripts\clean_app_generated.py --apply` initially surfaced locked Flutter `.dart_tool` files from older residual mobile test/build processes; after stopping those stale processes, cleanup passed and dry-run reported no generated APP artifacts. Final `python scripts\check_template.py` passed with 0 errors / 0 warnings; final `python scripts\check_app_clean.py APP` had 0 errors and 4 reviewed secret-shape warnings; final `git diff --check` exited 0 with Git LF-to-CRLF notices only.
- Not covered: GitHub Actions workflow execution in hosted CI and iOS/mobile builds on this Windows machine.
- QA report: `docs/qa/QA_2026-05-13_top5_optimization_implementation.md`.

## 2026-05-13 Deep Improvement Round 2 Implementation

- Scope: implemented and reverified backend upload/security limits, frontend request helpers, mobile bundle/sync/database hardening, and local QA tooling.
- Backend checks: `.\.venv\Scripts\python.exe -m pytest backend\tests -q` passed 157 tests from `APP/local_web_admin_server`; the temporary backend `.venv` was removed after verification.
- Frontend checks: `npm.cmd install` restored missing dependencies; `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test -- --run`, and `npm.cmd run build` passed. Vitest result was 50 tests / 7 files.
- Mobile checks: `flutter pub get` and `flutter analyze` passed; directory/focused grouped Flutter tests covered all 49 test files / 181 tests; `flutter build apk --debug` passed. A later one-shot aggregate `flutter test --reporter compact` run hit a transient Flutter tool `.dart_tool/package_config.json` lookup error, so grouped full-suite coverage is the recorded pass.
- Cleanup/root checks: the backend `.venv` created for testing was removed; `python scripts\check_template.py` passed with 0 errors / 0 warnings; `python scripts\check_app_clean.py APP` had 0 errors and 4 reviewed false-positive secret-shape warnings.
- QA reports: `docs/qa/QA_2026-05-13_deep_improvement_round2_implementation.md` and `docs/qa/QA_2026-05-13_next_10_optimization_findings.md`.

## 2026-05-13 Mobile Deeper Improvement Findings 10

- Scope: continued deep mobile audit after the entry-wiring and Android live UI QA work; no production code was changed.
- Findings recorded: 10 additional mobile improvement areas covering sync queue coalescing, durable pending-count truth, central sync triggers, SQLite indexes/migrations, Settings action ownership, streamed bundle downloads, batched learning content loading, user-safe failures, stale/corrupted copy surfaces, and iOS/audio/large-text/l10n QA gaps.
- Root checks: `python scripts\check_template.py` returned 0 errors and 1 existing warning for `APP/local_web_admin_server/frontend/node_modules/nwsapi/dist/lint.log`; `python scripts\check_app_clean.py APP` returned 0 errors and 358 existing generated-dependency/secret-shape warnings; doc diff whitespace check passed with Git LF-to-CRLF warnings only.
- QA report: `docs/qa/QA_2026-05-13_mobile_deeper_improvement_findings_10.md`.

## 2026-05-13 Mobile Entry Wiring And Delete Target Fix

- Scope: follow-up to deep mobile QA findings; fixed the production mobile entry wiring, current-card delete target, and live server UI E2E default gate.
- Mobile changes verified: `main.dart` now boots with SQLite-backed groups plus session/discovery storage; `FrenchVocabularyApp.userId` was removed; learning delete/remove actions now validate and mutate the currently visible card key; live server UI E2E now requires `E2E_MODE=1`.
- Mobile checks: `flutter analyze` passed; focused learning/recovery widget tests passed; full `flutter test` passed 169 tests; `flutter build apk --debug` passed and produced `build\app\outputs\flutter-apk\app-debug.apk`.
- Root checks: `python scripts/check_template.py` and `python scripts/check_app_clean.py APP` had 0 errors. Warnings remain for generated Flutter/Android build artifacts and pre-existing Web/Admin secret-shape matches in `admin.py` / `network_boundary.py`.
- Android E2E note: `flutter test integration_test/android_live_server_ui_test.dart` built/installed once after retry, but emulator/ADB became offline before app start; AVD relaunch attempts exited immediately. `flutter doctor -v` shows Android SDK/JDK/licenses are present; no missing Android dependency was identified.
- QA reports: `docs/qa/QA_2026-05-13_mobile_entry_wiring_delete_target.md` and `docs/qa/QA_2026-05-13_mobile_entry_followup_improvements.md`.

## 2026-05-13 Next Mobile Live Android UI

- Scope: continued `03_MOBILE_FLUTTER_QA_AND_OPTIMIZATION` with the planned next-round mobile live Android UI pass.
- Mobile fixes verified: login UI now rebuilds after manual server connection, Settings can perform real library download/import and manual sync, learning uses SQLite-backed group/card content by default, and familiarity persists through the active group repository.
- Mobile regression: `flutter analyze --no-pub` passed; full `flutter test --no-pub --concurrency=1 --timeout 90s --reporter expanded` passed 169 tests; `flutter build apk --debug --no-pub` passed.
- Android E2E: on `Pixel_API_35_QA` / `emulator-5554`, `app_smoke_test.dart` passed 2 tests; `android_local_server_smoke_test.dart` passed against `http://10.0.2.2:8765`; gated `android_live_ui_e2e_test.dart` passed with `E2E_MODE=1`; new `android_live_server_ui_test.dart` passed the full UI path: connect, login, download live library, study, sync, and restart.
- Server fixture: temporary FastAPI data dir `<AI_WORK_TEMP>\next_mobile_live_ui_20260513_213314` with active library `20260513T133315Z_02ac71ae` (3 groups / 6 cards).
- Root gates: final `python scripts\check_template.py` passed with 0 errors / 0 warnings; `git diff --check` passed with Git LF-to-CRLF warnings only; `python scripts\check_app_clean.py APP` had 0 errors and 2 pre-existing Web/Admin secret-shape warnings in `admin.py` and `network_boundary.py`.
- Cleanup: `flutter clean` removed generated mobile build output; `flutter pub get` restored Flutter metadata.
- Not verified: iOS build/simulator and physical-device audio output on this Windows machine.
- QA report: `docs/qa/QA_2026-05-13_next_mobile_live_android_ui.md`.

## 2026-05-13 Window 5 Live UI E2E And Build Fix

- Scope: continuation of `04_ANDROID_E2E_FINAL_QA_AND_OPTIMIZATION`, focused on Web/Admin validation build handoff, mobile real learning data wiring, Android live UI E2E, and final root hygiene.
- Backend: `.venv\Scripts\python.exe -m pip check`, `compileall`, and `pytest backend\tests -q` passed; full backend regression was 145 passed.
- Frontend: `npm.cmd ci`, lint, typecheck, Vitest, build, and audit passed; Vitest was 47 passed / 7 files and audit found 0 vulnerabilities.
- Mobile: `flutter analyze`, full `flutter test --concurrency=1 --timeout 60s --reporter expanded`, and `flutter build apk --debug` passed; Flutter tests were 169 passed.
- Android: `flutter drive --target=integration_test\android_live_ui_e2e_test.dart` passed on `emulator-5556` against `http://10.0.2.2:8765`; the test registered against the real server, downloaded/imported the live bundle, studied a real card, verified mastered persistence, synced, and reopened local state. `android_local_server_smoke_test.dart` also passed on the same emulator.
- Root gates: after generated cleanup, `python scripts/check_template.py`, `python scripts/check_app_clean.py APP`, and `git diff --check` passed. `git diff --check` printed LF-to-CRLF warnings only.
- Cleanup: stopped the temporary FastAPI server, killed the emulator, removed generated backend/frontend/mobile build artifacts and temp live-E2E data.
- QA report: `docs/qa/QA_2026-05-13_window5_live_ui_e2e_and_build_fix.md`.

## 2026-05-13 P1 Validation Build Contract

- Scope: Web/Admin Validation report to Build Library contract for saved import plans.
- Backend checks: focused `test_library_build_from_import_plan.py` plus import-plan validation persistence passed 4 tests; `python -m compileall -q backend\app backend\tests` passed; full backend `pytest backend\tests -q` passed 146 tests.
- Frontend checks: `npm.cmd ci`, `npm.cmd run lint`, `npm.cmd run typecheck`, focused Vitest for `importValidationBuildFlow.test.tsx` and `App.test.tsx`, full `npm.cmd run test`, `npm.cmd run build`, and `npm.cmd audit --audit-level=moderate` all passed. Full Vitest result was 49 passed / 7 files; audit found 0 vulnerabilities.
- Coverage added: build-from-plan reparses uploaded Excel, produces a bundle, rejects fresh duplicate validation errors, rejects missing source uploads, rejects ambiguous same-name uploads unless `stored_path` is present, and verifies the Validation button posts to `/api/library/build-from-import-plan` when `import_plan_id` is present. Frontend coverage also verifies stale build status is cleared when the report is refreshed.
- QA report: `docs/qa/QA_2026-05-13_P1_validation_build_contract.md`.

## 2026-05-13 Full Windows Android Regression Final

- Scope: backend, frontend, mobile Flutter, Android emulator smoke, and real Android-to-local-server HTTP contract smoke for `04_ANDROID_E2E_FINAL_QA_AND_OPTIMIZATION`.
- Root gates: `python scripts/check_template.py` and `python scripts/check_app_clean.py APP` passed with 0 errors / 0 warnings after generated cleanup; `git diff --check` passed with only Git LF-to-CRLF warning for `APP/mobile_app/pubspec.yaml`.
- Backend: `.venv\Scripts\python.exe -m pip check`, `compileall`, and `pytest backend\tests -q` passed; backend full regression was 142 passed.
- Frontend: after current focused tests were present, `npm.cmd ci`, lint, typecheck, Vitest, build, and audit passed; Vitest was 45 passed / 7 files, audit reported 0 vulnerabilities.
- Mobile: `flutter pub get`, `flutter analyze`, full `flutter test --concurrency=1 --timeout 60s --reporter expanded`, and `flutter build apk --debug` passed; Flutter tests were 168 passed.
- Android: created `Pixel_API_35_QA` Android 15/API 35 AVD; `flutter test integration_test` hit a DDS startup failure, so the verified path is `flutter drive --driver=test_driver\integration_test.dart`. `app_smoke_test.dart` and `android_local_server_smoke_test.dart` both passed on `emulator-5554`; the server smoke reached `http://10.0.2.2:8765` and covered health, server info, mobile auth, library version/manifest/bundle, and sync full.
- Follow-up after continued testing request: `flutter test integration_test\app_smoke_test.dart -d emulator-5554 --timeout 120s --reporter expanded` passed 2 tests, and `flutter test integration_test\android_local_server_smoke_test.dart -d emulator-5554 --dart-define=E2E_SERVER_URL=http://10.0.2.2:8765 --timeout 180s --reporter expanded` passed 1 real server contract test against active library `20260513T131534Z_d80d8b4b`; `flutter drive` remains a verified fallback if DDS fails again.
- Evidence: `docs/qa/QA_2026-05-13_window4_android_e2e_final.md` and `docs/qa/QA_2026-05-13_full_windows_android_regression_FINAL.md`.
- Not verified: iOS on Windows; full live UI journey for server URL entry/login/library import/restart/offline/recovery remains pending a guarded integration hook.

## 2026-05-13 Mobile M08-M24 Merge Verification Entry

- Scope: integrated `APP/mobile_app` state after merging the M08-M24 mobile module branches/worktrees into `master`.
- Merge-focused checks: `flutter test --no-pub --concurrency=1 test\features\mastered\mastered_cards_screen_test.dart test\features\settings\settings_screen_test.dart test\features\tests_fixtures\m22_tests_fixtures_test.dart --timeout 60s --reporter expanded` passed 14 tests covering M16 full-card re-rating, M20 translation settings in learning/search, and M22 fixture shape.
- Full mobile regression: `flutter analyze --no-pub` passed with no issues; `flutter test --no-pub --concurrency=1 --timeout 60s --reporter expanded` passed 166 tests.
- Android build check: first `flutter build apk --debug --no-pub` failed because generated Android plugin registrant metadata referenced plugins before native dependency metadata was refreshed. `flutter pub get` regenerated plugin metadata; the retry passed and produced `build\app\outputs\flutter-apk\app-debug.apk` with Java 8 deprecation warnings only.
- Hygiene: `flutter clean` removed generated build output, `flutter pub get` restored Flutter metadata, and final `python scripts/check_template.py`, `python scripts/check_app_clean.py APP`, and `git diff --check` passed. `git diff --check` only printed Git line-ending normalization warnings.
- iOS build check: not run on Windows because Xcode/iOS simulator are unavailable.
- QA report: `docs/qa/QA_2026-05-13_mobile_m08_m24_merge.md`.

## 2026-05-13 M24 Mobile Verification Entry

- Scope: `APP/mobile_app` M24 Explicitly Cancelled / Forbidden Features.
- Toolchain: Flutter is not on PATH. Commands were run through `C:\AI\flutter\bin\flutter.bat` / `C:\AI\flutter\bin\dart.bat`; `PUB_HOSTED_URL=https://pub.flutter-io.cn` and `FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn` were set after direct `pub.dev` resolution hit a socket error.
- Focused checks: `flutter test --no-pub --concurrency=1 test\app\m24_forbidden_features_test.dart` passed 7 tests covering the cancelled-feature registry, route guard fragments, forbidden dependency/import scan, direct familiarity-10 commit without dialog, and disabled audio without TTS fallback.
- Full mobile regression: `flutter analyze --no-pub` passed with no issues; `flutter test --no-pub --concurrency=1` passed 77 tests.
- Pseudo-real build check: `flutter build apk --debug --no-pub` passed and produced `build\app\outputs\flutter-apk\app-debug.apk`; the first successful build printed Kotlin incremental-cache daemon noise, so it was rerun and passed cleanly.
- Root hygiene: generated `build`, Kotlin error logs, and `.dart_tool/flutter_build` artifacts were removed after build verification; final `python scripts/check_template.py` and `python scripts/check_app_clean.py APP` passed with 0 errors / 0 warnings.
- iOS build check: not run on this Windows machine because Xcode/iOS simulator are unavailable.
- QA report: `docs/qa/QA_2026-05-13_M24_forbidden_features.md`.

## 2026-05-13 M10 Mobile Verification Entry

- Scope: `APP/mobile_app` M10 Flashcard Screen Layout, First Page, Second Page, fixed bottom familiarity buttons, and mock content repository stub.
- Added tests: `test/features/learning/flashcard_learning_screen_test.dart`.
- Toolchain: Flutter 3.41.9 / Dart 3.11.5 from `C:\AI\flutter`; `PUB_HOSTED_URL=https://pub.flutter-io.cn` and `FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`.
- Focused M10 checks: `flutter test --no-pub --concurrency=1 test\features\learning\flashcard_learning_screen_test.dart -r expanded` passed 4 tests covering compact first page, fixed familiarity bar, horizontal page swipe, no page dots, no dialog after tapping 10, hidden missing fields, disabled audio, image placeholder, and `initial_familiarity = 0` normalization to no selected rating.
- Adjacent mobile checks: M06 app shell tests passed 4 tests; M08 group home tests passed 5 tests.
- Full mobile regression: `flutter analyze --no-pub` passed with no issues; `flutter test --no-pub --concurrency=1 -r expanded` passed 74 tests.
- Android build check: `flutter build apk --debug --no-pub` completed and produced `build\app\outputs\flutter-apk\app-debug.apk`. Gradle emitted Kotlin daemon fallback/cache warnings about dependency sources under `<PUB_CACHE>` and the workspace under `<SYNCED_WORKSPACE_ROOT>`, but the build command exited successfully.
- Hygiene: `flutter clean` removed generated Flutter build output; generated Kotlin/Gradle error logs from the successful Android build were deleted; final `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` passed with 0 errors / 0 warnings.
- QA report: `docs/qa/QA_2026-05-13_M10_flashcard_layout.md`.

## 2026-05-13 M12 Mobile Verification Entry

- Scope: `APP/mobile_app` M12 Familiarity Buttons and Card Transition Animation.
- Added tests: `test/features/learning/learning_session_controller_test.dart` and `test/features/learning/learning_screen_test.dart`.
- Toolchain: Flutter 3.41.9 was run from `C:\AI\flutter\bin\flutter.bat` with `PUB_HOSTED_URL=https://pub.flutter-io.cn` and `FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`.
- Focused checks: `flutter test --no-pub --concurrency=1 test/features/learning/learning_session_controller_test.dart test/features/learning/learning_screen_test.dart --reporter expanded` passed 4 tests.
- Covered behavior in tests: regular queue inclusion and sorting, familiarity 10 commit, transition-time button lock, no score-10 confirmation dialog, fixed two-row bottom buttons, and rapid repeat tap protection.
- Full mobile regression: `flutter analyze --no-pub` passed with no issues; full `flutter test --no-pub --concurrency=1 --reporter expanded` passed 74 tests.
- Recheck fixes covered by tests: the default learning committer now persists through `UserStateRepository`, and `AppDatabase` resolves the platform database factory lazily so repository providers can be built in widget tests without sqflite FFI initialization.
- Non-Flutter checks: root template check passed before and after implementation; `check_app_clean.py APP` passed; `git diff --check` over modified tracked files passed with line-ending warnings only; forbidden M12 UI pattern scan found no production dialog/page-dot/TTS/template implementation in `APP/mobile_app/lib/features/learning`.
- Android build check: `flutter build apk --debug --no-pub` was attempted and failed inside Gradle/Kotlin daemon compilation for Android plugin dependencies in this Windows/synced-folder setup. This is recorded as a platform packaging blocker; analyzer and Flutter tests passed.
- QA report: `docs/qa/QA_2026-05-13_M12_familiarity_transition.md`.

## 2026-05-13 M09 Mobile Verification Entry

- Scope: `APP/mobile_app` M09 Learning Queue Engine.
- Added tests: `test/features/learning/learning_queue_engine_test.dart`.
- Mobile toolchain: Flutter is not on PATH. Final verification used `C:\AI\flutter\bin\flutter.bat` / `C:\AI\flutter\bin\dart.bat` after an older package config pointed to a missing `C:\flutter_sdk_m08_real` junction. `PUB_HOSTED_URL=https://pub.flutter-io.cn` was used for `flutter pub get`.
- Focused checks: `flutter test --no-pub test\features\learning\learning_queue_engine_test.dart --reporter expanded` passed 7 tests covering M09 inclusion filters, deterministic sorting, active-round immutability, a real SQLite snapshot-to-queue path, penultimate next-round preparation, preload window, and empty queue behavior.
- Full mobile regression: `dart format --set-exit-if-changed` passed for the M09 files; `flutter analyze --no-pub` passed with no issues; `flutter test --no-pub --concurrency=1 --reporter expanded` passed 77 tests; default `flutter test --no-pub --reporter expanded` passed 77 tests.
- Android build check: `flutter build apk --debug --no-pub` in the synced E: workspace reached Gradle but exited without producing an APK. Kotlin error logs pointed to an environment/cache root mismatch between plugin sources in the C: pub cache and the E: synced project root. Retrying with Kotlin incremental disabled through command environment still did not produce an APK. As a build pseudo-real check, `APP/mobile_app` was copied to `<LOCAL_TEMP>\m09_mobile_build_20260513144422`, `flutter pub get` passed there, and `flutter build apk --debug --no-pub` passed, producing `build\app\outputs\flutter-apk\app-debug.apk` at 157,583,935 bytes.
- Root hygiene: `python scripts/check_template.py` passed before implementation. Generated Flutter/Gradle artifacts from verification were cleaned, then `python scripts/check_app_clean.py APP` passed with 0 errors and 0 warnings.
- ECC note: project ECC resolver ran and returned `missing_registry` for this machine, so this pass used the session-provided Flutter/TDD skill instructions.
- QA report: `docs/qa/QA_2026-05-13_M09_learning_queue_engine.md`.
## 2026-05-13 M21 Mobile Verification Entry

- Scope: `APP/mobile_app` M21 Offline Mode, Session Expiry Lock, and Local Data Protection.
- Toolchain: commands ran through `C:\AI\flutter\bin\flutter.bat` / `dart.bat` with Flutter 3.41.9 and Dart 3.11.5.
- Focused checks: `flutter test --no-pub test\auth\session_app_controller_test.dart --reporter expanded` passed 7 tests covering unexpired offline study, 30-day expiry lock, manual connection, login token storage, manual logout lock/data preservation, sync-401 lock/data preservation, and app-state locked mapping. `flutter test --no-pub test\app\m06_app_shell_test.dart --reporter expanded` passed 6 tests covering locked-route blocking, no placeholder-login bypass, manual logout copy, and login/register routes.
- Full mobile regression: `dart format --set-exit-if-changed lib test` passed; `flutter analyze --no-pub` passed with no issues; `flutter test --no-pub --reporter expanded` passed 75 tests.
- Android build check: `flutter build apk --debug --no-pub` passed and generated `build\app\outputs\flutter-apk\app-debug.apk`; generated build artifacts were cleaned afterward so APP clean checks pass.
- Build fix verified: `APP/mobile_app/android/gradle.properties` sets `kotlin.incremental=false` to avoid Kotlin incremental cache failures when plugin sources are on `C:` and this worktree is on `E:`.
- Root checks: `python scripts\check_template.py` passed; `python scripts\check_app_clean.py APP` passed with 0 errors / 0 warnings; `git diff --check` passed with Git line-ending warnings only.
- QA report: `docs/qa/QA_2026-05-13_M21_offline_session_lock.md`.
## 2026-05-13 M03 Mobile Verification Entry

- Scope: `APP/mobile_app` M03 Server Discovery, Login, Sessions, and Device Limit, plus backend `server/info` registration-policy contract.
- Added tests: `test/auth/session_store_test.dart`, `test/auth/auth_api_client_test.dart`, `test/discovery/server_models_test.dart`, and `test/auth/session_app_controller_test.dart`.
- Mobile toolchain: Flutter is not on PATH; commands were run through `<FLUTTER_SDK>\bin\flutter.bat` because the discovered SDK path under `AI Work Temp` contains spaces that break Flutter native-assets hook execution.
- Completed mobile checks: `flutter analyze` passed with no issues; full `flutter test` passed with 63 tests.
- Completed backend checks: focused pytest for `backend\tests\test_health.py`, `backend\tests\test_auth.py`, and `backend\tests\test_w13_mobile_api.py` passed 27 tests using the existing verification venv.
- Real HTTP smoke: temporary Uvicorn on `127.0.0.1:18765` verified `/api/mobile/server/info`, mobile registration, session refresh, three active devices, fourth-device 403 limit rejection, and cleanup of the temporary data directory.
- Android build check: `flutter build apk --debug` was attempted and stopped before code compilation with `No Android SDK found. Try setting the ANDROID_HOME environment variable.`
- Root checks: `python scripts/check_template.py` passed; `python scripts/check_app_clean.py APP` passed with 0 errors and 0 warnings; `git diff --check -- APP/mobile_app APP/local_web_admin_server/backend/app/api/health.py APP/local_web_admin_server/backend/tests/test_health.py docs` exited 0 with existing line-ending warnings only.
- QA report: `docs/qa/QA_2026-05-13_M03_mobile_server_discovery_login_sessions.md`.

## 2026-05-13 M06 Mobile Verification Entry

- Scope: `APP/mobile_app` M06 App Shell, Navigation, Routing, and Global State.
- Toolchain: Flutter is not on PATH. Commands were run through `<FLUTTER_SDK>\bin\flutter.bat` / `<FLUTTER_SDK>\bin\dart.bat`; `PUB_HOSTED_URL=https://pub.flutter-io.cn` and `FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn` were set. The project uses the `sqlite3` hook configured to Windows `winsqlite3.dll`.
- Focused checks: `flutter test --no-pub --concurrency=1 test\app\m06_app_shell_test.dart` passed M06 shell/navigation tests covering required drawer destinations, global search/mastered/card-detail route traversal, learning exit sync attempt recording, locked-state learning block, and login/register route availability.
- Full mobile regression: `flutter pub get` passed; `dart format lib test` completed; `flutter analyze` passed with no issues; `flutter test --no-pub --concurrency=1` passed 70 tests.
- Root checks: `python scripts/check_template.py` passed and `python scripts/check_app_clean.py APP` passed with 0 errors / 0 warnings.
- Android build check: `flutter build apk --debug --no-pub` was attempted and stopped before code compilation with `No Android SDK found. Try setting the ANDROID_HOME environment variable.`
- iOS build check: not run on this Windows machine because Xcode/iOS simulator are unavailable.
- QA report: `docs/qa/QA_2026-05-13_M06_mobile_app_shell_navigation_state.md`.

## 2026-05-13 M05 Mobile Sync Verification Entry

- Scope: `APP/mobile_app` M05 User State Sync Engine.
- Toolchain: Flutter is not on PATH. Commands were run through `<FLUTTER_SDK>\bin\flutter.bat`; `PUB_HOSTED_URL=https://pub.flutter-io.cn` was used for offline dependency resolution.
- Focused checks: `flutter test --no-pub test\features\sync\user_state_sync_engine_test.dart` passed 8 tests covering pending restart retention, visibility/image draft timing, push/pull application, stale conflict pull resolution, local text-restore latest-wins, newer remote text override clearing a pending restore, local group-restore latest-wins, and offline retry retention.
- Full mobile regression: `flutter analyze --no-pub` passed; `flutter test --no-pub --concurrency=1 --reporter expanded` passed 70 tests; default parallel `flutter test --no-pub` passed 70 tests.
- Root checks: `python scripts/check_template.py` passed and `python scripts/check_app_clean.py APP` passed with 0 errors / 0 warnings.
- Android build check: `flutter build apk --debug --no-pub` was attempted and stopped before code compilation with `No Android SDK found. Try setting the ANDROID_HOME environment variable.`
- iOS build check: not run on this Windows machine because Xcode/iOS simulator are unavailable.
- QA report: `docs/qa/QA_2026-05-13_M05_user_state_sync_engine.md`.

## 2026-05-13 M00 Mobile Verification Entry

- Scope: `APP/mobile_app` M00 Flutter project setup, package baseline, directory layout, and runnable mock/local app baseline.
- Toolchain: Flutter is not on PATH. Commands were run with `C:\flutter_codex_sdk\bin\flutter.bat` and `C:\flutter_codex_sdk\bin\dart.bat`; this no-space junction is required because the original SDK path under `AI Work Temp` contains spaces that can break Flutter native-assets hook execution. `PUB_HOSTED_URL=https://pub.flutter-io.cn` and `FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn` were set.
- Completed checks: `flutter pub get` passed; `dart format --set-exit-if-changed .` passed and changed 0 files; `flutter analyze` passed with no issues; full `flutter test --reporter expanded` passed 65 tests.
- Fixes made during verification: removed a duplicate Android `MainActivity` under the stale `mobile_app` package; normalized iOS `CFBundleName`; kept required empty M00 directories via `.gitkeep`; corrected M06 shell tests to start at `/` when asserting the ready home shell.
- Android build check: `flutter build apk --debug` was attempted and stopped before code compilation with `No Android SDK found. Try setting the ANDROID_HOME environment variable.` `flutter doctor -v` confirms the Android SDK is absent, and `java -version` is not available.
- iOS build check: not run on this Windows machine because Xcode/iOS simulator are unavailable.
- Environment cleanup: stale Flutter lock/background test processes were cleared, and generated Flutter artifacts (`.dart_tool`, `build`, `.flutter-plugins-dependencies`, generated plugin registrants, local.properties, generated xcconfig/export files) were removed after verification.
- QA report: `docs/qa/QA_2026-05-13_M00_mobile_project_setup.md`.

## 2026-05-13 M08 Mobile Verification Entry

- Scope: `APP/mobile_app` M08 Group List / Home Dashboard.
- Added tests: `test/features/groups/group_progress_calculator_test.dart`, `test/features/groups/group_list_controller_test.dart`, and `test/features/groups/group_home_screen_test.dart`.
- Mobile toolchain: Flutter is not on PATH. Commands were run through `C:\flutter_sdk_m08_real\bin\flutter.bat` because the original SDK path under `AI Work Temp` contains spaces that break Flutter native-assets hook execution. `PUB_HOSTED_URL=https://pub.flutter-io.cn` was set for Flutter commands.
- Completed mobile checks: `flutter pub get` passed; `flutter analyze` passed with no issues; focused M08 split tests passed 11 tests total; M06/app-shell adjacent regression passed 5 tests; full `flutter test` passed with 70 tests.
- Recheck fix covered by tests: `GroupListController` now ignores completion after dispose and ignores stale older loads after a newer load starts.
- Environment fix covered by full regression: `pubspec.yaml` configures the `sqlite3` hook to use Windows `winsqlite3.dll` for tests, avoiding a GitHub native DLL download timeout.
- Foundation-layer recheck fix covered by full regression: restored model exports, mobile API DTOs, SQLite wrapper/schema, and repository/service compatibility after a synced-in earlier state caused analyzer failures across M02/M03/M05/M08.
- Pseudo-real UI check: `group_home_screen_test.dart` sets a 390 x 844 portrait viewport and asserts no Flutter overflow errors while rendering the dashboard.
- Android build check: `flutter build apk --debug` was attempted and stopped before code compilation with `No Android SDK found. Try setting the ANDROID_HOME environment variable.`
- Alternate build checks: `flutter build bundle --debug` hit the same Android SDK/native-assets blocker; `flutter build web --debug` reported the project is not configured for web.
- Root checks: `python scripts/check_template.py` passed before implementation; final root/app-clean checks are recorded in the M08 QA report.
- QA report: `docs/qa/QA_2026-05-13_M08_group_home_dashboard.md`.

## 2026-05-13 M01 Verification Entry

- M01 focused Flutter tests: `flutter test --no-pub --concurrency=1 test\data\models\content_models_test.dart test\data\models\user_state_models_test.dart test\data\api\mobile_contracts_test.dart` from `APP/mobile_app` using the no-space Flutter SDK junction -> 15 passed.
- Mobile full regression: `flutter analyze --no-pub` -> no issues; `flutter test --no-pub --concurrency=1` -> 63 passed.
- Backend contract overlap: `<AI_WORK_TEMP>\venv_verify_local_web_admin\Scripts\python.exe -m pytest backend\tests\test_w13_mobile_api.py backend\tests\test_sync.py` from `APP/local_web_admin_server` -> 16 passed.
- Recheck fix: mobile `LibraryManifestResponse` now accepts W13 active-library fallback manifests with `generated_at`, missing `bundle_size_bytes`, and missing `content_database`.
- Android debug build attempted: `flutter build apk --debug --no-pub` stopped before compilation with `No Android SDK found`; `ANDROID_HOME`/`ANDROID_SDK_ROOT` were empty and `flutter doctor -v` confirmed no Android SDK.
- Dependency/network note: `flutter pub get` could not reach pub.dev, so mobile verification used the existing lock/cache with `--no-pub`.
- Root hygiene: final `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` -> 0 errors / 0 warnings; `git diff --check` -> no whitespace errors, only existing docs line-ending warnings.
- QA report: `docs/qa/QA_2026-05-13_M01_mobile_domain_contracts.md`.

## 2026-05-12 W16 Continued Deep Recheck Entry

- Finding fixed: long installer log filenames in the Logs side panel could collide with size/date text; `installer-log-list` now renders those rows in one column.
- Corrected real-data smoke: rebuild production frontend first, then start temporary Uvicorn, build an active library, create/login/sync a user, insert validation issue, add installer log, and verify Dashboard/Logs with local Chrome.
- Frontend post-fix regression: `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test`, `npm.cmd run build`, `npm.cmd audit --audit-level=moderate` -> passed; Vitest 33 passed; audit 0 vulnerabilities.
- Real-data Uvicorn + Chrome smoke on `127.0.0.1:19092` -> passed; verified active library counts/version, active device count, last sync, validation issue, runtime POST log entries, installer log summary, desktop/mobile screenshots, no console errors, no failed requests, no horizontal overflow, and installer filename stayed inside its panel.
- Backend post-fix checks: W16 focused pytest 6 passed; backend full pytest 142 passed; `python -m pip check` -> no broken requirements found.

## 2026-05-12 W20 Continuation Verification Entry

- W20 focused backend: `python -m pytest backend\tests\test_w20_security.py -q` from `APP/local_web_admin_server` using the temp web venv -> 5 passed.
- W20 focused plus dashboard logging regression: `python -m pytest backend\tests\test_w20_security.py backend\tests\test_server_dashboard.py::test_request_logging_includes_security_boundary_rejections -q` -> 6 passed.
- Backend full regression: `python -m pytest backend\tests -q` -> 138 passed.
- Backend sanity/security: `python -m compileall -q backend\app backend\tests`, `python -m pip check`, frontend debug scan, and backend/frontend secret-shape scan -> passed.
- Frontend clean temp-copy regression: `npm.cmd ci`, `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test`, `npm.cmd run build`, and `npm.cmd audit --audit-level=moderate` -> passed; Vitest 33 passed; audit 0 vulnerabilities.
- Real Uvicorn W20 HTTP smoke: temporary server verified health/server info, security headers, allowed/rejected CORS preflights with security headers, rejected public/wildcard origins, and final-library export `404` with `Cache-Control: no-store` on localhost.
- Remote-client pseudo-real smoke: TestClient with `192.168.1.23` verified mobile health/server info `200` while admin root/docs/library build/final-library export/validation/dashboard returned `403`.
- Headless Chrome + Vite Settings smoke: real frontend and backend showed W20 boundary, admin access, mobile API access, public internet disabled, rejected CORS, and no runtime/CDP errors.

## 2026-05-12 W16 Verification Entry

- W16 focused backend: `python -m pytest backend\tests\test_server_dashboard.py -q` from `APP/local_web_admin_server` using the temp web venv -> 6 passed.
- W16 adjacent backend: `python -m pytest backend\tests\test_server_dashboard.py backend\tests\test_w20_security.py backend\tests\test_backups.py -q` -> 14 passed.
- Backend full regression: `python -m pytest backend\tests -q` from `APP/local_web_admin_server` -> 137 passed.
- Backend sanity: `python -m compileall -q backend\app backend\tests` and `python -m pip check` -> passed.
- Frontend regression: `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test`, `npm.cmd run build`, and `npm.cmd audit --audit-level=moderate` -> passed; Vitest 33 passed; audit 0 vulnerabilities.
- Real Uvicorn + Chrome W16 smoke: temporary server verified `/api/health`, `/api/server/dashboard`, `/api/server/logs`, desktop dashboard, desktop logs, 390px mobile dashboard, screenshots, no console errors, no failed requests, and no horizontal overflow.
- Root hygiene: `python scripts\check_template.py` -> 0 errors / 0 warnings; `python scripts\check_app_clean.py APP` -> 0 errors / 0 warnings; `git diff --check` -> no whitespace errors, with existing Git line-ending warnings only.
- QA report: `docs/qa/QA_2026-05-12_W16_server_dashboard_logs.md`.

## 2026-05-12 W18 Verification Entry

- W18 focused backend: `python -m pytest backend\tests\test_backups.py -q` from `APP/local_web_admin_server` using the temp web venv -> 8 passed. Coverage includes create/status/download, restore confirmation, user/settings restore, path traversal rejection, localhost-only admin guard, no partial ZIP publication on archive failure, restore rollback on apply failure, invalid manifest rejection, and `settings/` runtime directory initialization.
- Backend full regression: `python -m pytest backend\tests -q` from `APP/local_web_admin_server` using the temp web venv -> 142 passed.
- Backend sanity: `python -m compileall -q backend\app` and `python -m pip check` using the temp web venv -> passed.
- Frontend clean temp-copy regression from `<AI_WORK_TEMP>\frontend-w18-test`: `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test`, `npm.cmd run build`, and `npm.cmd audit --audit-level=moderate` -> all passed; Vitest 33 passed; audit found 0 vulnerabilities.
- Real Uvicorn W18 smoke: temporary server on `127.0.0.1` created a backup, downloaded the ZIP, rejected wrong confirmation, rejected invalid manifest without state mutation, restored through multipart `/api/backups/restore`, and verified user state plus `settings/local.json` and `import_plans/daily.json` returned to the backed-up values.
- Browser W18 QA: real Chrome + Vite dev + real FastAPI verified the Backups navigation, backup create success, generated ZIP download, restore button disabled before exact confirmation, invalid ZIP error alert, valid backup restore success, desktop screenshot, mobile 390px screenshot, no horizontal overflow, no unexpected console errors, and no unexpected network failures.
- Root hygiene: `python scripts/check_template.py` and `python scripts/check_app_clean.py APP` -> 0 errors / 0 warnings; `git diff --check` exited 0 with Git line-ending normalization warnings only.
- QA report: `docs/qa/QA_2026-05-12_W18_backup_restore.md`.

## 2026-05-12 W20 Verification Entry

- W20 focused backend: `python -m pytest APP\local_web_admin_server\backend\tests\test_w20_security.py -q` using temp venv -> 4 passed.
- W20 adjacent backend: health/admin/auth/mobile/sync focused set -> 44 passed; after backup/dashboard boundary adjustments, W20+backup+dashboard focused set -> 12 passed.
- Backend full regression: `python -m pytest APP\local_web_admin_server\backend\tests -q` using temp venv -> 135 passed.
- Backend sanity: `python -m compileall -q APP\local_web_admin_server\backend\app APP\local_web_admin_server\backend\tests` and `python -m pip check` -> passed.
- Frontend clean temp-copy regression: `npm.cmd ci`, lint, typecheck, Vitest, build, and audit -> all passed; Vitest 31 passed; audit 0 vulnerabilities.
- Real Uvicorn W20 smoke: temporary server verified `/api/health`, `/api/mobile/health`, `/docs`, security headers, restricted CORS allow/reject behavior, `public_internet=disabled`, and rejected public/wildcard CORS origins.
- QA report: `docs/qa/QA_2026-05-12_W20_security_boundaries.md`.

## 2026-05-12 W17 Verification Entry

- W17 focused tests were written before implementation for missing active-library export and a successful built-library workbook export.
- Final backend verification used a clean temp venv because the synced workspace-local `.venv` was corrupted during install (`httpx.exe` / `pyvenv.cfg` missing).
- Dependency check: `pip check` in the temp venv -> no broken requirements.
- W17/W12/W09 backend coverage set: `pytest backend\tests\test_library_exports.py backend\tests\test_library_build.py backend\tests\test_import_plan_service.py backend\tests\test_import_plan_api.py -q` -> 25 passed.
- Backend full regression: `pytest -q` from `APP/local_web_admin_server` -> 135 passed.
- Frontend regression: `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test`, `npm.cmd run build`, and `npm.cmd audit --audit-level=moderate` -> passed; Vitest 31 passed; audit 0 vulnerabilities.
- Real Uvicorn W17 HTTP smoke passed final-library no-active 404, Import Plan XLSX export, library build, health active version, and Final Library XLSX workbook assertions.
- Browser smoke passed with temp Vite + temp backend + local Chrome: export link appeared, click downloaded a valid `.xlsx`, and desktop/mobile checks found no console/page/network errors or horizontal overflow.
- Root hygiene for this W17 turn: `python scripts\check_template.py` -> 0 errors / 0 warnings; `python scripts\check_app_clean.py APP` -> 0 errors / 0 warnings; `git diff --check` -> no whitespace errors, with existing Git line-ending warnings only.
- QA report: `docs/qa/QA_2026-05-12_W17_exports.md`.

## 2026-05-12 W19 Verification Entry

- W19 adds generated demo fixtures instead of binary fixture files: `backend/tests/fixtures/w19_demo_data.py` writes two real `.xlsx` files, media files, an intentional duplicate import plan, and a fixed import plan into pytest/temp runtime directories.
- W19 continuation recheck tightened the demo fixture so parser validation emits only the two intentional demo warnings: one missing audio reference and one missing image reference. Non-intentional example audio references are generated with matching fixture media files.
- W19 focused pytest: `python -m pytest backend\tests\test_w19_demo_data.py -q` from `APP/local_web_admin_server` -> 3 passed, including exact warning-count assertions.
- W19 backend coverage set: parser + validation + library build + auth/device + sync + W19 demo flow -> 57 passed.
- Backend full regression after continuation fix: `python -m pytest -q` from `APP/local_web_admin_server` using temp venv -> 138 passed.
- Frontend clean temp-copy regression: `npm.cmd ci`, lint, typecheck, Vitest, build, and audit -> all passed; Vitest 33 passed; audit 0 vulnerabilities.
- Real HTTP W19 smoke: temporary Uvicorn verified generated demo data build, auth registration, 3-device limit, sync push/pull latest-wins, mobile bundle download, and downloaded `content.sqlite` content.
- QA report: `docs/qa/QA_2026-05-12_W19_tests_fixtures_demo_data.md`.

## 2026-05-12 Local Web/Admin Final Recheck Entry

- Fix from recheck: production frontend build no longer depends on stable `frontend/node_modules` inside the synced workspace. `build_frontend_prod.ps1` tries local `node_modules` first, then falls back to an isolated temp workspace and copies only `frontend/dist` back.
- Fix from recheck: import plans created by `/api/import-plans` are now mirrored into SQLite `import_plans`, so `/api/validation/report` accepts the created `import_plan_id`.
- Backend full regression: `python -m pytest` from `APP/local_web_admin_server` -> 112 passed.
- Frontend temp-copy regression: `npm ci`, lint, typecheck, Vitest 27, build, audit -> all passed; 0 vulnerabilities.
- Real HTTP smoke: temporary `python -m backend.app` verified health/server info, SPA/static assets, auth, admin users, import plan export, Excel/resource upload, validation report, library build, mobile bundle, and sync push/pull.
- Start script smoke: from no `frontend/dist` and no `frontend/node_modules`, `start_local_web_admin.bat --prod --no-browser --no-pause` built via temp helper and served `/api/health` and `/`.
- QA report: `docs/qa/QA_2026-05-12_local_web_admin_final_recheck.md`.

## 2026-05-12 W10 Final Deep Recheck Entry

- W10 check plan: static risk review, focused validation tests, full backend regression, full frontend lint/typecheck/Vitest/build, production FastAPI/Uvicorn smoke, cleanup, and root hygiene.
- Fix from recheck: unknown `import_plan_id` on `/api/validation/report` now returns `400` instead of a SQLite foreign-key `500`.
- Fix from recheck: installer log names include a short GUID suffix and the Windows script test filters to the matching unknown-option failure log.
- Added/expanded tests: unknown import plan `400`; warning-only filter preserves the full-report build gate while showing only filtered issues.
- W10 focused backend: `python -m pytest APP\local_web_admin_server\backend\tests\test_validation_reports.py -q` -> 8 passed.
- Backend full regression: `python -m pytest` from `APP/local_web_admin_server` -> 111 passed.
- Frontend regression: `npm.cmd install`, lint, typecheck, Vitest, build -> all passed; Vitest 27 passed.
- Real HTTP smoke: production `frontend/dist` served by temporary Uvicorn verified `/api/health`, `/`, JS asset, empty report, missing import plan `400`, report POST, persisted duplicate group boundaries, warning-only GET/CSV, and full-report build gate.
- Root hygiene: `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` -> 0 errors, 0 warnings.
- QA report: `docs/qa/QA_2026-05-12_W10_validation_report.md`.

## 2026-05-12 W12 Second Deep Recheck Entry

- W12 check plan: spec matrix, version/hash static review, focused W12 tests, real `uvicorn` HTTP smoke, backend full regression, frontend clean-copy regression, dependency/compile checks, and root hygiene.
- Fix from recheck: library version hash now includes high-resolution build time and processed media checksums, preventing same-second rebuilds or same-path media byte changes from leaving the visible library version unchanged.
- Added tests: same-second same-payload rebuild changes version; same-second media-byte change changes both version and bundle SHA256.
- W12 focused backend: `python -m pytest APP\local_web_admin_server\backend\tests\test_library_build.py -q` -> 11 passed.
- W12/W13 contract overlap: `python -m pytest APP\local_web_admin_server\backend\tests\test_w13_mobile_api.py APP\local_web_admin_server\backend\tests\test_library_build.py -q` -> 18 passed.
- Backend full regression: `python -m pytest APP\local_web_admin_server\backend\tests -q` -> 110 passed.
- Real HTTP smoke: temporary `uvicorn` on `127.0.0.1` verified register, build, version, mobile manifest, mobile bundle download, zip checksum, content DB counts, no user tables in content, media-byte rebuild version change, validation block `409`, and unsafe path block `400`.
- Frontend clean-copy regression from `%TEMP%\french_vocab_w12_recheck_frontend_*`: `npm.cmd ci`, lint, typecheck, Vitest 27, build, audit -> all passed; 0 vulnerabilities.
- Root hygiene: `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` -> 0 errors, 0 warnings.
- QA report: `docs/qa/QA_2026-05-12_W12_library_build.md`.

## 2026-05-12 W15 Deep Recheck Entry

- W15 check plan: spec matrix, static admin API/service/repository/UI review, security scan, focused W15 tests, full backend/frontend regression, production FastAPI + Playwright browser smoke, and root hygiene.
- Fix from recheck: Users active device count now counts only devices with an unrevoked, unexpired session, matching the Devices page active/inactive semantics.
- Added tests: non-local admin route `403`, expired-session active device count, edit display name, and deactivate account UI flow.
- Backend focused: `<AI_WORK_TEMP>\venv-web\Scripts\python.exe -m pytest APP/local_web_admin_server/backend/tests/test_admin_management.py -q` -> 8 passed.
- Backend full: `<AI_WORK_TEMP>\venv-web\Scripts\python.exe -m pytest` -> 103 passed.
- Frontend: `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test`, `npm.cmd run build`, `npm.cmd audit --audit-level=moderate` -> all passed; Vitest 26 passed; 0 vulnerabilities.
- Browser smoke: production-built frontend served by temporary FastAPI on `127.0.0.1:18766`; Playwright + local Chrome verified create user, edit display name, reset password without visible password echo, mobile registration off/on, device force logout, desktop and 390px mobile layouts, no console errors, no failed requests, no 4xx/5xx app responses, and no horizontal overflow.
- QA report: `docs/qa/QA_2026-05-12_W15_user_device_management.md`.

## 2026-05-12 W09 Deep Recheck Entry

- W09 check plan: spec/code review, backend focused tests, frontend component tests, real FastAPI HTTP smoke, Vite + EdgeCore/Playwright browser E2E, API/browser XLSX open checks, full backend/frontend regression, root hygiene.
- W09 focused backend: `python -m pytest backend\tests\test_import_plan_service.py backend\tests\test_import_plan_api.py` from `APP/local_web_admin_server` -> 12 passed.
- W09 + validation/database targeted regression: `test_validation_reports.py`, `test_database.py`, `test_import_plan_service.py`, `test_import_plan_api.py` -> 27 passed.
- Backend full regression: `python -m pytest backend\tests` from `APP/local_web_admin_server` -> 110 passed.
- Frontend clean-copy regression from `%TEMP%\french-vocab-frontend-w09-e2e`: `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test`, `npm.cmd run build` -> all passed; Vitest 27 passed.
- Real HTTP smoke: temporary `uvicorn` on `127.0.0.1:8765` with temp data dir verified create/load/export JSON/export XLSX/import JSON/duplicate/delete, plus API workbook open with `openpyxl`.
- Browser E2E: temporary Vite on `127.0.0.1:5173` + EdgeCore/Playwright verified save/load/update/duplicate/download JSON/download XLSX/import JSON/delete, desktop/mobile screenshots, no app console errors, no unhandled network failures; DELETE response explicitly asserted 204.
- Edge recheck: real HTTP and browser E2E verified the 120-character plan-name duplicate edge case; generated copy names remain within the 120-character limit and exported JSON/XLSX stay consistent.
- Browser export integrity: downloaded JSON and XLSX opened and matched on plan id/name with `openpyxl`.
- Root hygiene: `python scripts/check_template.py` and `python scripts/check_app_clean.py APP` -> 0 errors, 0 warnings.
- QA report: `docs/qa/QA_2026-05-12_W09_import_plans.md`.

## 2026-05-12 W08 Deep Recheck Entry

- W08 deep recheck plan: spec/test coverage review, backend full regression, frontend clean-copy regression, browser pseudo-real drag/drop smoke, static/debug/secret scans, cleanup, root hygiene.
- Backend clean venv regression: `python -m pytest` from `APP/local_web_admin_server` -> 101 passed after adding missing `0003_validation_issue_group_metadata.sql` schema-history marker.
- Frontend clean-copy regression from `%TEMP%\french_vocab_w08_recheck_frontend`: `npm.cmd install`, `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test -- --reporter=dot`, `npm.cmd run build`, `npm.cmd audit --audit-level=moderate` -> all passed; Vitest 25 passed; 0 vulnerabilities.
- Browser pseudo-real smoke: Vite preview + Playwright + local Chrome verified Excel upload mock, drag Animals into Group 1, duplicate `card_key` block, cross-group sheet reuse, delete group confirmation, mobile 390x844 overflow check, and no console/network errors.
- Fixes from recheck: usage badges now distinguish same-named groups as `Group N: name`; migration history now includes explicit 0003 marker.
- Second audit after user recheck request: backend clean venv full pytest -> 105 passed; frontend clean-copy lint/typecheck/test/build/audit -> all passed, Vitest 26 passed; browser real-backend pseudo-real test used a generated `.xlsx`, real `/api/import/excel-files`, Vite dev proxy, and local Chrome to verify drag/drop, duplicate block, reorder, cross-group copy, delete confirmation, screenshots, and mobile overflow 0.
- QA report: `docs/qa/QA_2026-05-12_W08_import_plan_builder.md`.

## 2026-05-12 W12 Deep Verification Entry

- W12 focused backend: `python -m pytest APP\local_web_admin_server\backend\tests\test_library_build.py -q` -> 9 passed, including rebuild cleanup of removed groups and group-specific user state.
- W12/W13 contract overlap: `python -m pytest APP\local_web_admin_server\backend\tests\test_w13_mobile_api.py APP\local_web_admin_server\backend\tests\test_library_build.py -q` -> 16 passed.
- Database/validation regression: `python -m pytest APP\local_web_admin_server\backend\tests\test_database.py APP\local_web_admin_server\backend\tests\test_validation_reports.py -q` -> 17 passed after fixing `validation_issues.group_id/group_name` in the baseline schema.
- Backend full regression: `python -m pytest APP\local_web_admin_server\backend\tests -q` -> 101 passed.
- Backend sanity: `python -m compileall -q APP\local_web_admin_server\backend\app` and `python -m pip check` -> passed.
- TestClient pseudo-real smoke: register, library build, Web/mobile manifest, mobile bundle download, zip SHA256 check, `content.sqlite` query, rebuild without a stale group, user-state preservation, validation block, and unsafe path block -> passed.
- Frontend clean-copy regression from `%TEMP%\french_vocab_w12_frontend_verify_*`: `npm.cmd ci`, `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test`, `npm.cmd run build`, `npm.cmd audit --audit-level=moderate` -> all passed; Vitest 25 passed; 0 vulnerabilities.
- QA report: `docs/qa/QA_2026-05-12_W12_library_build.md`.

## 2026-05-12 W15 Verification Entry

- Backend full regression: `<AI_WORK_TEMP>\venv-web\Scripts\python.exe -m pytest` -> 103 passed.
- Frontend regression from `APP/local_web_admin_server/frontend`: `npm.cmd install`, `npm.cmd run lint`, `npm.cmd run typecheck`, `npm.cmd run test`, `npm.cmd run build`, `npm.cmd audit --audit-level=moderate` -> all passed; Vitest 26 passed; 0 vulnerabilities.
- Browser smoke: temporary server on `http://127.0.0.1:18765`; Playwright + local Chrome verified Users page, create user, no password echo, Devices page, force logout, mobile viewport screenshot, and no console/network errors.
- Root hygiene: `python scripts/check_template.py` and `python scripts/check_app_clean.py APP` -> 0 errors, 0 warnings after removing generated `frontend/node_modules` and `frontend/dist`.
- QA report: `docs/qa/QA_2026-05-12_W15_user_device_management.md`.

用途：保存项目测试命令、回归策略、QA 结果入口。

## 常用命令

| 场景 | 命令 | 备注 |
|---|---|---|
| 模板结构检查 | `python scripts/check_template.py` | 根目录运行 |
| Windows 模板检查 | `python scripts/check_template.py` | 非 ECC |
| Windows ECC 检查 | `ECC_MENU.bat daily` | 首次使用先运行 `ECC_MENU.bat setup` |
| APP 干净检查 | `python scripts/check_app_clean.py APP` | 交付前 |
| Web 安装环境 | `cd APP/local_web_admin_server && install_local_web_env_robust.bat` | 管理员权限，写 log |
| Web installer check-only | `cd APP/local_web_admin_server && install_local_web_env_robust.bat --check-only --no-pause` | 不触发安装，不创建 `.venv` / `node_modules` |
| Web installer help smoke | `cd APP/local_web_admin_server && install_local_web_env_robust.bat --help` | 不触发安装，用于 BAT 参数解析 smoke |
| Web backend env | `cd APP/local_web_admin_server && python -m venv .venv && .\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt` | W00 后可用；交付前可删除 `.venv` 保持 APP clean |
| Web backend tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest` | 当前后端完整回归入口 |
| W02 server lifecycle tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_health.py` | Health/server info/mDNS fallback/API 404 |
| W03 database tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_database.py` | SQLite schema、migration idempotency、failed migration rollback、legacy checksum repair、legacy schema migration、repository separation |
| W04 auth tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_auth.py` | register/login/logout/refresh、password hash、3 active devices、concurrent device-limit race、registration setting、force logout |
| W06/W11 import upload tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_import_uploads.py` | Excel multi-upload、folder/ZIP resources、stable media paths、sha256、missing/unreferenced/invalid media issues、path traversal、失败请求不半落盘 |
| W07 parser tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_excel_parser.py backend\tests\test_health.py` | Excel parser、损坏 workbook validation issue、existing health smoke |
| W08 import plan builder tests | `cd APP/local_web_admin_server/frontend && npm.cmd run test -- --reporter=dot` | Drag/drop sheet mapping、same-sheet 防重、cross-group copy、group 内 duplicate `card_key`、sheet reorder；配合 `backend\tests\test_import_uploads.py` 验证 `card_key_references` |
| W09 import plan save/export tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_import_plan_service.py backend\tests\test_import_plan_api.py` | save/list/load/update/duplicate/delete、JSON import/export、Excel `.xlsx` export；前端配合 `npm.cmd run test` 覆盖 Import Plans 页面 |
| W10 validation report tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_validation_reports.py` | Duplicate `card_key` global/group checks、warning-only build gate、report filters、CSV export；前端配合 `npm.cmd run test` 覆盖 W10 页面 |
| W16 server dashboard/log tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_server_dashboard.py` | Server dashboard counts/URLs/build/sync/validation summary, runtime log tail, installer log summaries, redaction, request logging, security-boundary rejection logging |
| W17 final library export tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_library_exports.py backend\tests\test_library_build.py backend\tests\test_import_plan_service.py backend\tests\test_import_plan_api.py` | Final Library XLSX no-active-library 404、built-library workbook open/read、group sheets、fixed schema + source metadata、duplicate group sheet names、no user progress export；W09 Import Plan XLSX regression |
| W13 mobile API tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_w13_mobile_api.py backend\tests\test_sync.py` | Mobile auth aliases、protected library manifest/bundle、sync push/pull/full、latest-wins、invalid state rejection、session/device refresh |
| W14 sync engine tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_sync.py` | Sync push/pull/full、latest-wins、UTC timestamp normalization、invalid token、device binding、invalid timestamp/state rejection、session/device refresh |
| W19 demo fixtures/tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_w19_demo_data.py` | Generated demo Excel/media data、duplicate validation、fixed-plan build、auth/device limit、sync latest-wins |
| W20 security boundary tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_w20_security.py` | localhost-only admin surface、LAN mobile API、restricted CORS、security headers、hash-only credential storage |
| W21 future boundary tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_w21_future_boundaries.py` | local-only capability declaration、禁止 cloud/sharing/marketplace/public/payment routes、runtime storage path abstraction、sync store protocol |
| W01 Windows script tests | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m pytest backend\tests\test_windows_scripts.py` | installer/start help、check-only、unknown option、non-admin path、script safety scan、GUID log suffix、venv repair markers、BAT CRLF line endings |
| Web backend smoke | `cd APP/local_web_admin_server && .\.venv\Scripts\python.exe -m backend.app` | 打开 `/api/health` 与 `/api/server/info` 验证独立启动；host/port 用环境变量覆盖 |
| Web production start | `cd APP/local_web_admin_server && start_local_web_admin.bat --prod` | 从 FastAPI 提供 `frontend/dist`；缺 build 时会尝试用现有 `node_modules` 自动 build，否则明确失败并提示先安装 |
| Web production no-pause smoke | `cd APP/local_web_admin_server && start_local_web_admin.bat --prod --no-browser --no-pause` | 自动化 smoke 用；需另设测试 port 并访问 `/api/health` 与 `/` |
| Web dev start | `cd APP/local_web_admin_server && start_local_web_admin.bat --dev` | 分别启动 FastAPI reload 与 Vite dev server |
| Web start help smoke | `cd APP/local_web_admin_server && start_local_web_admin.bat --help` | 不启动 server，用于 BAT 参数解析 smoke |
| Web frontend install | `cd APP/local_web_admin_server/frontend && npm.cmd install` | PowerShell execution policy 下使用 `npm.cmd` |
| Web frontend lint | `cd APP/local_web_admin_server/frontend && npm.cmd run lint` | package scripts 完成后 |
| Web frontend typecheck | `cd APP/local_web_admin_server/frontend && npm.cmd run typecheck` | TypeScript 必跑 |
| Web frontend tests | `cd APP/local_web_admin_server/frontend && npm.cmd run test` | 覆盖 App shell、Import Library/W08 builder、W09 Import Plans 页面；后续模块继续补齐业务测试 |
| Web frontend build | `cd APP/local_web_admin_server/frontend && npm.cmd run build` | 交付前 |
| Mobile dependencies | `cd APP/mobile_app && flutter pub get` | M00 后 |
| Mobile analyze | `cd APP/mobile_app && flutter analyze` | 每轮 mobile 改动 |
| Mobile tests | `cd APP/mobile_app && flutter test` | M22 后完善 |
| Android debug build | `cd APP/mobile_app && flutter build apk --debug` | Android 兼容检查 |
| iOS simulator build | `cd APP/mobile_app && flutter build ios --simulator` | 需 macOS/Xcode |

## Web/Admin 必测点

- Excel 固定列校验：缺列、gender 错、initial_familiarity 越界。
- `card_key`：必须 `_fr`、全局重复、同 group 重复、同 source copied 到多 group 合法。
- 媒体匹配：图片/音频缺失 warning；非法媒体引用为 error；未被 Excel 引用的媒体为 info；不阻塞 build。
- Import Plan：W08 builder 需覆盖 sheet drag/drop、按钮添加替代路径、same source sheet 不能重复进同一 group、same source sheet 可复制到多个 groups、group name 默认/自定义、group 内 sheet reorder、duplicate `card_key` build readiness 阻断；W09 再覆盖 save/load/export JSON/export Excel。
- Library build：manifest、bundle、version、asset paths、counts。
- Auth：password hash、login/logout/refresh、3 active devices、existing-device re-login、force logout、30 天 session、`allow_mobile_registration`。
- Sync：push/pull/full、latest-wins、UTC timestamp normalization、unknown/archived card_key、invalid field/element/image/familiarity/timestamp/missing override rejection、request `device_id` binding、session/device refresh。
- Future reserve：`/api/server/info` 必须声明 `deployment_mode=local_only`；cloud/sharing/marketplace/public profile/payment/subscription routes 不得注册；storage path resolver 必须阻止 data dir 逃逸。
- UI：dashboard/status、drag/drop、validation table、users/devices/settings/logs。
- Server lifecycle：可配置 host/port、LAN URL/manual connection、mDNS best-effort、未知 `/api/*` JSON 404、root path admin UI fallback。
- Import intake：多个 Excel workbook 上传、sheet row count、folder/ZIP resource scan、folder upload 保留 `webkitRelativePath`、Excel filename/relative path 精确 media matching、stable `stored_path`、`sha256`、missing/unreferenced/invalid media issues、ZIP/path traversal 防护、失败请求不覆盖已有 stable media 且不留下半次导入。
- SQLite/W03：空库初始化、`schema_migrations`、所有 spec 表存在、migration 失败不留下 partial schema、legacy checksum repair、legacy auth schema 无数据丢失迁移、content/user state 分离、无效 `card_key` state FK 拒绝。

## Mobile 必测点

- 本地 SQLite import/merge：same card_key 保留 user state；missing card_key archived。
- Queue：familiarity sorting、mastered exclusion、group removal/global delete。
- Flashcard：First/Second Page、缺字段隐藏、缺 audio disabled、图片浏览。
- 手势冲突：audio tap 不 toggle；long press 不 tap；image vertical swipe 不 previous-card。
- 状态保存：评分时保存 familiarity/visibility/image index；未评分退出不持久化临时 visibility。
- Sync/offline：离线 pending、30 天过期锁定、re-login 后 sync。
- Settings：translation priority group > global > default both。
- Accessibility/performance：44dp touch target、semantic labels、60fps card transition。

## QA 报告

复杂验证写入 `docs/qa/QA_<date>_<scope>.md`。无法运行的命令必须说明原因和替代验证。

最新 W09 深度复查 QA 入口：`docs/qa/QA_2026-05-12_W09_import_plans.md`。

## 2026-05-12 W13 Final Verification Entry

- W13 focused backend: `python -m pytest APP\local_web_admin_server\backend\tests\test_w13_mobile_api.py -q` -> 7 passed.
- W13/sync overlap: `python -m pytest APP\local_web_admin_server\backend\tests\test_w13_mobile_api.py APP\local_web_admin_server\backend\tests\test_sync.py -q` -> 13 passed.
- Validation/database regression after persistence fix: `test_validation_reports.py` + `test_database.py` -> 17 passed.
- Backend full regression: `python -m pytest APP\local_web_admin_server\backend\tests -q` -> 101 passed.
- Frontend clean-copy regression: `npm ci`, `npm run lint`, `npm run typecheck`, `npm run test`, `npm run build`, `npm audit --audit-level=moderate` -> all passed; Vitest 22 passed; 0 vulnerabilities.
- Root hygiene: `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` -> 0 errors, 0 warnings.

## 2026-05-12 W12 Verification Entry

- W12 focused backend: `python -m pytest APP\local_web_admin_server\backend\tests\test_library_build.py -q` -> 8 passed.
- W12/W13 contract overlap: `python -m pytest APP\local_web_admin_server\backend\tests\test_w13_mobile_api.py APP\local_web_admin_server\backend\tests\test_library_build.py -q` -> 15 passed.
- Backend full regression: `python -m pytest APP\local_web_admin_server\backend\tests -q` -> 95 passed, 1 upstream deprecation warning.
- Frontend clean-copy regression: `npm ci`, `npm run lint`, `npm run typecheck`, `npm run test`, `npm run build`, `npm audit --audit-level=moderate` -> all passed; Vitest 22 passed; 0 vulnerabilities.
- Root hygiene: `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` -> 0 errors, 0 warnings.

## 2026-05-13 M04 Verification Entry

- Mobile dependency resolution: `cd APP/mobile_app && flutter pub get` with `PUB_HOSTED_URL=https://pub.flutter-io.cn` and `FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn` -> passed.
- Static analysis: `cd APP/mobile_app && flutter analyze` -> passed, no issues.
- M04 focused tests: `cd APP/mobile_app && flutter test --no-pub test\features\library_import --reporter expanded` -> 9 passed.
- Full mobile regression: `cd APP/mobile_app && flutter test --reporter expanded` -> 70 passed.
- Web/Admin bundle contract regression: temp venv under `../AI Work Temp/APP lang/`, then `python -m pytest APP\local_web_admin_server\backend\tests\test_w13_mobile_api.py APP\local_web_admin_server\backend\tests\test_library_build.py -q` -> 18 passed.
- Android debug build: `cd APP/mobile_app && flutter build apk --debug` -> blocked before compile by missing Android SDK / `ANDROID_HOME`.
- Root hygiene: `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` -> 0 errors, 0 warnings.

## 2026-05-13 Mobile Sync Pending P1 Verification Entry

- Implemented queue coalescing, pending queue indexes/migration dedupe, real pending-count reader, shared mobile sync coordinator, and pending-count refresh from learning/settings/recovery entry points.
- Focused regression: `cd APP/mobile_app && flutter test --no-pub --reporter expanded test\data\m02_repositories_test.dart test\features\sync\user_state_sync_engine_test.dart test\features\sync\mobile_sync_coordinator_test.dart` -> 19 passed.
- Static analysis: `cd APP/mobile_app && flutter analyze --no-pub` -> no issues.
- Full mobile regression: `cd APP/mobile_app && flutter test --no-pub --reporter expanded` -> 181 passed.
- Android debug build: `cd APP/mobile_app && flutter pub get && flutter build apk --debug --no-pub` -> passed; Java source/target 8 deprecation warnings only.
- Cleanup and root hygiene: `cd APP/mobile_app && flutter clean && flutter pub get`; `python scripts\check_template.py` -> 0 errors / 0 warnings; `python scripts\check_app_clean.py APP` -> 0 errors / 4 token-keyword warnings requiring human review.
- QA details and next 10 optimization opportunities: `docs/qa/QA_2026-05-13_mobile_sync_pending_p1_and_next_10.md`.

## 2026-05-13 Mobile Follow-up Optimizations Verification Entry

- Implemented follow-up optimizations: file-backed bundle download/import, Settings server action controller extraction, Card Edit pending-count refresh, non-fatal error reporting, release fallback `ErrorWidget`, Riverpod provider failure observer, and bootstrap partial-resource cleanup.
- Focused regression: `cd APP/mobile_app && flutter test --no-pub --reporter expanded test\features\settings\settings_screen_test.dart test\features\library_import\library_api_client_test.dart test\features\library_import\library_import_service_test.dart test\features\card_edit\card_edit_screen_test.dart test\app\app_bootstrap_test.dart` -> passed.
- Static analysis: `cd APP/mobile_app && flutter analyze --no-pub` -> no issues.
- Full mobile regression: `cd APP/mobile_app && flutter test --no-pub --reporter expanded` -> 184 passed.
- Android debug build: `cd APP/mobile_app && flutter build apk --debug --no-pub` -> passed; Java source/target 8 deprecation warnings only.
- Cleanup and root hygiene: `cd APP/mobile_app && flutter clean && flutter pub get`; generated `build/.cxx` and `.dart_tool/flutter_build` leftovers removed; `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` -> 0 errors / 0 warnings.
- QA details: `docs/qa/QA_2026-05-13_mobile_followup_optimizations_verification.md`.
