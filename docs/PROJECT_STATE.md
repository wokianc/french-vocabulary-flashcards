# docs/PROJECT_STATE.md

## 2026-05-14 Generated Artifact Cleanup And Slim Backup Policy

- Status: documented and tooled. `APP/` remains the software source root, but Flutter, Android, npm, Vite, pytest, and Python venv tooling can still create local generated directories inside the relevant app projects.
- Generated paths such as `APP/mobile_app/build/`, `APP/mobile_app/.dart_tool/`, `APP/mobile_app/android/.gradle/`, `APP/local_web_admin_server/frontend/node_modules/`, and `APP/local_web_admin_server/frontend/dist/` are not source or required backup content.
- `scripts/clean_app_generated.py` now includes Android `.gradle` output and reports target sizes during dry-run/apply cleanup.
- Added `scripts/backup_project_slim.ps1` for Windows backups that exclude generated dependency/build/cache folders by default.
- Added temp-run wrappers `scripts/run_frontend_temp.ps1`, `scripts/run_mobile_temp.ps1`, and `scripts/start_web_server_temp.ps1` so AI verification/server runs can keep npm, Pub, Gradle, Vite, and Flutter output under `../AI Work Temp/<current project folder>/` instead of source `APP/`.
- Backend `FRENCH_VOCAB_FRONTEND_DIST_DIR` lets the Web/Admin server serve a temp-built frontend `dist` outside `APP/local_web_admin_server/frontend/`.
- Long-lived rule: AI screenshots, long logs, temporary venvs, copied test worktrees, generated datasets, and one-off scripts must stay under `../AI Work Temp/<current project folder>/`; generated tool output inside `APP/` must be cleaned before handoff or backup.
- Guide: see `docs/GENERATED_ARTIFACTS_AND_BACKUP.md`.

## 2026-05-14 Backend Sync Restore Tombstones

- Status: implemented and verified for `APP/local_web_admin_server`.
- Backend sync now treats text override restore-default payloads (`override_text: null`) as delete tombstones instead of validation failures.
- Pull sync now emits delete/restore tombstones for text overrides and group removals so a second device can clear stale local overrides/removals.
- Latest-wins protection now considers these restore tombstones, preventing older text override or group removal pushes from reviving cleared state.
- Protected `/api/mobile/library/*` responses now include `Cache-Control: no-store`.
- Verification: Windows LAN server API probe passed the reachable/no-active-library/backend-boundary checks; backend sync focused tests passed 14 tests; W20 security passed 13 tests; backend core focused tests passed 59 tests; backend full regression passed 186 tests with 7 skipped; local live Uvicorn W19 active-library probe passed 11/11 restore-tombstone API checks; iPhone 17 Pro simulator app smoke passed 3 tests and the simulator was shut down.
- Residual: the already-running Windows server reports `library_version=not_built`; full Windows active-library download/import/sync needs an active library on that server and a process restart/reload to pick up the latest backend code.
- QA: see `docs/qa/QA_2026-05-14_backend_sync_restore_tombstones.md`.

## 2026-05-14 Mobile Progressive Card Loading Implementation

- Status: implemented and verified for `APP/mobile_app`.
- Learning now uses a staged current/next/next-next loading window. Queue entry loading returns first-page text shells first; the learning screen prepares current, next, and next-next First Page surface content before loading current-card deferred media and page 2 content.
- Media behavior: future cards do not preload audio, non-visible same-card images, or page 2-N content. Current cards load First Page deferred media first, including word audio and additional images, then page content in order.
- Release behavior: when current becomes last/previous, it is trimmed to First Page surface-visible content only; replaced last/previous content is fully released; leaving the learning page releases loaded learning card content.
- Code touched: `APP/mobile_app/lib/features/learning/domain/flashcard_content.dart`, `data/group_flashcard_content_repository.dart`, `application/learning_image_preloader.dart`, and `presentation/flashcard_learning_screen.dart`.
- Verification: mobile focused progressive tests passed; full `test/features/learning` passed 51 tests; `flutter analyze --no-pub` passed; full mobile `flutter test --no-pub --reporter expanded` passed 199 tests; `flutter build apk --debug --no-pub` passed; root template and APP clean checks passed with 0 errors / 0 warnings.
- QA: see `docs/qa/QA_2026-05-14_mobile_progressive_card_loading.md`.

## 2026-05-14 Backend Probe Round 2

- Status: completed a backend/internal next-round probe pass with 20 planned checks; UI polish was intentionally out of scope and no APP code changes were required by this pass.
- Verification: root template check and APP clean check passed with 0 errors / 0 warnings; Web/Admin focused backend batch passed 112 tests; Web/Admin full backend regression passed 184 tests with 7 skipped; mobile backend/internal focused batch passed 65 tests; mobile full Flutter suite passed 194 tests.
- Live server: `http://192.168.31.52:8765` passed health/info, unauthorized-request handling, registration/session/refresh/logout, sync pull/push rejection safety, and the 3-active-device cap with the fourth device rejected.
- Residual risk: the Windows server reports `has_active_library=false` / `library_version=not_built`, so live active-library download/import remains blocked until an active library is built or seeded on that server.
- Simulator cleanup: no iPhone simulator was opened in this backend-only round.
- QA: see `docs/qa/QA_2026-05-14_backend_probe_round2.md`.

## 2026-05-14 Mobile Backend Resilience, Live Server, and iOS Smoke

- Status: completed a mobile backend/internal resilience pass with the Windows LAN server available; UI polish was intentionally left out of scope.
- Fixes: `LibraryApiClient` and `HttpUserStateSyncApiClient` now convert socket/HTTP/TLS/handshake/IO failures and malformed successful JSON into typed app failures, and streamed bundle downloads clean partial files on stream failure.
- Verification: mobile analyze passed, new focused regression tests passed 8 tests, backend/internal focused batch passed 83 tests, full mobile suite passed 194 tests, iOS simulator build passed, and fallback iPhone 17 integration smoke passed 2 scenarios after `flutter drive` stalled on driver-extension availability.
- Live server: `http://192.168.31.52:8765` reached server info, registration/session/logout, library version, and sync endpoints. The server reported no active library, so live library download/import was not exercised; a synthetic sync push was rejected by the server because no content library/card exists.
- Cleanup: iPhone 17 simulator `CE612578-7E6F-4E52-992E-0D0EBE14B484` was shut down; root template check and APP clean check passed with 0 errors / 0 warnings. Diff whitespace check passed for touched APP files and the new QA report; broader doc diff still reports pre-existing trailing whitespace elsewhere in long-lived docs.
- QA: see `docs/qa/QA_2026-05-14_mobile_backend_resilience_live_ios.md`.

## 2026-05-14 Window 03 Mac Mobile iOS Learning UX Performance

- Status: completed the Mac/iOS executable pass for `Tests temp/03_MAC_MOBILE_IOS_LEARNING_UX_PERFORMANCE.md`; no APP production-code fixes were needed.
- Verification: root template check passed; mobile `flutter pub get` and `flutter analyze` passed in the source folder; task-03 focused Flutter batch passed 69 tests and full mobile suite passed 188 tests from a local temp copy; iOS simulator build passed; iPhone 17 `flutter drive` app smoke passed 3 integration tests.
- iOS visual evidence: screenshots were saved for standard iPhone 17 learning first page, iPhone 17e dashboard, iPhone 17 Pro Max dashboard, and standard iPhone 17 large Dynamic Type dashboard under `docs/qa/window03_ios17*.png`.
- Environment note: Flutter tests/builds were run from `/tmp/french_vocab_mobile_mac_test` because synced workspace `.dart_tool/hooks_runner` file locking timed out on Mac and contained stale Windows hook cache paths. Generated source-tree hook/build caches were cleaned.
- Residual risk: physical iPhone audio output, Mac-to-Windows LAN/mDNS task-04 handoff, complete hand-driven gesture matrix on every simulator class, and Android-on-Mac remain unverified in this pass.
- QA: see `docs/qa/QA_2026-05-14_window03_mac_mobile_ios_learning_ux_performance.md`.

## 2026-05-14 Window 04 Windows/Android Live Sync E2E Subset

- Status: completed the Windows/Android executable subset of `Tests temp/04_MAC_MOBILE_SERVER_SYNC_OFFLINE_E2E.md` after Window 01 and Window 02 were already green.
- Verification: full local quality gate passed with backend 191 pytest tests, frontend lint/typecheck/62 Vitest tests/build, mobile analyze/187 Flutter tests/debug APK build, and APP clean 0 errors / 0 warnings.
- Live E2E: temporary FastAPI server used W19 demo active library `20260514T042729Z_b6ffb664` (`w19-demo`, 6 cards / 3 groups). Android emulator `Pixel_API_35_QA` / `emulator-5554` passed `android_local_server_smoke_test.dart`, `android_live_ui_e2e_test.dart`, and `android_live_server_ui_test.dart` against `http://10.0.2.2:8765`.
- Behavior covered: Android-to-Windows health/info, registration/login, active library download/import, UI learning, local mastered-state persistence, sync full/push/pull paths, database reopen/offline persistence, and session-controller restart persistence.
- Safety result: plaintext server/runtime logs and recent Android logcat did not expose password/token/authorization values and did not show fatal app crashes in this pass.
- Cleanup: temporary server and emulator were stopped; Windows LAN URL for Mac/mobile handoff remains recorded at `Tests temp/runtime/windows_backend_server_url.txt`.
- Residual risk: iOS simulator/device, Mac-to-Windows LAN smoke, mDNS discovery, and physical-device audio output remain unverified on this Windows machine.
- QA: see `docs/qa/QA_2026-05-14_window04_windows_android_live_sync_e2e.md`.

## 2026-05-14 Window 01 Windows Web Server Security Stability Complete

- Status: completed every case in `Tests temp\01_WINDOWS_WEB_SERVER_SECURITY_STABILITY.md` for the Web/Admin backend/server surface, covering P0 security/auth/import/library/backup/sync/rate cases plus P1/P2 performance, DB, logging, HTTP, mDNS, fuzz, and documentation checks.
- Coverage added: backend tests now explicitly assert LAN/mobile vs localhost-admin boundaries, CORS origin-bank filtering, security headers and non-leaky error bodies, dashboard log redaction, auth device-limit partial-write resistance, hash-only credentials, malicious ZIP rollback, corrupt workbook isolation, active library bundle integrity, blocked-build preservation, restore bad-input rollback, sync mixed valid/invalid behavior, strict unknown sync entity rejection, timezone-normalized latest-wins, bounded rate-limit bucket storage, 1000-card build, repeated bundle cleanup, repeated backup growth, generic unknown public/cloud route 404s, and resource path-normalization fuzz cases.
- Fixes: `backend.app.services.server_logging` redacts cookie values plus csrf/access/refresh/generic token/password/authorization fields; resource ZIP uploads reject duplicate normalized member paths before extraction/commit; sync `changes` rejects unknown entity fields instead of silently ignoring them; sync push logs now include service-validation rejections so audit counts match API responses.
- No production change was needed for auth device limits, corrupt workbook isolation, library active-build preservation, invalid backup restore rollback, rate-limit bucket pruning, 1000-card build, repeated backups, dashboard truth, HTTP 404, mDNS failure, or path-normalization behavior beyond the listed fixes.
- Verification: focused new SYNC/RATE/PERF/BACK/HTTP/FUZZ set passed 13 tests; Window 01 backend gate passed 154 tests; full backend `pytest -q` passed 191 tests; final `python scripts\check_template.py`, `python scripts\check_app_clean.py APP`, and `git diff --check` passed with 0 root/app errors and only Git LF-to-CRLF notices.
- Residual risk: frontend/mobile gates and a real LAN device/server smoke were outside this Window 01 server checklist and were not rerun in this pass.
- QA: see `docs/qa/QA_2026-05-14_window01_windows_web_server_security_stability.md`.

## 2026-05-14 Full Quality Gate Generated Directory Fix

- Status: reran the full project quality gate and extra boundary-focused checks after the latest continue-testing request.
- Fix: `scripts/check_template.py` now skips controlled generated directories (`node_modules`, Flutter/Gradle build output, `.dart_tool`, etc.) when scanning APP for suspicious temporary/log files. This prevents normal build artifacts from failing the full quality gate.
- Verification: ECC machine resolution passed; `python -m compileall scripts/check_template.py`, root template check, APP clean check, and the full local quality gate passed. Full gate coverage was backend 160 pytest tests, frontend lint/typecheck/53 Vitest tests/build, mobile analyze/187 Flutter tests/debug APK build.
- Extra robustness checks: backend upload/backup/library-build/rate-limit focused suite passed 48 tests; frontend import/backup/navigation workflow suite passed 14 tests; mobile library import/sync/settings/learning focused suite passed 36 tests.
- Residual risk: iOS simulator/device and hosted GitHub Actions were not run from this Windows machine.
- QA: see `docs/qa/QA_2026-05-14_full_quality_gate_generated_dir_fix.md`.

## 2026-05-14 Full End-To-End Retest With Live Android E2E

- Status: completed another start-to-finish retest after the latest continue-testing request; no new APP production-code fixes were needed.
- Verification: root template check passed, backend full pytest passed 160 tests, frontend install/lint/typecheck/53 Vitest tests/build/audit passed, mobile `pub get`/analyze/187 Flutter tests/debug APK build passed, Android app smoke passed 2 scenarios, and Android live server E2E passed 3 targets.
- Live E2E: temporary FastAPI runtime `<AI_WORK_TEMP>\full_retest_live_e2e_20260514_081131` was reached through `adb reverse` at `http://127.0.0.1:18765`; `android_local_server_smoke_test.dart`, `android_live_ui_e2e_test.dart`, and `android_live_server_ui_test.dart` all passed on `emulator-5554`.
- Robustness result: connection, registration/login, active library download/import, learning-state write, sync push/pull/full, restart persistence, and cleanup paths stayed green without hangs.
- Cleanup: generated backend Python caches plus Flutter `.dart_tool`/`build` were removed after verification; final template check and APP clean check both had 0 errors / 0 warnings.
- QA: see `docs/qa/QA_2026-05-14_full_end_to_end_retest_live_e2e.md`.

## 2026-05-14 Full Project Retest After Mobile Stability Fixes

- Status: completed a full root/Web/Admin/Mobile/Android retest after the latest continue-testing request; no new production-code fixes were needed.
- Verification: local quality gate passed with backend 160 pytest tests, frontend lint/typecheck/53 Vitest tests/build, mobile analyze/187 Flutter tests/debug APK build, and APP clean check. Android emulator smoke and three live server E2E paths also passed on `emulator-5554`.
- Stability result: the recently fixed mobile smoke/live E2E paths stayed green; `android_live_ui_e2e_test.dart` completed in 9 seconds and `android_live_server_ui_test.dart` completed in 17 seconds in this run.
- Cleanup: generated Flutter/Gradle caches, frontend `node_modules`, and frontend `dist` were removed after verification; final root checks had 0 errors / 0 warnings.
- QA: see `docs/qa/QA_2026-05-14_full_project_retest_after_mobile_stability.md`.

