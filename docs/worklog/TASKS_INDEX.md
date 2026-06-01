# docs/worklog/TASKS_INDEX.md

> 2026-05-13 M11: Flashcard Interactions and Gesture Conflict Rules implemented and rechecked for `APP/mobile_app`; controller/widget coverage includes hide/reveal, noun bubble, swipe thresholds, image/previous conflict, audio tap isolation, compact 390 x 844 viewport, and no confirmation after familiarity 10. Flutter analyze passed, M11 focused tests passed 6 tests, full mobile tests passed 76 tests, debug APK build passed with E-drive `PUB_CACHE`, and root/APP clean checks passed.
> 2026-05-13 M14: Mobile Audio Playback implemented and rechecked. `flutter analyze --no-pub` passed, focused M14 tests passed, full mobile `flutter test --no-pub --reporter expanded` passed 79 tests, Android `flutter build apk --debug` passed, and root template/APP clean checks passed. Physical speaker playback remains unrun because no Android/iOS device or emulator is available.

> 2026-05-13 M03: Mobile Server Discovery, Login, Sessions, and Device Limit implemented and rechecked. `flutter analyze` passed, full `flutter test` passed 63 tests, backend focused health/auth/W13 mobile API tests passed 27 tests, real Uvicorn auth/device-limit smoke passed, and root template/APP clean checks passed. Android debug APK build is blocked by missing Android SDK / `ANDROID_HOME`.

> 2026-05-12 W20 continuation recheck: fixed final-library Excel export LAN boundary, CORS preflight security headers, and security-boundary 403 logging; W20 focused 5 passed, backend full 138 passed, frontend clean-copy Vitest 33/build/audit passed, real Uvicorn HTTP smoke, remote-client pseudo-real smoke, and headless Chrome Settings smoke passed.

> 2026-05-12 W16: Server Dashboard, Logs, Health, and Status complete; live dashboard/log APIs, runtime log file, installer-log summaries, frontend dashboard/logs workspaces, backend/frontend regression, and real Uvicorn + Chrome smoke passed. Next step waits for the user's next Wxx/Mxx, or returns to M00 Flutter project setup.

> 2026-05-12 W16 continuation: Deep real-data smoke found and fixed an installer-log side-panel visual collision; post-fix frontend regression, real-data Uvicorn + Chrome smoke, W16 focused backend, and backend full 142 passed.

> 2026-05-12 W19 continuation recheck: Demo fixture warning noise fixed; final W19 plan now has exactly one missing audio warning and one missing image warning. Backend full 138 passed, frontend clean-copy Vitest 33/build/audit passed, real Uvicorn W19 HTTP bundle smoke passed.

> 2026-05-12 W18: Backup, Restore, and Local Data Directory complete; backup/create/download/restore API, Backups UI, atomic staged backup publication, archive/manifest validation, SQLite integrity checks, staging/rollback restore, focused/full backend regression, frontend clean-copy regression, real Uvicorn restore smoke, and real Chrome browser QA passed. Next step: wait for the user's next Wxx/Mxx instruction, or return to M00 Flutter project setup.

> 2026-05-12 W20: Security Rules 涓?Local-Network Boundaries 宸插畬鎴愶紱admin surface localhost-only銆丩AN mobile API銆乺estricted CORS銆乻ecurity headers銆丼ettings boundary display銆乫ull regression and real Uvicorn smoke passed. 涓嬩竴姝ョ瓑寰呯敤鎴锋寚瀹?Wxx/Mxx锛屾垨鍥炲埌 M00 Flutter project setup銆?

> 2026-05-12 W17: Export Final Library Excel and Import Plan Excel complete; backend focused set 25 passed, backend full 135 passed, frontend lint/typecheck/Vitest 31/build/audit passed. 涓嬩竴姝ョ瓑寰呯敤鎴锋寚瀹?Wxx/Mxx锛屾垨鍥炲埌 M00 Flutter project setup銆?

> 2026-05-12 W19: Tests銆丗ixtures 涓?Demo Data 宸插畬鎴愶紱Web/Admin completed range now includes W19 quality/demo fixture coverage. 涓嬩竴姝ョ瓑寰呯敤鎴锋寚瀹?Wxx/Mxx锛屾垨鍥炲埌 M00 Flutter project setup銆?

> 2026-05-12 W15 deep recheck: Web/Admin completed range is W00-W15; W15 user/device management passed focused tests, full regression, production-browser smoke, and root hygiene.

> 2026-05-12: W15 User 涓?Device Management UI 宸插畬鎴愶紱bootstrap task 鐨?Web/Admin completed range is now W00-W15. 涓嬩竴姝ヤ粛绛夊緟鐢ㄦ埛鎸囧畾 Wxx/Mxx锛屾垨鍥炲埌 M00 Flutter project setup銆?

鐢ㄩ€旓細褰撳墠浠嶉渶 Agent 娉ㄦ剰鐨勪换鍔＄储寮曘€傚凡瀹屾垚銆佸彇娑堛€佽鏇夸唬鐨勪换鍔″繀椤荤Щ闄ゃ€?

## Current Tasks

| Task ID | 鏂囦欢 | 鐘舵€?| 浼樺厛绾?| 鎽樿 | 闃诲 | 涓嬩竴姝?|
|---|---|---|---|---|---|---|
| TASK_BOOTSTRAP_PROJECT | `docs/worklog/tasks/TASK_BOOTSTRAP_PROJECT.md` | active | P0 | Web/Admin now includes W00-W16 plus W17/W19/W20/W21 and adjacent capabilities; continue M00 Flutter skeleton, or follow the user's requested Wxx/Mxx module | none | Start from M00 Flutter project setup, or implement the user's specified module |

## 鐘舵€佸€?

- `active`锛氭鍦ㄦ帹杩涖€?
- `paused`锛氱敤鎴锋殏鍋溿€?
- `blocked`锛氱瓑寰呯敤鎴锋垨澶栭儴鏉′欢銆?
- `inactive`锛氭殏涓嶆帹杩涗絾鏈彇娑堛€?

涓嶈鍦ㄦ湰琛ㄤ繚鐣?`done`銆乣cancelled`銆乣superseded`銆?