## 2026-05-14 Mobile End-To-End Retest And Stability Fixes

- Status: completed another mobile start-to-finish regression and Android live E2E pass, fixing the failures found during the run.
- Mobile fixes: Settings server actions now provide explicit Download Library/manual sync feedback and do not hide the library download action behind unrelated session busy state; app smoke separates widget compact-viewport coverage from real-emulator viewport behavior; live UI E2E uses an explicit long timeout and shorter pump loop.
- Verification: `flutter analyze --no-pub`, focused settings coverage, full Flutter suite with 187 tests, debug APK build, Android app smoke, Android local server contract smoke, Android live UI E2E, Android live server runtime E2E, template check, and APP clean check all passed.
- Environment notes: the Android emulator's localhost route was stabilized with `adb reverse` to `http://127.0.0.1:8765`; one ADB drop was recovered by relaunching `Pixel_API_35_QA`. iOS remains unverified on this Windows machine.
- QA: see `docs/qa/QA_2026-05-14_mobile_end_to_end_retest_stability.md`.

## 2026-05-14 Full Regression Android Live Recheck

- Status: completed a fresh full local quality gate plus Android live E2E pass after the latest continue-testing request.
- Mobile fixes: manual server info fetch now retries one transient socket/client failure and maps network exceptions to `AuthFailure`; Login manual connection validates empty input, clears local messages, dismisses the keyboard, rebuilds on controller changes, and exposes stable integration keys.
- Android E2E: `Pixel_API_35_QA` / `emulator-5554` passed app smoke, local server contract smoke, direct live UI import/study/sync/reopen, and the stabilized live server runtime journey covering controller connect/login, live bundle import, real-card study, sync push/pull, and restart persistence.
- Verification: full `scripts/run_local_quality_gate.py --install-frontend` passed after cleanup; backend 160 pytest tests, frontend 53 Vitest tests/build, mobile analyze/187 Flutter tests/debug APK build, and APP clean check all passed.
- QA: see `docs/qa/QA_2026-05-14_full_regression_android_live_recheck.md`.

## 2026-05-14 Full Regression Robustness Recheck

- Status: reran root, Web/Admin, Mobile Flutter, Android build, and Android smoke checks after the latest continue-testing request.
- Web/Admin: backend full pytest passed 160 tests; frontend install/lint/typecheck/Vitest/build/audit passed with 8 Vitest files / 53 tests and 0 npm vulnerabilities.
- Mobile: `flutter analyze`, full Flutter tests, and Android debug APK build passed; Flutter test result was 184 tests.
- Android smoke: `flutter drive` app smoke passed once after relaunching `Pixel_API_35_QA`; a later post-manifest rerun built the APK but the emulator disappeared from ADB during install, so that rerun is recorded as environment-blocked.
- Fix: Android manifest now enables `OnBackInvokedCallback` to remove Android 13+ back-dispatcher warnings.
- Root hygiene: final generated cleanup dry-run, template check, and APP clean check all passed with 0 warnings; diff whitespace check exited 0 with Git line-ending notices only.
- QA: see `docs/qa/QA_2026-05-14_full_regression_robustness.md`.

## 2026-05-14 Full Stack Regression And Mobile Stability

- Status: completed a fresh full-stack regression and Android E2E pass after the continued test-and-fix request.
- Mobile stability fixes: streamed library bundle downloads to a local file boundary; production bootstrap now has a release-safe error fallback widget; bootstrap tests restore global handlers; Card Edit save/restore refreshes pending sync count after persisted override changes without duplicate count queries.
- Verification: backend 157 tests passed; frontend lint/typecheck/Vitest 50/build/audit passed; mobile analyze and full Flutter suite passed with 184 tests; Android app smoke, local server contract smoke, full live server UI E2E, and gated live UI E2E passed on `emulator-5554`.
- Environment finding: direct Android build inside the synced workspace worktree hit Gradle/Kotlin/D8 interruption and daemon connection reset, while the same source copied to a local temp path built the debug APK and passed Android E2E. Treat this as a synced-folder build environment issue, not an app source failure.
- QA: see `docs/qa/QA_2026-05-14_full_stack_regression_mobile_stability.md`.

## 2026-05-14 Full Local Quality Gate

- Status: completed a full start-to-finish verification pass after the latest optimization work; no APP code changes were required because all gates passed.
- Backend: single-process `pytest` now passed directly with 160 tests using the backend QA virtual environment.
- Frontend: source-folder `npm.cmd run lint`, `typecheck`, `test`, and `build` all passed; Vitest covered 53 tests across 8 files.
- Mobile: `flutter pub get`, `flutter analyze`, full `flutter test`, and `flutter build apk --debug` passed; Flutter test coverage was 184 tests and the Android debug APK was generated.
- Root/tooling: `python scripts/check_template.py`, `python scripts/check_app_clean.py APP`, and the full `scripts/run_local_quality_gate.py` passed with 0 warnings from the root checks.
- Residual risk: iOS simulator/device build and hosted GitHub Actions were not run from this Windows machine.
- QA: see `docs/qa/QA_2026-05-14_full_quality_gate.md`.

## 2026-05-13 Next 10 Optimization Implementation

- Status: implemented the next optimization set after the deep findings pass.
- Backend: admin unsafe writes now fail closed when frontend admin session bootstrap fails; rate-limit buckets have bounded cleanup; health/server/dashboard diagnostics expose active upload, ZIP, backup, and rate-limit settings; backup restore uploads stream to a temporary file before `BackupService` validates and applies the archive.
- Frontend: import uploads and backup restores preflight configured size/count limits; Settings/Dashboard show runtime limits; unsafe admin write helpers consistently use CSRF/session headers.
- Mobile: library bundles can download to a file, and library import now parses a staged bundle file instead of keeping the network response as the primary transfer boundary.
- Tooling: added `.github/workflows/local-quality-gate.yml`; rewrote `check_app_clean.py` to skip generated dependency/build directories and reduce secret-scan false positives.
- Verification: backend focused tests passed 25; backend full collection was covered by batches with 160 total tests passed; frontend temp-copy `npm ci/lint/typecheck/test/build` passed with 53 Vitest tests; mobile `flutter analyze` and full `flutter test` passed with 184 tests; root template and APP clean checks passed with 0 warnings; `git diff --check` passed with CRLF notices only.
- Environment note: single-process backend pytest still hits a Windows terminal stdout flush error in this shell, so backend full verification was run by file batches. Frontend dependencies were verified in `../AI Work Temp/...` because `node_modules` does not persist reliably inside the synced workspace project folder.
- QA: see `docs/qa/QA_2026-05-13_next10_optimization_implementation.md`.

## 2026-05-13 Deep Improvement Round 2 Implementation

- Status: implemented the cross-surface improvement set requested after the deep audit.
- Web/Admin backend: added configurable upload/ZIP/backup limits, streaming upload copy, restore archive guards, local-admin origin checks, and auth/sync/admin write rate limiting.
- Web/Admin frontend: consolidated JSON/form request handling, kept validation Build Library source resolution immediate, and reverified admin CSRF-aware tests.
- Mobile: added bundle byte/archive expansion limits, SQLite schema v2 migration/index coverage, sync coordinator after-login/manual coverage, and aligned pending queue tests with latest pending coalescing.
- Tooling: added backend dependency lock, generated-artifact cleanup script, and a local quality gate script.
- Verification: backend 157 pytest passed; frontend lint/typecheck/Vitest 50/build passed; mobile analyze passed, grouped Flutter coverage passed all 49 test files / 181 tests, and debug APK build passed. A single aggregate `flutter test --reporter compact` run later hit a transient Flutter tool `.dart_tool/package_config.json` lookup error, so the recorded mobile pass is the grouped full-suite coverage. Final template check passed with 0 warnings; final APP clean had 0 errors and 4 reviewed secret-shape warnings.
- QA: see `docs/qa/QA_2026-05-13_deep_improvement_round2_implementation.md` and `docs/qa/QA_2026-05-13_next_10_optimization_findings.md`.

## 2026-05-13 Next 10 Optimization Findings

- Status: recorded the next optimization backlog after the implementation/regression pass.
- Highest-priority items: remove the frontend admin CSRF compatibility fallback, add bounded rate-limit bucket cleanup, expose active limits in diagnostics, add frontend upload preflight, and wire the local quality gate into CI.
- QA: see `docs/qa/QA_2026-05-13_next_10_optimization_findings.md`.

## 2026-05-13 Mobile Optimization Follow-Up Implementation

- Status: implemented the mobile entry follow-up fixes from the latest optimization pass.
- Android/runtime: Android now explicitly permits intended local-LAN HTTP via network security config; release signing no longer reuses debug signing and can read `key.properties` or `FRENCH_VOCAB_ANDROID_*` environment variables.
- Mobile lifecycle: production startup moved into `app_bootstrap.dart` with global Flutter/Dart error handlers, owned `http.Client`/database/controller disposal, and a testable bootstrap host.
- Settings/login/data: Settings closes sync/import HTTP clients and maps unexpected failures to user-safe messages; Login validates empty server URL, username, display name, and password locally; learning content loads card details/examples/media in batches.
- Sync/test stability: pending-count notification is no-op when unchanged, avoiding sync listener loops; Android live E2E now has a repeatable PowerShell harness with emulator boot wait, `flutter drive` fallback, and logcat capture.
- Verification: `flutter analyze`, full `flutter test` (181 tests), and `flutter build apk --debug` passed. Root template/APP clean checks had 0 errors, with warnings from generated Flutter build output and existing dependency folders/secret-shape matches.
- QA: see `docs/qa/QA_2026-05-13_mobile_entry_followup_improvements.md`.

## 2026-05-13 Mobile Deeper Improvement Findings 10

- Status: completed a deeper mobile audit pass without changing production code.
- Findings: identified 10 next improvements for mobile data correctness, runtime ownership, performance, UI polish, and cross-device QA. The highest-priority items are sync queue coalescing, durable pending-count truth, central sync trigger wiring, and SQLite indexes/migration tests.
- Verification: `python scripts\check_template.py` returned 0 errors and 1 existing `node_modules/nwsapi/dist/lint.log` warning; `python scripts\check_app_clean.py APP` returned 0 errors and 358 existing generated-dependency/secret-shape warnings; doc diff whitespace check passed with Git LF-to-CRLF warnings only.
- QA: see `docs/qa/QA_2026-05-13_mobile_deeper_improvement_findings_10.md`.

## 2026-05-13 Mobile Entry Wiring And Delete Target Fix

- Status: applied the first fixes from the deep mobile QA plan.
- Mobile entry: production `main.dart` now wires `AppDatabase`, `SqliteGroupRepository`, `SessionAppController`, secure session/device storage, shared server settings storage, HTTP auth, mDNS/last-known discovery, and SQLite-backed settings.
- Learning behavior: delete/remove actions on the learning screen now target the current visible card key rather than recomputing the first visible group card. Regression tests were updated to lock this behavior.
- Test gate: `android_live_server_ui_test.dart` is now gated by `E2E_MODE=1` so default integration test runs do not accidentally hit a live server.
- Verification: `flutter analyze`, full `flutter test` with 169 tests, and `flutter build apk --debug` passed. Root checks had 0 errors with generated-artifact and pre-existing Web/Admin secret-shape warnings.
- Residual risk: Android live server UI gate could not be device-verified in this turn because the AVD/ADB session repeatedly went offline or exited after launch; Android SDK, JDK, and licenses are installed.
- QA: see `docs/qa/QA_2026-05-13_mobile_entry_wiring_delete_target.md`.

## 2026-05-13 Next Mobile Live Android UI

- Status: continued the planned mobile QA pass for `03_MOBILE_FLUTTER_QA_AND_OPTIMIZATION` and closed a live Android UI gap on Windows/Android.
- Mobile behavior: manual server connection now updates Login UI controls immediately; Settings can download/import the active library and run manual sync against the logged-in local server session; learning routes load SQLite-backed group/card content by default and familiarity changes persist through the active group repository.
- Android E2E: `Pixel_API_35_QA` / `emulator-5554` verified app smoke, local server HTTP contract smoke, gated live UI E2E, and the new full UI server journey covering connect, login, library import, study, sync, and restart.
- Verification: mobile analyzer passed, full Flutter test suite passed with 169 tests, debug APK build passed, all four Android integration tests passed, final template check passed with 0 warnings, and `git diff --check` passed with line-ending warnings only.
- Hygiene note: final `check_app_clean.py APP` has 0 errors and 2 pre-existing Web/Admin secret-shape warnings in `admin.py` and `network_boundary.py`; Flutter generated build/log warnings were cleaned.
- QA: see `docs/qa/QA_2026-05-13_next_mobile_live_android_ui.md`.

## 2026-05-13 Window 5 Live UI E2E And Build Fix

- Status: continued `04_ANDROID_E2E_FINAL_QA_AND_OPTIMIZATION` and closed the remaining live UI coverage gap on Windows/Android.
- Web/Admin: Validation Build Library supports the saved-import-plan path and inline `build_request` fallback from the frontend; the verified backend build-from-plan contract builds from reparsed saved plan source.
- Mobile: learning routes now default to real group/card data through `GroupFlashcardContentRepository`; familiarity taps persist through the active group repository, while shell/smoke tests explicitly inject mock learning content when they are not testing SQLite-backed learning data.
- Android E2E: new live UI test passed on `Pixel_API_35_Live_QA` / `emulator-5556` against the local server through `http://10.0.2.2:8765`, covering registration, live bundle import, real-card study, mastered persistence, sync, and local restart/offline state.
- Verification: backend 145 passed, frontend 47 Vitest tests passed with 0 audit vulnerabilities, mobile 169 Flutter tests passed, debug APK build passed, Android live UI E2E and local-server smoke passed, and root clean/template gates passed with 0 warnings after cleanup.
- QA: see `docs/qa/QA_2026-05-13_window5_live_ui_e2e_and_build_fix.md`.

## 2026-05-13 P1 Validation Build Contract

- Status: Web/Admin validation-to-build follow-up implemented for `APP/local_web_admin_server`.
- Backend contract: validation reports now preserve `import_plan_id`; `POST /api/library/build-from-import-plan` loads the saved import plan, resolves uploaded Excel workbooks, reparses selected sheets, blocks fresh validation errors, rejects ambiguous same-name upload batches unless `stored_path` is present, and builds the normal W12 library bundle.
- Frontend behavior: the Validation workspace Build Library action now calls the import-plan build endpoint when the current validation report is bound to a saved plan, while retaining the existing inline `build_request` fallback for compatibility. Refreshing the report clears stale build status.
- Verification: backend focused coverage passed; backend full regression is 146 passed; frontend lint/typecheck/Vitest/build/audit passed with 49 Vitest tests and 0 audit vulnerabilities.
- QA: see `docs/qa/QA_2026-05-13_P1_validation_build_contract.md`.

## 2026-05-13 Full Windows Android Regression Final

- Status: window 4 final QA ran the `04_ANDROID_E2E_FINAL_QA_AND_OPTIMIZATION` gate across root, backend, frontend, mobile, Android emulator, screenshots, and logcat.
- Android environment: Android SDK at `<ANDROID_SDK>`; created `Pixel_API_35_QA` using Android 15/API 35 Google APIs x86_64 image; verified as `emulator-5554`.
- Verification: backend full pytest passed 142 tests; frontend lint/typecheck/Vitest/build/audit passed with 45 Vitest tests and 0 vulnerabilities; mobile analyze/test/build passed with 168 Flutter tests; Android `flutter drive` app smoke and real local server HTTP contract smoke passed.
- E2E server: temporary FastAPI runtime used W19 demo fixture and active library `20260513T125557Z_54ff3d85`; Android reached it through `http://10.0.2.2:8765` and verified health, server info, mobile auth, library manifest/bundle, and sync full.
- Follow-up re-run after the user asked to continue testing: backend 142 passed, frontend 45 Vitest tests passed, mobile 168 Flutter tests passed, APK build passed, `flutter test integration_test\app_smoke_test.dart` passed 2 tests, and `flutter test integration_test\android_local_server_smoke_test.dart` passed against a fresh temp server with active library `20260513T131534Z_d80d8b4b`.
- QA evidence: see `docs/qa/QA_2026-05-13_window4_android_e2e_final.md` and `docs/qa/QA_2026-05-13_full_windows_android_regression_FINAL.md`.
- Residual risk: full live UI automation for manual server URL, login, library import, restart/offline/recovery is not implemented yet; iOS remains unverified on Windows.

## 2026-05-13 Mobile M08-M24 Merge Integration

- Status: M08-M24 mobile feature worktrees/branches have been reconciled into `master`; remaining integration fixes were applied after the M21 merge.
- Merge fixes: restored the M16 full-card route as the active card detail surface so mastered cards can be re-rated below 10 and return to the learning queue; kept the M19 card-edit route for text overrides; wired M20 global translation settings into M18 search result display; updated the M22 fixture test to reflect the added empty practice group; fixed a non-const recovery store fallback.
- Verification: root `check_template.py` passed; `check_app_clean.py APP` passed after generated Flutter build artifacts were cleaned; `flutter analyze --no-pub` passed; full mobile `flutter test --no-pub --concurrency=1 --timeout 60s --reporter expanded` passed 166 tests; `flutter build apk --debug --no-pub` passed after refreshing native plugin metadata with `flutter pub get`.
- Build note: the first APK build attempt after `flutter clean` failed because generated Android plugin registrant metadata was stale; `flutter pub get` regenerated it and the next debug build produced `build\app\outputs\flutter-apk\app-debug.apk`. Build output was then cleaned and `pub get` rerun for developer metadata.
- QA: see `docs/qa/QA_2026-05-13_mobile_m08_m24_merge.md`.

## 2026-05-13 M14 Mobile Audio Playback

- Status: M14 implemented and rechecked for `APP/mobile_app`.
- Audio behavior: added current-card-only resolution for `word_audio`, `example1_audio`, and `example2_audio`; missing audio remains visible as disabled state; no TTS fallback is introduced.
- Playback runtime: added a `just_audio` playback controller that stops the previous file before starting the next one, serializes rapid taps, contains player failures, and keeps later playback working after an explicit stop failure.
- UI: added compact M07-style `CardAudioControls` for word/example audio with ready/loading/disabled states.
- Verification fix: Android debug build initially emitted Kotlin daemon incremental-cache errors because the worktree and Pub cache are on different Windows drives. `android/gradle.properties` now disables Kotlin incremental compilation; clean APK build passed without that daemon cache error.
- Verification: Flutter 3.41.9 from `C:\AI\flutter`; `flutter analyze --no-pub` passed; focused M14 tests passed; full mobile `flutter test --no-pub --reporter expanded` passed 79 tests; `flutter build apk --debug` passed; root `check_template.py` and `check_app_clean.py APP` passed with 0 errors / 0 warnings.
- Device note: no Android/iOS device or emulator is available on this machine, so physical speaker playback remains a future real-device smoke. iOS build was not run on Windows.
- QA: see `docs/qa/QA_2026-05-13_M14_audio_playback.md`.

## 2026-05-13 M24 Mobile Forbidden Features Boundary

- Status: M24 implemented and rechecked for `APP/mobile_app`.
- Boundary: added `MobileFeatureBoundaries` as the explicit mobile-side cancelled-feature registry for card templates, template slots, element sizing, mobile group switching, page dots, tap-10 confirmation, TTS fallback, image/audio editing, QR-first connection, sketch-grid UI, random themes, cloud sharing, public marketplace, and advanced SRS.
- Route guard: `createAppRouter` now runs a debug assertion over the app's guarded route list so cancelled route surfaces such as templates, TTS, cloud sharing, marketplace, QR-first connection, and SRS are caught during development.
- Test coverage: added M24 tests for the cancelled-feature registry, active route fragments, representative forbidden routes, forbidden dependency declarations/imports, direct familiarity-10 commit without dialog, and disabled audio without TTS fallback.
- Verification: direct `flutter pub get` to `pub.dev` failed with a socket error, then passed using `PUB_HOSTED_URL=https://pub.flutter-io.cn` and `FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`; focused M24 tests passed 7 tests; `flutter analyze --no-pub` passed; full `flutter test --no-pub --concurrency=1` passed 77 tests; `flutter build apk --debug --no-pub` passed and generated `build\app\outputs\flutter-apk\app-debug.apk`; final `check_template.py` and `check_app_clean.py APP` passed with 0 errors / 0 warnings after generated build artifacts were cleaned.
- QA: see `docs/qa/QA_2026-05-13_M24_forbidden_features.md`.

## 2026-05-13 M10 Flashcard Screen Layout

- Status: M10 implemented and rechecked for `APP/mobile_app`.
- Learning UI: replaced the M06 learning placeholder with a real M10 flashcard screen containing a horizontally swipeable First Page and Second Page, with no page indicator dots and with the bottom 1-10 familiarity bar fixed outside the `PageView`.
- First Page: renders the shared top bar, Chinese/English translation block according to the modeled translation mode, concept block, and an image area that stays visible with either mock image tiles or a quiet image placeholder.
- Second Page: renders the shared top bar, translation block, compact example rows, disabled visible audio buttons when example audio is missing, and hides missing/empty example fields without reserving space.
- Recheck fix: `initial_familiarity = 0` now maps to no selected familiarity button instead of violating the M07 rating-bar 1-10 selection contract.
- Scope guard: M10 uses a mock `FlashcardContentRepository` and presentation/domain stubs only; no server sync, learning queue, audio playback, real image cache/display, or database schema changes were made.
- Verification: `flutter pub get` passed; M10 focused widget tests passed 4 tests; adjacent M06 app-shell tests passed 4 tests; adjacent M08 group-home tests passed 5 tests; full mobile `flutter test --no-pub --concurrency=1` passed 74 tests; `flutter analyze --no-pub` passed; `flutter build apk --debug --no-pub` built `build\app\outputs\flutter-apk\app-debug.apk` successfully with Kotlin daemon fallback/cache warnings; root `check_template.py` and final `check_app_clean.py APP` passed with 0 errors / 0 warnings after generated build artifacts were cleaned.
- QA: see `docs/qa/QA_2026-05-13_M10_flashcard_layout.md`.

## 2026-05-13 M20 Mobile Settings

- Status: M20 implemented and verified for `APP/mobile_app`.
- Settings behavior: added typed settings persistence for global translation mode, per-group translation override, haptics, auto-download library updates, last server URL, current library version, and last sync time. Effective translation display follows `group setting > global setting > default both`.
- UI: replaced the placeholder with a compact navy/gold settings screen covering Translation, Behavior, and Server sections. Manual server URL input, manual sync, logout, connection/status facts, pending sync count, and library version are available.
- Runtime wiring: `main.dart` now launches the real `FrenchVocabularyApp` with SQLite-backed settings; learning/search placeholder displays consume the translation setting; familiarity controls receive the haptics setting through `AppHaptics`. No TTS, page dots, display templates, or unrelated modules were added.
- Recheck fixes: widget tests found and fixed a Riverpod provider mutation during build in SettingsScreen by deferring settings reload to the next frame; generated Android/Flutter build logs were cleaned after the debug APK smoke so APP hygiene returned to 0 warnings.
- Verification: `flutter pub get` passed; `flutter analyze` passed; focused M20 tests passed 8 tests; adjacent M06 tests passed 5 tests; adjacent M07 tests passed 4 tests; full mobile `flutter test --reporter expanded` passed 78 tests; `flutter build apk --debug` exited 0 and produced the debug APK; root `check_template.py` and `check_app_clean.py APP` passed with 0 errors / 0 warnings after cleanup.
- Platform note: APK build emitted Java deprecation warnings and Kotlin daemon/incremental cache fallback traces due to Windows cross-drive project/cache paths, but exited 0. iOS build was not run on Windows.
- QA: see `docs/qa/QA_2026-05-13_M20_settings.md`.

## 2026-05-13 M11 Mobile Flashcard Interactions

- Status: M11 implemented and integrated into `master` for `APP/mobile_app`.
- Learning screen: the current M10/M13/M20/M23 learning surface now includes M11 hide/reveal content blocks, noun-form long-press bubble, explicit-threshold horizontal First/Second page swipes, image vertical browsing, previous-card long-press-down recovery outside image area, audio tap isolation, and direct familiarity submit with no click-10 confirmation.
- State behavior: content and transient user-session state stay separated; visibility/image changes remain user-state behavior and do not mutate content; French noun mock cards keep `_fr` keys.
- Recheck fix: after merge integration, the M11 branch commit was present in `master` but the real M10 learning screen still needed the M11 horizontal swipe wiring. `fix(mobile): reconcile flashcard swipe interactions` added the threshold wrapper and removed duplicate gesture keys so M11 widget tests run against the integrated screen.
- Verification: Flutter 3.41.9 from `C:\AI\flutter\bin\flutter.bat`; `flutter analyze --no-pub` passed; focused M11/M10 learning tests passed 10 tests; full mobile `flutter test --no-pub --concurrency=1 --reporter expanded` passed 118 tests; `flutter build apk --debug --no-pub` passed with an E-drive `PUB_CACHE`; final `check_template.py` and `check_app_clean.py APP` passed with 0 errors / 0 warnings after `flutter clean`.
- QA: see `docs/qa/QA_2026-05-13_M11_flashcard_interactions.md`.

## 2026-05-13 M22 Tests, Mock Data, and QA Fixtures

- Status: M22 implemented and rechecked for `APP/mobile_app`.
- Mock data: added a reusable no-server French noun dev fixture with Animals and Daily Food groups, 8 `_fr` noun cards, m/f/mf genders, a no-image card, a missing-audio card, a card shared across two groups, and an empty example2 case.
- Runtime mock mode: `InMemoryGroupRepository` now serves the M22 fixture, so the app can run in mock/local mode without a live server.
- Test support: expanded SQLite library bundle fixture to the same M22 shape and added a deterministic learning queue builder for fixture/regression coverage.
- Coverage added: fixture shape, queue sorting/exclusion, familiarity save, mastered exclusion, shared state across groups, global delete vs group removal, text override restore, session expiry lock, and audio tap vs parent reveal conflict.
- Verification: `flutter pub get` passed; M22 focused Flutter tests passed 7 tests; adjacent library import/app shell regression passed 13 tests; `flutter analyze --no-pub` passed; full mobile `flutter test --no-pub --concurrency=1 --reporter expanded` passed 77 tests; `flutter build apk --debug --no-pub` passed and produced `build\app\outputs\flutter-apk\app-debug.apk`.
- QA: see `docs/qa/QA_2026-05-13_M22_tests_mock_data_qa_fixtures.md`.

## 2026-05-13 M13 Previous Card Recovery Gesture

- Status: M13 implemented and repeatedly rechecked for `APP/mobile_app`.
- Learning flow slice: added an in-memory `LearningSessionController` that builds the current group queue from the existing group snapshot, excludes archived/global-deleted/group-removed/unsupported cards, tracks familiarity by `card_key`, and keeps only one previous card for recovery.
- Gesture behavior: after scoring card A and advancing to card B, long-press + downward drag in the non-image main card area recovers A; after corrected scoring, the app returns to B. The image block and familiarity button area do not trigger recovery, and no long undo stack is maintained.
- UI: replaced the learning placeholder body with a compact M07-styled navy/gold learning surface, bottom familiarity bar, restrained previous-card reveal feedback, and 390 x 844 portrait overflow coverage.
- Build fix found during real packaging smoke: Android Kotlin incremental/daemon compilation produced cross-drive cache stack traces when packages lived on `C:` and the worktree on `E:`. `android/gradle.properties` now disables Kotlin incremental compilation and uses in-process compiler execution; final debug APK build succeeded with clean output.
- Verification: root `check_template.py` passed; `flutter pub get` passed; `dart format` passed; `flutter analyze --no-pub` passed; M13 focused tests passed 3 tests; full mobile `flutter test --no-pub --concurrency=1` passed 73 tests; `flutter build apk --debug --no-pub` built `app-debug.apk`; generated build output was cleaned; final `check_app_clean.py APP` passed with 0 errors / 0 warnings.
- Platform note: iOS simulator build was not run because this is Windows without Xcode/iOS simulator.
- QA: see `docs/qa/QA_2026-05-13_M13_previous_card_recovery.md`.

## 2026-05-13 M23 Mobile Performance Accessibility Polish

- Status: M23 implemented and rechecked for `APP/mobile_app`.
- Accessibility: reusable icon/action/familiarity/audio controls and group rows now expose single semantic labels, button roles, enabled states, and tap actions; disabled audio announces an unavailable state while staying visible.
- Performance/polish: added `LearningImagePreloader` for the learning layer to preload local image files from the next two cards only, explicitly excluding audio; added `AppPolishedReveal` for restrained fade/scale reveal-hide animations without page indicator dots or noisy UI.
- UI integration: replaced current learning/settings/group/auth icon-only controls with the shared 44dp `AppIconButton` where relevant to the current implemented surfaces.
- Build hygiene: disabled Kotlin incremental compilation for Android debug builds in this Windows multi-drive worktree, preventing Kotlin incremental-cache root mismatch traces; generated `/android/.kotlin/` is ignored.
- Verification: root template check passed; `flutter pub get` passed through the Flutter China mirror after direct `pub.dev` timed out; `flutter analyze --no-pub` passed; focused M23/M07/M08-adjacent tests passed 13 tests; full mobile `flutter test --no-pub --concurrency=1 --reporter expanded` passed 74 tests; Android debug APK build passed after stopping Gradle daemons and clearing a corrupted generated Pub-cache `.cxx` directory for `jni-1.0.0`.
- Platform note: iOS simulator/build was not run because this machine is Windows without Xcode/iOS simulator. Real 60fps flashcard transition measurement remains limited until M10-M15 provide the full flashcard screen instead of the current learning placeholder.
- QA: see `docs/qa/QA_2026-05-13_M23_performance_accessibility_polish.md`.

## 2026-05-13 M12 Familiarity Buttons and Card Transition Animation

- Status: M12 implemented for `APP/mobile_app` within the learning feature boundary.
- Learning flow: added a focused learning-session controller that builds the selected group's regular queue from content plus user state, excludes mastered/deleted/removed/archived cards, keeps `_fr` card-key enforcement, and preserves the M09 rule that the round queue is sorted once by familiarity then French word.
- Button behavior: the learning screen now shows fixed bottom familiarity buttons in two rows `1-5` / `6-10`; tapping any score commits familiarity, `last_studied_at`, and draft visibility/image state through the M05 draft commit path and `UserStateRepository`. Score 10 sets mastered through the existing user-state model and has no confirmation dialog.
- Transition behavior: after a score is accepted, the next card enters from below while the current card moves upward; buttons stay disabled during the 320ms transition, so rapid repeat taps do not skip cards.
- UI constraints: implementation stays in the existing premium compact navy/gold design system and does not add TTS, page indicator dots, template behavior, or rainbow buttons.
- Tests added: `test/features/learning/learning_session_controller_test.dart` and `test/features/learning/learning_screen_test.dart` cover queue inclusion/sort, score 10 commit, transition lock, fixed button rows, no confirmation dialog, and rapid-tap protection.
- Recheck fixes: full regression found and fixed two integration bugs before commit. The default learning committer was initially in-memory, so real route taps would not persist user state; it now uses the repository-backed committer. `AppDatabase` also no longer touches `sqflite.databaseFactory` in its constructor, so widget tests can build repository providers before SQLite is opened.
- Verification: Flutter 3.41.9 from `C:\AI\flutter`; `flutter pub get` passed; `flutter analyze --no-pub` passed; focused M12 tests passed 4 tests; full mobile `flutter test --no-pub --concurrency=1 --reporter expanded` passed 74 tests; `python scripts/check_template.py` passed; `python scripts/check_app_clean.py APP` passed with 0 errors and 0 warnings; `git diff --check` passed with line-ending warnings only. Static scans for forbidden production M12 UI patterns passed.
- Platform build note: `flutter build apk --debug --no-pub` was attempted and stopped in Gradle/Kotlin daemon compilation for Android plugin dependencies on this Windows/synced-folder setup; Dart analyzer and Flutter test regression are green.
- QA: see `docs/qa/QA_2026-05-13_M12_familiarity_transition.md`.

## 2026-05-13 M09 Mobile Learning Queue Engine

- Status: M09 implemented and rechecked for `APP/mobile_app`.
- Queue behavior: added a deterministic `LearningQueueEngine` plus immutable round/item/preload-plan models under `lib/features/learning/`. The engine builds a selected-group queue from the existing `GroupRepositorySnapshot`, filters out `familiarity >= 10`, global deletes, group-specific removals, archived cards, and missing card records, and sorts by familiarity ascending then French word ascending with `card_key` as the final deterministic tie-breaker.
- Round behavior: current rounds are immutable so familiarity changes do not reshuffle mid-round; the next round is produced by rebuilding from the latest snapshot after a round completes. `LearningQueueRound.shouldPrepareNextRound()` marks the penultimate card as the preparation point.
- Preloading contract: `LearningQueuePreloadPlan` exposes current/next/next-next card keys for text and image preloading while limiting audio loading to the current card key.
- Test coverage added: `test/features/learning/learning_queue_engine_test.dart`, covering inclusion filters, stable sorting, mid-round immutability, a real SQLite snapshot-to-queue path, next-round preparation threshold, preload window behavior, and empty queues.
- Verification: `flutter pub get` passed with `PUB_HOSTED_URL=https://pub.flutter-io.cn`; focused M09 Flutter test passed 7 tests; `dart format --set-exit-if-changed` passed for M09 files; `flutter analyze --no-pub` passed; full mobile Flutter test sequential passed 77 tests; full default Flutter test passed 77 tests; root `check_template.py` passed before changes; final `check_app_clean.py APP` passed with 0 errors / 0 warnings after generated build artifacts were cleaned.
- Android build note: `flutter build apk --debug --no-pub` reached Gradle but did not produce an APK in this synced E: workspace. Kotlin logged an environment/cache failure while compiling Android plugin code from the C: pub cache against the E: project root (`this and base files have different roots`). To isolate code from workspace environment, `APP/mobile_app` was copied to a C: temp directory, dependencies were resolved there, and `flutter build apk --debug --no-pub` passed, producing `app-debug.apk` (157,583,935 bytes). No Dart analyzer/test failure or Android code packaging failure was found.
- QA: see `docs/qa/QA_2026-05-13_M09_learning_queue_engine.md`.

## 2026-05-13 M15 Mobile Image Display / Cache / Hidden State

- Status: M15 implemented and rechecked for `APP/mobile_app`.
- Image behavior: added a reusable learning image display controller and First Page image block. It supports 0-4 images, local cache rendering via `Image.file`, stable no-image/missing-image placeholders, vertical in-block browsing, hidden image cover/reveal behavior, and current-image-index clamping.
- State rules: image visibility reads the canonical `image_block` element key; current image index is loaded by `user_id + card_key`, so the state is shared even when the same French noun card appears in multiple groups. Existing M05 draft persistence remains the save point for committing image index only after familiarity rating.
- Test coverage added: controller tests for first-four cached images, hidden state, no-image state, and index clamp; widget tests for stable placeholder area, hidden cover reveal, local `Image.file` use, vertical paging callback, and missing-image placeholder.
- Verification: root template check passed; `flutter pub get` passed with `PUB_HOSTED_URL=https://pub.flutter-io.cn`; M15 focused `flutter test --no-pub -r expanded test/features/learning` passed 8 tests; full mobile `flutter test --no-pub -r expanded` passed 78 tests; `flutter analyze --no-pub` passed; `flutter build apk --debug --no-pub` built `app-debug.apk`; a second APK build with Kotlin incremental disabled completed cleanly without the cross-drive Kotlin daemon fallback stack trace.
- Environment note: default pub.dev lookup had socket failures from this machine, so Flutter dependency commands used the configured China mirror. Default Android debug build can print Kotlin daemon incremental cache fallback traces because dependencies are on `C:` while the workspace is on `E:`; disabling Kotlin incremental/daemon execution for the build removes the noise.
- QA: see `docs/qa/QA_2026-05-13_M15_image_display.md`.

## 2026-05-13 M16 Mastered Cards Screen

- Status: M16 implemented and rechecked for `APP/mobile_app`.
- Mastered list: added a real Mastered Cards screen that loads the current mobile snapshot, shows only French noun cards with `familiarity == 10` and `is_deleted_global == false`, supports group filtering and search across French/Chinese/English/`card_key`, and displays French word, translations, group names, sync status, and last studied date.
- Full card recovery: mastered cards open the shared full-card surface. Re-rating to 1-9 writes user state back as non-mastered, marks it pending, queues the `user_card_state` change for sync, and returns to the mastered list where the card disappears. Deleted cards are not restored by this M16 rating path.
- Scope guard: no TTS, page indicator dots, templates, unrelated queue engine work, or deleted/removed recovery UI was added.
- Verification: `flutter pub get` passed; `flutter analyze --no-pub` passed; M16 focused widget/repository tests passed 4 tests; M06 adjacent navigation regression passed 4 tests; full mobile `flutter test --no-pub --concurrency=1 --reporter expanded` passed 74 tests; root `check_template.py`, `check_app_clean.py APP`, and `git diff --check` passed. `flutter build apk --debug --no-pub` produced `app-debug.apk`; Gradle/Kotlin printed incremental-cache stack traces caused by cross-drive pub-cache/project paths, and generated build/log artifacts were cleaned afterward.
- QA: see `docs/qa/QA_2026-05-13_M16_mastered_cards.md`.

## 2026-05-13 M17 Deleted and Removed Cards Recovery

- Status: M17 implemented and rechecked for `APP/mobile_app`.
- Recovery behavior: added a Deleted / Removed recovery feature with separate globally deleted and group-removed sections. Global restore clears `UserCardState.is_deleted_global`; group restore clears the specific `UserGroupRemoval` row; content is never permanently deleted.
- Delete behavior: the learning placeholder now exposes the required delete menu with `Remove from this group`, `Delete from all groups`, and `Cancel`. Remove-from-group is group-specific; global delete is card-specific across groups.
- Sync/data behavior: restore/delete actions use existing `UserStateRepository` persistence and sync-queue payloads, preserving content/user-state separation, `_fr` card keys, and latest-`updated_at` sync semantics already covered by M05.
- Runtime integration: `lib/main.dart` now launches the tested `FrenchVocabularyApp` shell instead of the old placeholder app and uses a mutable in-memory recovery store for the current local/demo runtime path until full production DB wiring is introduced.
- Android build fix: `kotlin.incremental=false` is set for the Android project because Kotlin incremental cache fails on this Windows setup when Pub cache is on `C:` and the project is on `E:`.
- Verification: `flutter analyze` passed; focused M17/adjacent widget tests passed; full mobile `flutter test` passed with 77 tests; `flutter build apk --debug` passed after fixing generated wrapper/cache issues; final `python scripts/check_template.py` and `python scripts/check_app_clean.py APP` passed with 0 errors / 0 warnings.
- QA: see `docs/qa/QA_2026-05-13_M17_deleted_removed_recovery.md`.

## 2026-05-13 M18 Mobile Global Search

- Status: M18 implemented and verified for `APP/mobile_app`.
- Search behavior: added an offline global search feature with repository/controller/UI layers. Search matches `card_key`, effective `french_word`, Chinese/English translations, concept explanation, and examples. Text overrides are applied before matching and display, so edited fields are what users see and search.
- Result behavior: compact navy/gold result rows show French word, Chinese translation by default, matched snippet, group names, familiarity, and status badges for active/mastered/deleted/removed. Rows open the full-card route; icon actions open full card, open edit, and restore deleted/removed cards.
- Runtime wiring: `lib/main.dart` now launches `FrenchVocabularyApp` instead of the old static placeholder, so real APK startup reaches the shared shell and the Global Search route. The default snapshot search repository also performs in-memory restore overlays for deleted/removed scaffold cards; SQLite restore still writes through existing user-state sync queue paths.
- Data behavior: content and user state stay separated. SQLite search joins local content, user card state, group removals, text overrides, groups, and examples without server access. Restore uses existing user-state sync queue writes for global delete and group removal restoration.
- Verification: focused M18/search/entrypoint tests passed 8 tests, including text override search/display, example matching, deleted/removed/mastered statuses, SQLite restore, snapshot restore, restore failure state, main entrypoint shell startup, and 390 x 844 compact portrait overflow check. `flutter analyze --no-pub` passed with no issues. Full mobile `flutter test --no-pub --concurrency=1 --reporter expanded` passed 77 tests. `flutter build apk --debug --no-pub` produced `build\app\outputs\flutter-apk\app-debug.apk`.
- Build recheck fixes: APK build initially logged Kotlin daemon/incremental-cache fallback errors while still producing the debug APK. `android/gradle.properties` now disables Kotlin incremental compilation and uses in-process compilation for deterministic Windows worktree builds; after cleaning generated caches, APK build passed with only Java 8 source/target deprecation warnings from dependencies. Generated build/cache/log outputs were removed before final hygiene checks.
- Hygiene: root `check_template.py`, `check_app_clean.py APP`, and `git diff --check` passed with 0 errors / 0 warnings.
- QA: see `docs/qa/QA_2026-05-13_M18_global_search.md`.

## 2026-05-13 M21 Offline Session Lock / Local Data Protection

- Status: M21 implemented and rechecked for `APP/mobile_app`.
- Session lock behavior: `SessionAppController` now models locked local-content state explicitly with `SessionLockReason.expired` and `SessionLockReason.loggedOut`. Expired sessions and auth/sync 401 lock learning access and clear only the active stored session token; device identity, local library/user data, and pending-sync counts are retained.
- Logout behavior: manual logout clears the bearer session, preserves local data, and moves the app into locked/login-required state instead of a ready local mode. Re-login clears the lock through the existing session save path.
- Routing/UI behavior: locked state blocks learning routes, cannot be bypassed by the placeholder login surface, and the Login Required screen now reflects the actual lock status (`Session expired · Login required` vs `Login required`) while showing that local data and pending changes are preserved.
- Build stability fix: Android Gradle now sets `kotlin.incremental=false` because this Windows workspace lives on `E:` while Pub/Kotlin plugin sources live under `C:`, and Kotlin incremental cache path conversion fails across drive roots during clean APK builds.
- Verification: `dart format --set-exit-if-changed lib test` passed; `flutter analyze --no-pub` passed; M21/M03 session controller tests passed 7 tests; M06/M21 shell tests passed 6 tests; full mobile `flutter test --no-pub --reporter expanded` passed 75 tests; `flutter build apk --debug --no-pub` passed after the Gradle stability fix; root `check_template.py` and `check_app_clean.py APP` passed with 0 errors / 0 warnings.
- QA: see `docs/qa/QA_2026-05-13_M21_offline_session_lock.md`.

## 2026-05-13 M03 Mobile Server Discovery Login Sessions Device Limit

- Status: M03 implemented and repeatedly rechecked for `APP/mobile_app`, with a small backend contract addition in `APP/local_web_admin_server`.
- Mobile connection/auth flow: added nonblocking server discovery, last-known/manual server fallback, login/register flow, secure session storage, stable secure device identity, session refresh handling, offline local mode, 30-day expired-session lock, and exact 3-device-limit user-facing copy.
- Backend contract alignment: `/api/mobile/server/info` and `/api/server/info` now include `allow_mobile_registration`, read from the existing admin setting, so the mobile app can hide or allow registration according to server policy.
- Test coverage added: auth API mapping tests, secure session/device identity tests, server URL normalization tests, and controller tests for offline unexpired session, expired lock, manual connection, registration policy, login storage, and device-limit messaging.
- Verification: root template check passed; APP clean check passed with 0 errors and 0 warnings; mobile `flutter analyze` passed; full mobile `flutter test` passed with 63 tests; backend health/auth/W13 mobile API focused tests passed with 27 tests; real Uvicorn HTTP smoke verified server info, register, refresh, three active devices, fourth-device rejection, and temp data cleanup; `git diff --check` exited 0 with existing line-ending warnings only.
- Platform build note: `flutter build apk --debug` was attempted and stopped before code compilation because no Android SDK / `ANDROID_HOME` is configured on this machine. iOS simulator build was not run because this is Windows without Xcode/iOS simulator.
- QA: see `docs/qa/QA_2026-05-13_M03_mobile_server_discovery_login_sessions.md`.

## 2026-05-13 M06 Mobile App Shell / Navigation / Global State Final Recheck

- Status: M06 is implemented and rechecked for `APP/mobile_app`.
- Navigation: added the GoRouter-based app route table and shared shell for startup, login, register, login-required, home/group dashboard, learning, global search, mastered cards, deleted/removed cards, card detail, card edit, settings, and server connection.
- Global state: `AppStateController` now owns startup, ready local mode, login-required, and locked/session-expired states and bridges the optional session controller. Locked/login-required flows block learning routes and send the user to the correct auth/lock surface.
- Shell behavior: the drawer exposes the required M06 destinations, the top status bar reflects local/offline/session states, and exiting the learning placeholder records a sync attempt before returning home.
- Recheck fixes: full regression found stale mobile foundation mismatches after the synced-tree restoration. Content/user-state models, mobile API DTOs, library bundle import, and library repository upsert behavior were realigned so M01-M08 and M05 run together. Library re-import no longer uses SQLite replace semantics that could cascade-delete old card relations.
- Verification: `flutter pub get` passed; `flutter analyze` passed with no issues; focused M06 app-shell tests passed; full mobile `flutter test --no-pub --concurrency=1` passed 70 tests; root `check_template.py` and `check_app_clean.py APP` passed with 0 errors / 0 warnings.
- Platform build note: `flutter build apk --debug --no-pub` was attempted and stopped before code compilation because this Windows machine has no Android SDK / `ANDROID_HOME`. iOS build was not run on Windows.
- QA: see `docs/qa/QA_2026-05-13_M06_mobile_app_shell_navigation_state.md`.

## 2026-05-13 M05 User State Sync Engine Final Recheck

- Status: M05 is implemented and rechecked for `APP/mobile_app`.
- Sync behavior: user-only state is persisted separately from content and queued for sync: familiarity/mastery/global delete, group removal, element visibility, image index, and text overrides.
- Runtime pieces: added `UserStateRepository`, `SyncQueueRepository` conflict/failure handling, `HttpUserStateSyncApiClient`, `UserStateSyncEngine`, `PeriodicUserStateSyncScheduler`, and `LearningCardStateDraft`.
- Recheck fixes: fixed latest-wins edge cases for row-deletion states such as text-override restore and group-removal restore; queue retry metadata no longer mutates entity timestamps. Also restored a synced-in older mobile foundation state so M01-M08 contracts compile together.
- Verification: `flutter pub get --offline` passed with `PUB_HOSTED_URL=https://pub.flutter-io.cn`; `flutter analyze --no-pub` passed; M05 focused sync test passed 8 tests; full mobile `flutter test --no-pub --concurrency=1 --reporter expanded` passed 70 tests; full default `flutter test --no-pub` passed 70 tests; root `check_template.py` and `check_app_clean.py APP` passed.
- Platform build note: `flutter build apk --debug --no-pub` was attempted and stopped before code compilation because no Android SDK / `ANDROID_HOME` is configured. iOS build was not run on Windows.
- QA: see `docs/qa/QA_2026-05-13_M05_user_state_sync_engine.md`.

## 2026-05-13 M00 Mobile Project Setup Verification

- Status: M00 baseline is present and rechecked for `APP/mobile_app`.
- Flutter scaffold: `pubspec.yaml`, Android/iOS runners, `lib/main.dart`, app shell/router/state providers, core design/data/feature folders, `test/`, `integration_test/`, and `test_data/` are present. Empty M00-required future feature folders are kept with `.gitkeep`.
- Package baseline: Riverpod, GoRouter, HTTP, secure storage, shared preferences, connectivity, mDNS, path/path_provider, SQLite/sqflite_common, audio, archive, and crypto are declared for the current mobile baseline.
- Platform baseline: iOS deployment target is 18.0; Android app id/namespace is `com.local.frenchvocab.french_vocabulary`; duplicate generated Android `MainActivity` package was removed; app display names were normalized to `French Vocabulary`.
- Recheck fixes: M06 shell tests now start from the ready home route when testing the shell, and generated/local Flutter artifacts were cleaned from the handoff tree after verification.
- Verification: `flutter pub get` passed; `dart format --set-exit-if-changed .` passed with 0 changed files; `flutter analyze` passed with no issues; full `flutter test --reporter expanded` passed 65 tests. Commands used Flutter 3.41.9 from `C:\flutter_codex_sdk` because the original SDK path contained spaces and previously broke native-assets hook execution.
- Platform build note: `flutter build apk --debug` was attempted after confirming `pubspec.yaml` existed, but stopped before code compilation because this Windows machine has no Android SDK / `ANDROID_HOME`. `flutter doctor -v` confirms Android SDK is missing; `java -version` is also not available. iOS simulator build was not run because this is Windows without Xcode.
- QA: see `docs/qa/QA_2026-05-13_M00_mobile_project_setup.md`.

## 2026-05-13 M08 Mobile Group List / Home Dashboard

- Status: M08 implemented and rechecked for `APP/mobile_app`.
- Home dashboard: added the group list surface with library title, sync status bar, search/settings actions, compact M07-styled group rows, visible-card counts, one-decimal progress labels, progress bars, and quiet pending-sync status.
- Data behavior: dashboard progress excludes archived cards, globally deleted cards, and group-specific removals; familiarity remains shared by `user_id + card_key` across all groups; groups with no active cards remain visible but disabled.
- Navigation: enabled group rows route into the existing Learning screen placeholder with the selected group id/name. Empty-library and empty-group copy match the M08 spec exactly.
- Recheck fixes: found and fixed an async lifecycle bug where a group snapshot completing after controller disposal could notify listeners after dispose; `GroupListController` now ignores disposed and stale-load completions. Also configured the `sqlite3` build hook to use Windows `winsqlite3.dll` for tests, removing a GitHub DLL download blocker during full Flutter regression. Final verification also caught and fixed a synced-in mobile foundation regression in the model/API/database layer, restoring M02/M03/M05/M08 compile and runtime compatibility.
- Test coverage added: group progress calculator tests, group list controller async race tests, and group home widget tests including compact 390 x 844 portrait pseudo-real overflow checking.
- Verification: root template check passed; ECC machine resolve passed; Flutter `3.41.9` was run from `C:\flutter_sdk_m08_real` with `PUB_HOSTED_URL=https://pub.flutter-io.cn`; `flutter analyze` passed; focused M08 split tests passed 11 tests; M06/app-shell adjacent tests passed 5 tests; full mobile `flutter test` passed with 70 tests; APP clean check passed with 0 errors and 0 warnings.
- Platform build note: `flutter build apk --debug` and `flutter build bundle --debug` were attempted but blocked before code compilation because no Android SDK / `ANDROID_HOME` is configured. `flutter build web --debug` was attempted as an alternate build smoke, but the project is not configured for web.
- QA: see `docs/qa/QA_2026-05-13_M08_group_home_dashboard.md`.

## 2026-05-13 M01 Mobile Domain Models and Data Contracts Update

- Status: M01_complete_verified for `APP/mobile_app`.
- Mobile data contracts now live under `lib/data/models/` and `lib/data/api/`: content models (`Library`, `VocabularyGroup`, `Card`, noun details, examples, media, group membership), user-state models (card state, visibility, image state, text overrides, group removals), fixed contract enums/keys, JSON parsing guards, and mobile API request/response DTOs.
- Business separation is enforced in code and tests: content library records do not carry per-user progress; user state is keyed by `user_id + card_key`; group removals are group-specific; global deletes remain card-specific; `card_key` must end with `_fr`; familiarity and image/example indexes are range-checked.
- Recheck fix: the mobile library manifest DTO now accepts current W13 active-library fallback payloads that use `generated_at` and may omit `bundle_size_bytes` or `content_database`.
- Verification: `flutter analyze --no-pub` passed, focused M01 Flutter tests 15 passed, full mobile Flutter tests 63 passed, backend W13/sync contract tests 16 passed, `check_template.py` and `check_app_clean.py APP` both ended at 0 errors / 0 warnings.
- Environment note: `flutter build apk --debug --no-pub` is still unverified on this machine because no Android SDK is installed; the command stops with `No Android SDK found` before Gradle/source compilation.
- QA: see `docs/qa/QA_2026-05-13_M01_mobile_domain_contracts.md`.

## 2026-05-12 W20 Continuation Recheck Update

- Status: W20_complete_rechecked. Security Rules and Local-Network Boundaries were rechecked with failing tests first, full regression, real Uvicorn HTTP smoke, remote-client pseudo-real smoke, and headless Chrome Settings smoke.
- Fix: `/api/library/final-library.xlsx` is now covered by the localhost-only admin boundary; LAN clients receive `403` before business logic.
- Fix: W20 security headers now apply to CORS preflight responses; sensitive admin/export paths include `Cache-Control: no-store`.
- Fix: security-boundary `403` API rejections are logged even though the boundary now wraps the request logger.
- Verification: W20 focused pytest 5 passed; W20 focused plus dashboard logging regression 6 passed; backend full pytest 138 passed; compileall, pip check, debug scan, secret-shape scan passed; frontend clean temp-copy lint/typecheck/Vitest 33/build/audit passed; real Uvicorn W20 HTTP smoke passed; remote-client pseudo-real smoke passed; headless Chrome Settings smoke passed with no runtime errors.
- QA: see `docs/qa/QA_2026-05-12_W20_security_boundaries.md`.

## 2026-05-12 W16 Server Dashboard, Logs, Health, Status Update

- Status: W16_complete. Server Dashboard, Logs, Health, and Status are implemented for `APP/local_web_admin_server`.
- Backend: added localhost-only `/api/server/dashboard` and `/api/server/logs`; dashboard aggregates runtime status, local/LAN/manual URLs, mDNS state, active library version, last build time, group/card/media counts, user/device counts, last sync time, and latest validation issues.
- Logging: runtime API requests are written to rotating `server.log`; warning/error status codes are logged; security-boundary 403 rejections are included; log output redacts bearer/session/password/authorization-shaped secrets. Installer logs stay separate and are summarized from the configured installer log directory.
- Frontend: Dashboard now renders live W16 metrics/status from the API; Logs page renders recent runtime events and setup diagnostics; mobile layout was checked and adjusted so fact rows stack cleanly at 390px width.
- Edge behavior verified: empty runtime zero counts, active-library bundle missing state, active device count using unexpired/unrevoked sessions, validation issue preview, installer/runtime log separation, and sensitive log redaction.
- Continued recheck: found and fixed a Logs UI issue where long installer log filenames could collide with size/date text in the narrow side panel; real-data Uvicorn + Chrome smoke now verifies built library counts/version, active device, last sync, validation issue, runtime POST entries, installer log summary, desktop/mobile screenshots, and no overflow.
- Verification: W16 focused pytest 6 passed; W16+W20+backup adjacent pytest 14 passed; backend full pytest 137 passed; frontend lint/typecheck/Vitest 33/build/audit passed; real Uvicorn + Chrome smoke passed dashboard/logs/mobile screenshots with no console errors, failed requests, or horizontal overflow; root checks and APP clean passed.
- QA: see `docs/qa/QA_2026-05-12_W16_server_dashboard_logs.md`.

## 2026-05-12 W18 Backup/Restore Update

- Status: W18_complete for `APP/local_web_admin_server`.
- Backend: added local-admin guarded backup routes for status, create, download, and restore. Backups are ZIP archives containing `server.sqlite`, `import_plans/`, `libraries/`, `media/`, `bundles/`, `settings/`, and `backup_manifest.json`; nested `backups/` content is excluded.
- Restore safety: exact confirmation phrase `RESTORE LOCAL DATA`, ZIP path/root validation, encrypted-entry rejection, SQLite integrity check, staging plus rollback restore, and runtime directory reinitialization are implemented.
- Runtime storage: `settings/` is now part of the runtime directory set so local settings are preserved by backup/restore.
- Frontend: added the `Backups` workspace under the Web/Admin shell with data-directory display, downloadable backup table, create backup action, ZIP restore upload, and exact-confirmation gating.
- Verification: W18 focused pytest 8 passed; backend full pytest 142 passed; backend compileall and pip check passed; frontend clean temp-copy lint/typecheck/Vitest 33/build/audit passed; real Uvicorn W18 create/download/reject/mutate/restore smoke passed; real Chrome browser QA passed desktop and 390px mobile flows; root `check_template.py` and `check_app_clean.py APP` passed with 0 errors / 0 warnings.
- QA: see `docs/qa/QA_2026-05-12_W18_backup_restore.md`.

## 2026-05-12 W20 Security Boundary Update

- Status: W20_complete. Security Rules 涓?Local-Network Boundaries 宸茶惤鍦板埌 `APP/local_web_admin_server`銆?
- Backend: added shared `SecurityBoundaryMiddleware` for localhost-only admin UI/docs/static/admin operation surfaces while preserving LAN access for mobile/discovery APIs; added restricted CORS parsing/reporting and global security headers.
- API contract: `/api/health` and `/api/server/info` now include `security_boundary` with local/LAN scope, localhost-only admin access, bearer-session mobile API access, disabled public internet, CORS allowed/rejected origins, security headers, and warnings.
- Frontend: Settings page now shows the W20 security rules and CORS boundary; existing Backups workspace remains wired into the shell and under the same localhost-only management boundary.
- Verification: W20 focused pytest 4 passed; W20+backup+dashboard focused 12 passed; backend full pytest 135 passed; frontend clean temp-copy lint/typecheck/Vitest 31/build/audit passed; real Uvicorn W20 smoke passed health/mobile/docs/security headers/CORS; compileall, pip check, debug scan, source secret-shape scan, final `check_template.py`, and final `check_app_clean.py APP` passed.
- QA: see `docs/qa/QA_2026-05-12_W20_security_boundaries.md`.

## 2026-05-12 W17 Update

- Status: W17_complete. Export Final Library Excel and Import Plan Excel are now covered for `APP/local_web_admin_server`.
- Backend: added `GET /api/library/final-library.xlsx` and `backend/app/services/library_exports.py`; the export reads the active built library and emits an XLSX attachment with `ExportSummary` plus one sheet per mobile group.
- Export contract: group sheets use the fixed W07 input schema plus `source_excel_file`, `source_sheet_name`, and `source_row_number`; duplicate group names are de-duped as valid Excel sheet names; user learning/progress state is excluded.
- Import Plan Excel remains the W09 workbook export and was rerun as part of W17 regression coverage.
- Frontend: the Web/Admin shell exposes `Export Final Library Excel` only when the server reports an active built library version.
- Regression fix while running the full W17 frontend suite: added the missing `BackupWorkspace` UI so existing W18 backup/restore tests pass against the mounted `Backups` section.
- Verification: W17/W12/W09 focused backend set 25 passed; backend full pytest 135 passed from a clean temp venv; `pip check` passed; frontend lint/typecheck/Vitest 31/build/audit passed; real Uvicorn W17 HTTP smoke passed; browser smoke with temp Vite + local Chrome downloaded a valid Final Library `.xlsx`.
- Environment note: a workspace-local `.venv` was corrupted by the synced folder during install, so final backend verification used `%TEMP%` and the partial local `.venv` was treated as generated cleanup.
- Deep recheck note: no W17 product bug was found. Failures during extra smoke were in the test harness/environment: case-sensitive header lookup in the smoke script, occupied/reserved frontend ports, Playwright Chromium install hang, and an overly broad heading locator.
- QA: see `docs/qa/QA_2026-05-12_W17_exports.md`.

## 2026-05-12 W19 Update

- Status: W19_complete. Tests, fixtures, and generated demo data are implemented for `APP/local_web_admin_server`.
- Added generated W19 demo data fixture: two real Excel workbooks with two sheets each, m/f/mf noun genders, exactly one intentional missing image warning and one intentional missing audio warning in the fixed plan, an intentional duplicate `card_key` case, and same-source-sheet cross-group reuse.
- Added W19 quality-gate tests: demo materialization, duplicate validation report, fixed import plan library build, auth registration, 3-device limit, sync latest-wins, and real bundle content checks.
- Full verification: W19 focused pytest 3 passed; parser/validation/library/auth/sync/W19 coverage set 57 passed; backend full pytest 138 passed after continuation fix; frontend temp-copy lint/typecheck/Vitest 33/build/audit passed; `pip check`, `compileall`, `git diff --check`, and real Uvicorn W19 HTTP smoke passed.
- Fixes found during regression: generated demo example audio is now populated so validation warnings are not noisy; `test_admin_serving.py` settings helper now matches current `ServerSettings`; two backup frontend tests query the level-1 `Backup and Restore` heading to avoid duplicate-heading ambiguity.
- QA: see `docs/qa/QA_2026-05-12_W19_tests_fixtures_demo_data.md`.

## 2026-05-12 W21 Update

- Status: W21_complete. Future Cloud/Sharing reserve is implemented as explicit local-only guardrails, storage/sync abstraction points, and regression tests; no cloud, sharing, marketplace, public profile, internet storage, payment, or subscription feature was implemented.
- Backend: `/api/server/info` exposes local-only capabilities; `LocalStoragePaths` centralizes runtime data-dir path resolution; library build/import plan paths use that abstraction; sync service depends on a `SyncStateStore` protocol; auth/library schemas use explicit identifier aliases.
- Frontend: fixed W18 Backups heading ambiguity by renaming the inner panel heading to `Local Backup Status`, keeping the page `h1` as `Backup and Restore`.
- Verification: W21 focused pytest 6 passed; backend full pytest 135 passed; frontend lint/typecheck/Vitest 31/build passed. Final root/app clean checks are recorded in `docs/qa/QA_2026-05-12_W21_future_boundaries.md`.

## 2026-05-12 W10 Final Deep Recheck Update

- Status: W10_complete, final rechecked after the user's repeated request to test/fix until behavior is confirmed.
- Fix: real Uvicorn POST `/api/validation/report` no longer leaks a SQLite foreign-key `500` when `import_plan_id` is missing; it returns `400`, while detached reports without `import_plan_id` still save normally.
- Fix: Windows installer log names now include a short GUID suffix and the unknown-option test only counts the matching failure log, removing a full-regression flake; BAT CRLF compatibility remains covered.
- Locked behavior: warning-only filters hide duplicate rows/panels for the filtered view but keep the full-report build gate blocked when hidden duplicate errors still exist.
- Verification: W10 focused pytest 8 passed; backend full pytest 111 passed; frontend lint/typecheck/Vitest 27/build passed; production FastAPI/Uvicorn smoke passed static admin index, JS asset, validation POST/GET/filter/CSV, missing import plan `400`, persisted group duplicate boundaries, and final root checks.
- Cleanup: generated `.venv`, `node_modules`, `dist`, caches, installer logs, and smoke data were removed; `python scripts\check_template.py` and `python scripts\check_app_clean.py APP` both returned 0 errors / 0 warnings.
- QA: see `docs/qa/QA_2026-05-12_W10_validation_report.md`.

## 2026-05-12 W12 Second Deep Recheck Update

- Status: W12_complete, rechecked again with real `uvicorn` HTTP behavior.
- Fix: library version hashing now includes high-resolution build time and processed media checksums, so same-second rebuilds and same-path media byte changes move the visible version as well as the bundle checksum.
- Tests added: same-second same-payload rebuild version movement and same-second media-byte change version/checksum movement.
- Verification: W12 focused pytest 11 passed; W12+W13 focused pytest 18 passed; database+validation focused pytest 17 passed; backend full pytest 110 passed; compileall and pip check passed; frontend clean-copy lint/typecheck/Vitest 27/build/audit passed; real `uvicorn` W12 smoke passed; root checks and APP clean passed.
- QA: see `docs/qa/QA_2026-05-12_W12_library_build.md`.

## 2026-05-12 Current Web/Admin Runtime Recheck

- Status: current worktree runtime verified after the user's request to keep testing/fixing until behavior is confirmed.
- Verification: clean temp copy backend full pytest 108 passed; `pip check` and `compileall` passed; frontend clean temp copy `npm ci`, audit, lint, typecheck, Vitest 27, and production build passed.
- Runtime smoke: real Vite on `127.0.0.1:5215` and real FastAPI/Uvicorn on `127.0.0.1:18955` passed `/api/health`, admin `/`, built JS asset, and unknown API 404.
- W09 smoke: real HTTP create/list/export JSON/export XLSX/duplicate/get passed; exported XLSX opened with `openpyxl` and contained `PlanSummary`, `MobileGroups`, `GroupSheets`, `SourceSheets`, and `ValidationSummary`.
- Cleanup: generated `.venv`, `node_modules`, `dist`, cache, and log artifacts were cleaned; final `check_template.py`, `check_app_clean.py APP`, `git diff --check`, debug scan, and secret-shape scan passed.
- QA: see `docs/qa/QA_2026-05-12_current_web_admin_runtime_recheck.md`.

## 2026-05-12 W04 Final Behavior Recheck

- Status: W04_complete, rechecked after the user's request to real-test or pseudo-real-test until behavior is known.
- Bug found and fixed: concurrent new-device logins could previously allow two simultaneous fourth-device attempts to both succeed, leaving 4 active devices. Device/session creation now runs in one SQLite `BEGIN IMMEDIATE` transaction.
- Regression coverage: added concurrent device-limit test plus existing missing Bearer, duplicate username case-insensitivity, same-device re-login token revocation, expired-device slot release, validation, logout, force logout, and expired session checks.
- Verification: W04 focused pytest 16 passed; backend full pytest 108 passed; real Uvicorn behavior smoke passed; real Uvicorn concurrent-device smoke passed 30 attempts with exactly one success and one 403 per race; frontend clean temp copy lint/typecheck/Vitest 27/build/audit passed; `pip check`, `compileall`, secret scan, `check_template.py`, and `check_app_clean.py APP` passed.

## 2026-05-12 W15 Deep Recheck Update

- Status: W15_complete, deep rechecked after the user's "continue checking until perfect" request.
- Fix: Users active device counts now use the same unrevoked, unexpired session semantics as the Devices page, so expired sessions no longer appear as active devices.
- Tests added/expanded: non-local admin `403`, expired-session device count/status, frontend display-name edit, and frontend deactivate account flow.
- Verification: W15 focused backend 8 passed; backend full pytest 103 passed; frontend lint/typecheck/Vitest 26/build/audit passed; production FastAPI + Playwright browser smoke on `127.0.0.1:18766` passed with create user, edit display name, reset password, registration toggle, force logout, desktop/mobile screenshots, no console/network errors, no visible password leak, and no horizontal overflow.
- QA: see `docs/qa/QA_2026-05-12_W15_user_device_management.md`.

## 2026-05-12 W09 Deep Recheck Update

- Status: W09_complete, deep rechecked after the user's "continue and inspect until perfect" request.
- Scope: Import Plan save/list/load/update/duplicate/delete, JSON import/export, Excel `.xlsx` export, and the `Import Plans` admin UI in `APP/local_web_admin_server`.
- Fixes: removed a blocking `import_uploads.py` syntax error; added real workbook-open coverage; added frontend JSON import/update/duplicate/delete tests; made JSON file import fall back to `FileReader`; added default XLSX styles; fixed validation issue group metadata persistence uncovered by full regression.
- Additional fix: duplicate names now stay within the 120-character plan-name limit even when the source plan name is already at the maximum length.
- Real smoke: temporary FastAPI server with temporary data dir passed create/load/export JSON/export XLSX/import JSON/duplicate/delete; exported API workbook opened with `openpyxl`.
- Browser E2E: temporary Vite + EdgeCore/Playwright completed save, load, update, duplicate, download JSON, download Excel, import JSON, delete, desktop screenshot, and mobile screenshot. The DELETE path explicitly returned 204; a Chromium/Vite `net::ERR_ABORTED` event for that successful 204 was recorded as benign only after the 204 assertion.
- Verification: W09 focused pytest 12 passed; W09+validation/database targeted regression 27 passed; backend full pytest 110 passed; frontend clean temp copy lint/typecheck/Vitest 27/build passed; real HTTP edge smoke and browser long-name E2E passed; `python scripts/check_template.py` and `python scripts/check_app_clean.py APP` both passed with 0 errors / 0 warnings.
- QA: see `docs/qa/QA_2026-05-12_W09_import_plans.md`.

## 2026-05-12 W13 Deep Recheck Update

- Status: W13_complete, deep rechecked. Mobile API for Discovery, Auth, Library, and Sync remains implemented in `APP/local_web_admin_server`.
- Contract: `/api/mobile/health`, `/api/mobile/server/info`, `/api/mobile/auth/*`, `/api/mobile/library/version|manifest|bundle`, `/api/mobile/sync/push|pull|full`, and compatibility `/api/sync/push|pull|full` are present in the actual FastAPI OpenAPI route table.
- Real smoke: temporary uvicorn server with temporary data dir passed discovery, Bearer protection, registration, session refresh, library build/version/manifest/bundle download, sync push/pull/full, latest-wins stale rejection, invalid payload rejection, invalid token rejection, mismatched-device rejection, and sqlite persistence/logging checks.
- Verification: W13+sync pytest 14 passed; adjacent auth/library/health/database/validation pytest 45 passed; backend full pytest 103 passed; frontend clean temp copy `npm.cmd ci`, lint, typecheck, Vitest 26, build, and audit passed; `python scripts/check_template.py` and `python scripts/check_app_clean.py APP` both passed with 0 errors / 0 warnings.
- Cleanup: generated `APP/local_web_admin_server/frontend/node_modules` and `APP/local_web_admin_server/frontend/dist` were removed so APP stays clean.
- Final behavior pass: after the user's follow-up request, backend full pytest, `pip check`, `compileall`, a second real uvicorn HTTP smoke, frontend clean-copy verification, and root/app hygiene were rerun. Sync-disk generated `frontend/node_modules`, `frontend/dist`, and `.venv` reappeared during verification, were deleted again, and final `check_template.py` / `check_app_clean.py APP` returned 0 warnings.
- QA: see `docs/qa/QA_2026-05-12_W13_mobile_api.md`.

## 2026-05-12 W12 Deep Verification Update

- Status: W12_complete, deep rechecked. Library Build, Versioning, Manifest, and Bundle remain implemented in `APP/local_web_admin_server`.
- Fix: rebuilds now delete server-side mobile groups that are absent from the new build, which also cascades stale `card_group_memberships` and group-specific `user_group_removals`; card-level user state remains preserved.
- Fix: fresh database initialization now includes `validation_issues.group_id/group_name`, matching the W10 validation repository contract.
- Verification: W12 focused pytest 9 passed; W12+W13 focused pytest 16 passed; database+validation focused pytest 17 passed; backend full pytest 101 passed; compileall and pip check passed; frontend clean-copy lint/typecheck/Vitest 25/build/audit passed; TestClient pseudo-real W12 smoke passed.
- QA: see `docs/qa/QA_2026-05-12_W12_library_build.md`.

## 2026-05-12 W15 Update

- Status: W15_complete. User and Device Management UI/API is implemented in `APP/local_web_admin_server`.
- Backend: added local-admin guarded `/api/admin/users`, `/api/admin/devices`, `/api/admin/settings/mobile-registration`, password reset, user active/deactivate, and device force-logout endpoints. Passwords are never returned; device identifiers are masked with `device_id_short`.
- Frontend: added `Users` and `Devices` workspaces under the existing W05 shell. Users page covers account directory, create user, edit display name, reset password, activate/deactivate, and mobile registration toggle. Devices page covers device sessions, masked fingerprint, active/logged-out status, and force logout.
- Security boundary: W15 admin routes are now covered by the W20 centralized localhost-only admin boundary; LAN callers receive 403 for admin actions while mobile APIs remain LAN-accessible through bearer-session routes.
- Verification: backend full pytest 103 passed; frontend lint/typecheck/test/build/audit passed with 26 Vitest tests and 0 vulnerabilities; browser smoke passed on `127.0.0.1:18766` with no console/network errors, no password echo, and no desktop/mobile horizontal overflow; root checks and APP clean passed with 0 warnings. See `docs/qa/QA_2026-05-12_W15_user_device_management.md`.
- Next: wait for the user's next Wxx/Mxx instruction. W20 security boundaries are complete; if returning to bootstrap order, continue M00 Flutter project setup.

鐢ㄩ€旓細淇濆瓨褰撳墠椤圭洰鐘舵€併€傛柊绐楀彛鎺ュ姏鏃跺厛璇绘湰鏂囦欢銆?

## 褰撳墠闃舵

- 鐘舵€侊細W00_complete + W01_complete + W02_complete + W03_complete + W04_complete + W05_complete + W06_complete + W07_complete + W08_complete + W09_complete + W10_complete + W11_complete + W12_complete + W13_complete + W14_complete + W15_complete + W17_complete + W19_complete
- 褰撳墠鐒︾偣锛氱敤鎴锋湰杞姹傜殑 W17 Export Final Library Excel and Import Plan Excel 宸插畬鎴愶紱Final Library XLSX銆両mport Plan XLSX regression銆佸叏閲忓悗绔?鍓嶇鍥炲綊鍧囬€氳繃銆傜瓑寰呯敤鎴锋寚瀹氫笅涓€妯″潡锛涘師 bootstrap 椤哄簭浠嶅缓璁户缁?M00 Flutter 宸ョ▼鍒濆鍖栥€?
- 褰撳墠鏈€楂樹紭鍏堢骇锛氭寜鐢ㄦ埛褰撳墠 Wxx/Mxx 鎸囦护鎵ц锛涜嫢鏃犳柊鎸囦护锛屽洖鍒?M00锛岀劧鍚庣户缁?M01/M02 mobile 鏁版嵁妯″瀷銆?

## 宸茬‘瀹氫簨瀹?

- 椤圭洰鐩爣锛氭硶璇悕璇嶈瘝姹囬棯鍗″涔犵郴缁熴€?
- 鏋舵瀯锛氭湰鍦?Web 绠＄悊鍙?鏈嶅姟鍣?+ Flutter 鎵嬫満 App銆?
- Web/Admin 鎶€鏈爤锛欶astAPI + SQLite + React/Vite/TypeScript銆?
- Mobile 鎶€鏈爤锛欶lutter stable锛沬Phone 绔栧睆浼樺厛锛孉ndroid 鍏煎锛屾渶浣?iOS 18.0銆?
- 褰撳墠鍐呭锛欶rench nouns锛涜緟鍔╄瑷€ Chinese + English銆?
- 绗竴鐗堬細local-only锛屼笉鍋氬叕缃戜簯绔?甯傚満/鍏紑鍒嗕韩銆?
- 鍏抽敭閿細`card_key` 蹇呴』绋冲畾涓斿甫 `_fr` 鍚庣紑銆?
- 杩愯鏂瑰紡锛歴erver 鏈湴鍚姩锛宎dmin UI 娴忚鍣ㄦ墦寮€锛宮obile 鍚?Wi-Fi 璁块棶銆?
- 娴嬭瘯鏂瑰紡锛歱ytest + frontend lint/typecheck/test/build + flutter analyze/test/build銆?
- W00 鐘舵€侊細`APP/local_web_admin_server` 宸叉湁 FastAPI backend銆丷eact/Vite/TypeScript frontend銆佸彲閰嶇疆 runtime data dir銆佹牴绾?`start_local_web_admin.bat` 涓庨」鐩?`.gitignore`銆?
- W01 鐘舵€侊細Windows installer/start scripts 宸插寮猴紝鍖呭惈绠＄悊鍛樻彁鏉冦€佹绉掔骇+GUID installer log銆乄indows/鏋舵瀯/缃戠粶妫€鏌ャ€亀inget/App Installer repair銆佸畼鏂?installer fallback銆丳ATH refresh銆乥ackend/frontend dependency install銆佹崯鍧?`.venv` 鑷姩閲嶅缓涓?pip/install 澶辫触閲嶈瘯涓€娆°€乫rontend build 澶辫触鏄惧紡澶辫触銆乸rod 缂哄皯 frontend build 鏃惰嚜鍔ㄦ瀯寤烘垨鏄庣‘澶辫触銆侀潪瀹夎 `--check-only` 楠岃瘉銆佽嚜鍔ㄥ寲 `--no-pause`锛屼互鍙?`--prod`/`--dev` 鍚姩妯″紡锛涘凡琛ュ厖 W01 pytest 瑕嗙洊 BAT 鍙傛暟銆侀潪绠＄悊鍛樿瘖鏂€佸畨鍏ㄦ壂鎻忎笌 CRLF line endings銆?
- W02 鐘舵€侊細FastAPI server core 宸叉敮鎸?`python -m backend.app` 鍚姩銆佸彲閰嶇疆 host/port銆佹竻鏅?LAN 鏆撮湶璀﹀憡銆乣/api/health`銆乣/api/server/info`銆乵DNS best-effort discovery銆丄PI JSON 404 fallback銆丗astAPI serving built frontend銆?
- W03 鐘舵€侊細SQLite 鍒濆 schema銆丼QL migration runner銆乴egacy auth schema 鍏煎杩佺Щ銆乴egacy checksum repair銆乫ailed migration rollback銆乺untime DB 鍒濆鍖栧拰鍩虹 repositories 宸插畬鎴愶紱`schema_migrations` 璁板綍 version/checksum锛宑ontent tables 涓?user state tables 鍒嗙銆?
- W04 鐘舵€侊細Auth/users/password/session/device backend 宸插畬鎴愶紱鏀寔 register/login/logout/refresh/session API锛屽瘑鐮?salted PBKDF2-SHA256 hash锛宻ession token 浠呭瓨 hash锛?0 澶?session refresh锛? active devices 涓婇檺锛宔xisting-device re-login锛宍allow_mobile_registration`锛屼互鍙?service-level force logout銆?026-05-12 澶嶆煡淇骞跺彂鏂拌澶囩櫥褰曠珵鎬侊細device/session creation 宸插悎骞朵负鍗曚釜 SQLite `BEGIN IMMEDIATE` 鍐欎簨鍔★紝鐪熷疄骞跺彂 HTTP smoke 30 娆″潎淇濇寔 3 鍙颁笂闄愩€?
- W05 鐘舵€侊細Web/Admin 鍓嶇宸茶惤鍦?deep navy sidebar銆亀arm surface workspace銆乧hampagne gold accent銆侀《閮?server status/LAN URL/library version銆佸畬鏁?W05 sidebar 瀵艰埅鍜?page-specific workspace shell锛涢《閮?LAN URL 浠?`/api/health` 鐨?`lan_url/local_url` 鍔ㄦ€佹樉绀猴紝涓嶅啀纭紪鐮佺鍙ｃ€?
- W06 鐘舵€侊細Import Library workspace 宸叉敮鎸佸涓?Excel workbook 涓婁紶銆乻heet row count 灞曠ず銆乺esource folder/ZIP 涓婁紶銆乮mage/audio asset scan銆丒xcel media filename 绮剧‘鍖归厤锛屼互鍙?missing media warnings锛涘悗绔?API 涓?`/api/import/excel-files` 涓?`/api/import/resources`銆?
- W06 鏈€缁堝楠岃ˉ鍏咃細2026-05-12 鐢ㄦ埛瑕佹眰鍐嶆閲嶅娴嬭瘯鍚庯紝宸茶ˉ寮哄墠绔?upload input 閲嶉€夊悓鏂囦欢銆乪rror fallback銆亀arning table key锛屽苟琛ュ厖 Excel 鎹熷潖 workbook 瀹归敊涓?Windows 鑴氭湰鑷姩鍖栭獙璇侊紱鍚庣瀹屾暣 pytest 51 passed锛孎astAPI/Vite runtime smoke銆佸墠绔?lint/typecheck/test/build/audit銆佹牴妫€鏌ヤ笌 APP clean 鍧囬€氳繃銆?
- W06 鐪熷疄娴忚鍣ㄨˉ鍏咃細2026-05-12 宸茶ˉ鍏呭唴鑱?favicon 骞堕€氳繃鐪熷疄 Chrome headless production smoke锛涜鐩?Web/Admin 椤甸潰鍔犺浇銆両mport Library 瀵艰埅銆丒xcel file input 涓婁紶銆乑IP file input 涓婁紶銆乣missing.mp3` warning UI锛屼互鍙?console/network 4xx/5xx 妫€鏌ャ€?
- W07 鐘舵€侊細`APP/local_web_admin_server/backend/app/importers/excel_parser.py` 宸插疄鐜?Excel workbook/sheet/card 瑙ｆ瀽銆佸浐瀹氬垪鏍￠獙銆乽nexpected/duplicate column schema issues銆乻chema 閿欒涓嬩繚鐣欓潪绌?`row_count`銆佽绾?validation issues銆乣card_key` `_fr` 鍚庣紑鏍￠獙銆乣initial_familiarity` 榛樿 0/鑼冨洿鏍￠獙銆佺┖ audio warning銆乻ource metadata锛涗笉鍙鍙?workbook 浼氳繑鍥?`workbook_read_error`锛屼笉浼氫腑鏂悗缁?workbook 鎵归噺瑙ｆ瀽銆?
- W08 鐘舵€侊細Import Library workspace 宸叉帴鍏?Sheet 鍒?Mobile Group 鏋勫缓鍣紱鍙充晶 source sheets 鍙嫋鎷?鎸夐挳娣诲姞鍒板乏渚?mobile groups锛宻ource sheet 鍙鍒跺埌澶氫釜 groups锛屽悓涓€ group 鍐呮嫆缁濋噸澶?source sheet锛涙敮鎸佹坊鍔?鍒犻櫎 group銆佺紪杈?group name銆乬roup 榛樿鍚嶈窡闅忛《閮?sheet銆乬roup 鍐?sheet 涓婁笅閲嶆帓銆乽sage badges銆乧ard count estimate銆乬roup 鍐呴噸澶?`card_key` build readiness 闃绘柇鎻愮ず涓庢潵婧愯灞曠ず銆備笂浼?sheet summary 鐜板湪杩斿洖 `card_key_references` 渚涘墠绔娴嬮噸澶嶃€?
- W09 鐘舵€侊細Import Plan 鍚庣 API 宸叉敮鎸?save/list/load/update/duplicate/delete銆丣SON import/export銆丒xcel `.xlsx` export锛涘綋鍓嶄繚瀛樺埌 runtime `import_plans/` JSON 鏂囦欢锛屽鍑虹殑 Excel 鍖呭惈 `PlanSummary`銆乣MobileGroups`銆乣GroupSheets`銆乣SourceSheets`銆乣ValidationSummary`銆傚墠绔?`Import Plans` 椤甸潰宸叉敮鎸?saved plan table銆丣SON editor銆佸鍏?JSON銆佷繚瀛?鏇存柊/澶嶅埗/鍒犻櫎銆佸鍑?JSON/Excel銆?
- W11 鐘舵€侊細濯掍綋璧勬簮瀵煎叆宸叉敮鎸?folder-style 鏂囦欢涓?ZIP锛涘浘鐗?闊抽鎸夌被鍨嬪鍒跺埌 runtime `media/images/`銆乣media/audio/`锛屼繚鐣欏畨鍏?relative path锛屽苟杩斿洖 `stored_path`銆乣sha256`銆乻ize銆乻ource_type锛汦xcel 寮曠敤浼氫骇鐢?invalid media filename error銆乵issing image/audio warning銆乽nreferenced media info锛沍IP 鎴愬憳浼氬厛瀹屾暣瀹夊叏鏍￠獙锛宲ath traversal 涓嶄細閮ㄥ垎钀界洏锛涜祫婧愯姹傚厛鍐欏叆 staging锛屽叏閮ㄦ牎楠岄€氳繃鍚庢墠鎻愪氦鍒?stable media锛屽け璐ヨ姹備笉浼氳鐩栧凡鏈夊獟浣撴垨鐣欎笅鍗婃瀵煎叆銆?
- W13 鐘舵€侊細Mobile API 宸插畬鎴愶紱`/api/mobile/auth/*` 澶嶇敤 W04 auth contract锛宍/api/mobile/library/version|manifest|bundle` 闇€瑕?Bearer session 骞惰繑鍥?active library manifest/bundle锛宍/api/mobile/sync/push|pull|full` 涓?`/api/sync/*` 鍏辩敤 sync service/repository锛沺rotected 鎴愬姛璇锋眰鍒锋柊 30 澶?session锛宻ync 鍐欏叆 user-state tables 涓?sync logs/events锛屽苟鎸夋渶鏂?`updated_at` 鑳滃嚭銆?
- W14 鐘舵€侊細Sync Engine 涓?Conflict Resolution 宸插畬鎴愶紱`/api/sync/push|pull|full` 涓?`/api/mobile/sync/push|pull|full` 鍏辩敤鍚屼竴 service/repository锛岃鐩?`user_card_states`銆乣user_group_removals`銆乣user_element_visibility_states`銆乣user_image_states`銆乣user_text_overrides`锛涘悓姝ユ椂闂寸粺涓€瑙勮寖鍖栦负 UTC 鍚庡瓨鍌?姣旇緝/鎷夊彇锛屾渶鏂?`updated_at` 鑳滃嚭锛宻tale update 璁″叆 ignored/rejected锛沬nvalid token銆乵ismatched `device_id`銆乽nknown card/group銆乮nvalid familiarity/field/element/image/timestamp/missing override 鍧囨嫆缁濅笖涓嶈惤搴擄紱鎴愬姛 sync 鍒锋柊 30 澶?session 骞舵洿鏂?device `last_seen_at`銆?
- W19 鐘舵€侊細Tests銆丗ixtures 涓?Demo Data 宸插畬鎴愶紱`backend/tests/fixtures/w19_demo_data.py` 杩愯鏃剁敓鎴愮湡瀹?`.xlsx`銆乵edia銆乥roken/fixed import plan锛沗backend/tests/test_w19_demo_data.py` 瑕嗙洊 demo 鏁版嵁銆乨uplicate validation銆乫ixed-plan build銆乤uth/device limit銆乻ync latest-wins銆?

## 褰撳墠椋庨櫓

| 椋庨櫓 | 绛夌骇 | 鐘舵€?| 澶勭悊鏂规 |
|---|---|---|---|
| 涓ょ API contract 婕傜Щ | P0 | mitigated_web | W13 宸茶ˉ Mobile API contract tests锛汳obile 绔疄鐜?M03/M04/M05 鏃朵粛闇€鍙屼晶鑱旇皟 |
| `card_key` 瑙勫垯閬楁紡 | P0 | mitigated_web | W07 parser 寮哄埗 `_fr`锛沇08 plan builder 妫€娴?group 鍐呴噸澶?`card_key`锛沇03 schema 浣跨敤绋冲畾 `card_key` 澶栭敭/鍞竴閿?|
| UI 琚?Codex 鑷敱璁捐 | P1 | mitigated_web | W05 宸插畬鎴?Web/Admin shell锛汳obile 浠嶉渶 M07 design system |
| Windows 鐜宸紓 | P1 | mitigated | W01 宸插姞鍏?robust installer銆乴ogs銆亀inget repair銆乷fficial fallback锛涗粛闇€鐪熷疄骞插噣 Windows 11 鏈哄櫒楠屾敹 |
| 鏈湴 LAN 瀹夊叏杈圭晫妯＄硦 | P1 | mitigated_core | W02 宸叉樉绀?LAN 鏆撮湶璀﹀憡涓庢墜鍔ㄨ繛鎺ヤ俊鎭紱W20 宸茶ˉ榻?admin localhost-only銆乺estricted CORS銆乻ecurity headers 涓庡彲瑙佺姸鎬?|
| SQLite schema 婕旇繘婕傜Щ | P1 | mitigated_core | W03 宸插姞鍏?SQL migration runner銆乧hecksum銆乴egacy checksum repair銆乫ailed migration rollback銆乴egacy schema 鍏煎娴嬭瘯锛涘悗缁?schema 鍙樻洿蹇呴』鏂板缓 migration |
| Import Plan 瀛樺偍杩佺Щ | P2 | active | W09 褰撳墠浣跨敤 runtime JSON 鏂囦欢锛涜嫢鍚庣画瑕佹眰缁熶竴 SQLite `import_plans` 琛紝闇€瑕佽ˉ杩佺Щ/瀵煎叆鐜版湁 JSON 鐨勫吋瀹归€昏緫 |

## 鏈€杩戜竴娆℃湁鏁堟帴鍔涙憳瑕?

- 鏃ユ湡锛?026-05-12
- 浠诲姟锛氭寜鐢ㄦ埛鎸囦护瀹炵幇 W20 Security Rules 涓?Local-Network Boundaries锛屽苟閲嶅楠岃瘉鍒板綋鍓?Web/Admin 鏍戠ǔ瀹氥€?
- 缁撴灉锛歐20 security boundary middleware銆乺estricted CORS銆乻ecurity headers銆乴ocalhost-only admin surface銆丩AN mobile API boundary銆乣security_boundary` API 鐘舵€佷笌 Settings UI 宸插畬鎴愶紱backend full pytest 135 passed锛宖rontend clean temp-copy lint/typecheck/Vitest 31/build/audit 閫氳繃锛宺eal Uvicorn W20 smoke 閫氳繃锛屾渶缁堟牴妫€鏌ヤ笌 APP clean 鍧?0 errors / 0 warnings銆傝瑙?`docs/qa/QA_2026-05-12_W20_security_boundaries.md`銆?
- 涓嬩竴姝ワ細绛夊緟鐢ㄦ埛鎸囧畾涓嬩竴 Wxx/Mxx锛涜嫢鍥炲埌鍘?bootstrap锛屽垯鍋?M00 Flutter 宸ョ▼缁撴瀯銆?

## 2026-05-12 W10 Update

- 鐘舵€侊細W10_complete锛涢噸澶?`card_key` 涓庢牎楠屾姤鍛?UI 宸茶惤鍦板埌 `APP/local_web_admin_server`銆?
- 鍚庣锛氭柊澧?validation report schema/service/repository/API锛屾敮鎸?latest report銆乻everity/file/sheet/card_key filters銆丆SV export銆乬lobal/group duplicate `card_key` location aggregation锛寃arning-only build gate 涓嶉樆濉炪€?
- 鍓嶇锛氭柊澧?Validation Report workspace锛屽寘鍚?summary銆乫ilters銆乮ssue table銆乨uplicate locations銆丆SV export銆丅uild Library gate锛屽苟鎺ュ叆鐜版湁 W05 shell 鐨?Validation 鍏ュ彛銆?
- 鍥炲綊锛歜ackend full pytest 101 passed锛沠rontend lint/typecheck/test/build 鍏ㄩ€氳繃锛?5 frontend tests passed锛沇10 focused tests 7 passed锛涚湡瀹?HTTP smoke 閫氳繃銆?
- 闄勫甫淇锛氫负璁╁叏閲忓洖褰掔ǔ瀹氾紝琛ラ綈 sync API/repository 钖勫眰銆乣last_studied_at` migration锛屼互鍙?mobile library manifest compatibility銆?

## 2026-05-12 W09 Verification Update

- 鐘舵€侊細W09_complete锛汭mport Plan save/load/import/export JSON/Excel 宸叉寜鐢ㄦ埛褰撳墠鎸囦护澶嶆牳瀹屾垚銆?
- 鍥炲綊锛歐09 focused backend pytest 9 passed锛涗娇鐢?`%TEMP%/french-vocab-backend-w09-venv` 骞插噣鐜璺戦€?backend full pytest 95 passed锛沠rontend lint/typecheck/test/build 鍏ㄩ€氳繃锛孷itest 22 passed銆?
- 澶囨敞锛氬悓姝ョ洏鍐?`APP/local_web_admin_server/.venv` 鏇惧嚭鐜颁緷璧栫洰褰曡绉婚櫎鐨勪笉绋冲畾鐜拌薄锛屾渶缁堝悗绔獙璇佷互涓存椂骞插噣 venv 涓哄噯锛涜瑙?`docs/qa/QA_2026-05-12_W09_import_plans.md`銆?

## 2026-05-12 W13 Update

- 鐘舵€侊細W13_complete锛汳obile API for Discovery/Auth/Library/Sync 宸茶惤鍦板埌 `APP/local_web_admin_server`銆?
- 鍚庣锛歚/api/mobile/auth/*` 涓?`/api/auth/*` 鍏辩敤 W04 auth锛沗/api/mobile/health`銆乣/api/mobile/server/info` 鎻愪緵 discovery-friendly aliases锛沴ibrary endpoints 闇€瑕?Bearer token 骞惰繑鍥?active manifest/bundle锛泂ync endpoints 鏀寔 push/pull/full銆乽ser-state 鍒嗙粍銆乴atest `updated_at` wins銆乺ejection details銆乻ync logs/events銆乻ession/device refresh銆?
- 鍥炲綊锛歚backend\tests\test_w13_mobile_api.py` 7 passed锛沗backend\tests\test_w13_mobile_api.py backend\tests\test_sync.py` 13 passed锛泇alidation persistence/database focused 17 passed锛沚ackend full pytest 101 passed锛沠rontend clean temp copy lint/typecheck/test/build passed, Vitest 22 passed锛沗python scripts/check_template.py` 涓?`python scripts/check_app_clean.py APP` 鍧囬€氳繃銆?
- 澶囨敞锛氬悓姝ョ洏鍐?frontend `node_modules` 鏈疆鍑虹幇缂哄け `eslint/package.json` 鐨勪緷璧栫洰褰曟崯鍧忥紝鏈€缁堝墠绔獙璇佷互 `%TEMP%/french-vocab-frontend-w13-verify-*` 骞插噣鍓湰涓哄噯锛涙簮鐮侀獙璇侀€氳繃銆?
## 2026-05-12 W14 Update

- 鐘舵€侊細W14_complete锛汼ync Engine 涓?Conflict Resolution 宸茶惤鍦板埌 `APP/local_web_admin_server`銆?
- 鍚庣锛氭柊澧?鍔犲浐 `/api/sync/*` 涓?`/api/mobile/sync/*` 鐨?push/pull/full锛屽悓姝?user-state tables銆佸啓鍏?sync events/logs銆佹寜鏈€鏂?`updated_at` 鑳滃嚭锛泂ync 鎴愬姛鍒锋柊 session expiry 涓?device `last_seen_at`锛涜姹?`device_id` 涓?session 璁惧涓嶄竴鑷存椂鎷掔粷銆?
- 鏍￠獙锛氳鐩?unknown/archived-known `card_key`銆乽nknown group銆乮nvalid familiarity銆乫ield銆乪lement銆乮mage index銆乼imestamp銆乵issing override text銆佸甫鏃跺尯 offset 鐨?`updated_at/since` UTC 瑙勮寖鍖栵紱鏃犳晥 change 涓嶈惤搴擄紝stale change 璁″叆 ignored/rejected銆?
- 鍥炲綊锛歐14 focused pytest 9 passed锛沇03/W04/W13/W14 focused pytest 42 passed锛沚ackend full pytest 110 passed锛沠rontend clean temp copy `npm ci`銆乴int銆乼ypecheck銆乂itest 27 passed銆乥uild銆乤udit 鍏ㄩ€氳繃锛汿estClient sync smoke 涓庣湡瀹?uvicorn HTTP offset smoke 鍧囬€氳繃锛沗python scripts/check_template.py` 涓?`python scripts/check_app_clean.py APP` 鍧?0 error / 0 warning銆?
- 澶囨敞锛氬悓姝ョ洏鍐?frontend `node_modules` 浼氬弽澶嶄涪澶?`.bin`/鍖呯洰褰曪紝鏈€缁堝墠绔獙璇佷互 `%TEMP%/french-vocab-frontend-w14-verify-*` 骞插噣鍓湰涓哄噯锛涙簮鐮侀獙璇侀€氳繃銆?
## 2026-05-12 W12 Update

- 鐘舵€侊細W12_complete銆侺ibrary Build銆乂ersioning銆丮anifest銆丅undle 宸茶惤鍦板埌 `APP/local_web_admin_server`銆?
- 鍚庣锛氭柊澧?`/api/library/build`锛屼粠宸叉牎楠岀殑 cards/groups/media 杈撳叆鐢熸垚 `content.sqlite`銆乣manifest.json` 鍜?zip bundle锛涜褰?`library_versions`锛屾洿鏂?active library锛涚己澶卞獟浣撲负 warning锛岃矾寰勯€冮€搞€乿alidation error銆乬roup 鍐呴噸澶?`card_key` 涓洪樆鏂紱閲嶅缓鍐呭鏃朵繚鐣?`user_card_states` 绛夌敤鎴风姸鎬併€?
- Mobile/API 鍏煎锛歚/api/library/version|manifest|bundle` 涓?`/api/mobile/library/version|manifest|bundle` 璇诲彇鍚屼竴 active library锛沵anifest 浼氳ˉ榻?`group_count/card_count/asset_count/bundle_sha256/bundle_url` 绛夊瓧娈点€?
- 鍥炲綊锛歐12 focused pytest 8 passed锛沇12+W13 focused pytest 15 passed锛沚ackend full pytest 95 passed锛? 涓笂娓?deprecation warning锛夛紱frontend clean temp copy `npm ci`銆乴int銆乼ypecheck銆乂itest 22 passed銆乥uild銆乤udit 鍏ㄩ€氳繃锛沗python scripts/check_template.py` 涓?`python scripts/check_app_clean.py APP` 鍧?0 error / 0 warning銆?
- 璇﹁锛歚docs/qa/QA_2026-05-12_W12_library_build.md`銆?

## 2026-05-12 W11 Verification Update

- 鐘舵€侊細W11_complete锛岀户缁娴嬪悗宸茶ˉ寮恒€傝祫婧愬鍏ユ敼涓?staging commit锛歠older/ZIP 濯掍綋鍏堝啓鍏?batch staging锛屽叏閮ㄨ矾寰勪笌 ZIP 鎴愬憳鏍￠獙閫氳繃鍚庢墠澶嶅埗鍒?stable `media/images/` / `media/audio/`銆?
- 淇锛氬け璐ヨ姹備笉浼氳鐩栧凡鏈?stable media锛屼笉浼氱暀涓嬪崐娆℃垚鍔熺殑濯掍綋锛涙病鏈?Excel references 鏃讹紝宸蹭笂浼犲獟浣撲細浣滀负 `unreferenced_media_info` 鏄剧ず锛屼笉鍐嶈鍒や负鏃犻棶棰樸€?
- 鍓嶇锛氳祫婧愪笂浼犱細浣跨敤 `file.webkitRelativePath || file.name` 浣滀负 multipart filename锛宖older upload 鐨?subfolder relative path 鍙紶鍒板悗绔€?
- 娣卞害澶嶉獙锛歐11 focused pytest 8 passed锛沇11 + library build 17 passed锛沇11 + parser 17 passed锛沚ackend full pytest 101 passed锛沠rontend clean temp copy lint/typecheck/build passed锛學11 focused Vitest 1 passed锛宖rontend full Vitest 25 passed锛汚PI 鎷熷疄娴嬭鐩?Excel + folder media + ZIP + invalid reference + invalid path/ZIP rollback锛涚湡瀹炰复鏃?Uvicorn HTTP smoke 閫氳繃锛沗pip check`銆乄11 code secret scan銆乫rontend `npm audit --package-lock-only --audit-level=moderate`銆乣git diff --check` 閫氳繃銆?
- 鏈€缁堝鏌ワ細鍐嶆澶嶉獙 W11 focused pytest 8 passed銆乥ackend full pytest 105 passed銆丄PI 鎷熷疄娴嬩笌鐪熷疄涓存椂 Uvicorn HTTP smoke 閫氳繃銆乫rontend clean copy lint/typecheck/build passed銆乄11 focused Vitest 1 passed銆乫rontend full Vitest 27 passed銆乣pip check`/frontend audit/secret scan/diff check 閫氳繃銆傚垵濮嬫牴妫€鏌ュ彂鐜?APP 鍐?`frontend/node_modules/.../lint.log` 浜х墿鍥炴疆锛屽凡鍦ㄦ敹灏炬竻鐞嗕腑澶勭悊銆?
- QA锛氳瑙?`docs/qa/QA_2026-05-12_W11_media_ingestion.md` 鐨?Deep Re-Verification銆?

## 2026-05-13 M04 Update

- 鐘舵€侊細M04_complete銆侻obile Library Download銆乂ersioning 涓?Import 宸茶惤鍦板埌 `APP/mobile_app`銆?
- 鎵嬫満绔柊澧?library import feature锛氳皟鐢?`/api/mobile/library/version|manifest|bundle`锛屽鐞?Bearer session銆?01/404/network/server 閿欒锛屾寜鏈湴 `current_library_version` 涓?`current_library_bundle_sha256` 鍒ゆ柇鏇存柊銆?
- Bundle import 鏀寔 W12 `library_bundle.zip`锛氭牎楠?zip銆侀樆姝?path traversal銆佹牎楠?bundle/media SHA256銆佽鍙?`manifest.json` 涓?`content.sqlite`锛屽苟鍙?fallback 璇诲彇 `content.json`锛涘獟浣撴寜 sha256 瀛樺叆鏈湴 `media_by_sha`锛屾湭鍙樺寲濯掍綋澶嶇敤鏈湴鏂囦欢銆?
- Merge 瑙勫垯锛氬悓 `card_key` 鏇存柊榛樿 content 浣嗕繚鐣?user state/text overrides锛涙柊鍗?seed initial familiarity锛涙柊鐗堟湰缂哄け鐨勬棫鍗℃爣璁?archived锛屼笉鍒犻櫎鐢ㄦ埛鐘舵€侊紱missing audio/image 淇濈暀鍙瘑鍒殑 missing asset state銆?
- 涓嬭浇绛栫暐锛氭敮鎸佽嚜鍔ㄤ笅杞芥垨 ask-before-update锛涘ぇ鍨嬮潪 Wi-Fi 涓嬭浇浼氭姏鍑?explicit confirmation required锛屼氦缁欏悗缁?Settings/UI 灞曠ず纭銆?
- 楠岃瘉锛歚flutter analyze` 閫氳繃锛汳04 focused Flutter tests 9 passed锛沠ull mobile `flutter test --reporter expanded` 70 passed锛沇eb/Admin W12/W13 focused pytest 18 passed锛沗flutter build apk --debug` 鍥犳湰鏈烘棤 Android SDK / `ANDROID_HOME` 鍦ㄧ紪璇戝墠闃绘柇锛沗check_template.py` 涓?`check_app_clean.py APP` 鍧?0 error / 0 warning銆?
- QA锛歚docs/qa/QA_2026-05-13_M04_library_download_import.md`銆?

## 2026-05-13 Mobile Sync Pending P1 Update

- Status: mobile sync/pending-count P1 follow-up complete in `APP/mobile_app`.
- Implemented: pending sync queue coalescing by `user_id + entity_type + entity_key`, migration-time duplicate pending cleanup, partial unique pending index, real pending-count reader in `AppStateController`, shared `UserStateSyncCoordinator`, bootstrap wiring, and pending refresh from learning score/delete/restore plus Settings manual sync.
- Tests: focused sync/data tests 19 passed; `flutter analyze --no-pub` no issues; full `flutter test --no-pub --reporter expanded` 181 passed; `flutter build apk --debug --no-pub` passed after `flutter pub get`.
- Cleanup: generated build artifacts were removed with `flutter clean`, then dependencies restored with `flutter pub get`; final `check_template.py` 0 errors / 0 warnings; final `check_app_clean.py APP` 0 errors / 4 token-keyword warnings for existing/session-token code requiring human review.
- Next opportunities: documented 10 more improvements in `docs/qa/QA_2026-05-13_mobile_sync_pending_p1_and_next_10.md`.

## 2026-05-13 Mobile Follow-up Optimizations Update

- Status: follow-up optimization implementation and verification complete in `APP/mobile_app`.
- Implemented: file-backed library bundle download/import, Settings server action controller extraction, Card Edit pending-count refresh after text override save/restore, non-fatal error reporting for Settings/Card Edit/Learning/Recovery, release fallback `ErrorWidget`, Riverpod provider failure observer, and bootstrap partial-resource cleanup on startup failure.
- Tests: focused Settings/library/Card Edit/bootstrap tests passed; `flutter analyze --no-pub` no issues; full `flutter test --no-pub --reporter expanded` 184 passed; `flutter build apk --debug --no-pub` passed with only Java source/target 8 deprecation warnings.
- Cleanup: `flutter clean` plus generated `build/.cxx` and `.dart_tool/flutter_build` cleanup; `flutter pub get` restored dependencies; final `check_template.py` and `check_app_clean.py APP` both 0 errors / 0 warnings.
- QA: `docs/qa/QA_2026-05-13_mobile_followup_optimizations_verification.md`.
