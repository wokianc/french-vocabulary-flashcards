# docs/ARCHITECTURE.md

## 2026-05-14 Mobile Flashcard Progressive Loading Decision

- Learning card loading must be progressive, not full-card preloading. The active window is current, next, and next-next, but next and next-next only prepare First Page surface-visible content: immediately visible text plus the single image that would display first.
- Audio files, non-visible images on the same card, and page 2-N content are excluded from future-card preload. Once a card becomes current, load its First Page deferred content first, including audio and additional images, then load page 2-N content in page order. Future third/fourth/more pages must follow this same current-card ordered loading model.
- The previous-card recovery slot is treated as `last`: when current becomes last/previous, keep only First Page surface-visible content and release audio, non-visible images, and page 2-N content. When a newer last/previous card replaces it, release the old last/previous card entirely. Leaving the learning page releases all learning card content.
- This decision refines the older M09/M23 "preload next two cards" wording: the performance target is fast first paint during card transitions, not maximum eager loading.
- Implementation lives in `features/learning/domain/flashcard_content.dart`, `features/learning/data/group_flashcard_content_repository.dart`, `features/learning/presentation/flashcard_learning_screen.dart`, and `features/learning/application/learning_image_preloader.dart`.

## 2026-05-13 M24 Mobile Forbidden Features Boundary

- M24 mobile boundary rules live in `APP/mobile_app/lib/app/mobile_feature_boundaries.dart`.
- The boundary is intentionally a guard/verification layer, not a feature surface: it records the cancelled Mobile capabilities and exposes checks for forbidden route fragments and dependency names.
- `AppRoutes.guardedRoutePaths` is asserted by `createAppRouter` in debug mode, so cancelled surfaces are caught during local development if a route is introduced for templates, TTS, page indicators, QR-first connection, cloud sharing, marketplace, public vocabulary, advanced SRS, or media editing.
- M24 tests also scan `pubspec.yaml` and mobile `lib/` imports for packages associated with cancelled capabilities, preserving the first-version local-only and no-TTS/no-template scope.

## 2026-05-13 M09 Mobile Learning Queue Architecture Update

- M09 learning queue logic lives under `APP/mobile_app/lib/features/learning/`.
- `LearningQueueEngine` builds a selected-group regular queue from `GroupRepositorySnapshot`, preserving the existing content/user-state separation and group-specific removal rules.
- `LearningQueueRound` is immutable for the active round, which prevents mid-round reshuffling after familiarity changes. Later familiarity-button and transition modules can rebuild a fresh round from the latest snapshot when the current round finishes.
- `LearningQueuePreloadPlan` is the M09 boundary for the three-card loading window. Its card keys identify current, next, and next-next candidates, but the M23 progressive-loading decision limits future cards to First Page surface-visible content and keeps audio current-card only.

## 2026-05-13 M12 Familiarity Transition Architecture Update

- M12 learning-session behavior lives under `APP/mobile_app/lib/features/learning/`: `application/learning_session_controller.dart` owns the regular learning queue, familiarity commits, transition lock, and current/outgoing card state; `presentation/learning_placeholder_screen.dart` renders the M12 surface.
- The regular queue is built from the selected group snapshot and keeps content separate from user state: group membership and `Card` content stay in content models, while familiarity/mastery/global delete/group removal are read from user-state models keyed by `user_id + card_key`.
- Queue inclusion follows the M09 dependency needed by M12: include only selected-group French noun cards where `familiarity < 10`, not globally deleted, not removed from this group, and not archived; sort once by familiarity ascending, then French word ascending.
- Familiarity commits go through `LearningCardStateCommitter`. The app provider uses `UserStateLearningCardStateCommitter`, which reuses the existing M05 `LearningCardStateDraft`, so familiarity, hidden/visible element states, image index, `last_studied_at`, and sync queue rows are committed together through `UserStateRepository`.
- `AppDatabase` now resolves the platform database factory lazily during `open()`, so creating repository providers in widget tests does not require sqflite FFI global initialization until a test actually opens SQLite. Focused M12 tests still inject a fake committer for deterministic controller/widget coverage.
- The M12 UI keeps the bottom 1-10 buttons fixed in two rows via the M07 `FamiliarityRatingBar`, locks the buttons during transition, skips any confirmation for score 10, and animates the next card from below while pushing the current card upward.

## 2026-05-13 M03 Architecture Update

- Mobile server connection/auth now lives under `APP/mobile_app/lib/src/discovery/`, `APP/mobile_app/lib/src/auth/`, and `APP/mobile_app/lib/src/app/session_app_controller.dart`.
- `CompositeServerDiscoveryService` runs best-effort mDNS discovery for `_french_vocab_server._tcp`, then checks the last-known server. Manual URL connection stays available through the login/settings UI and uses the same health/server-info probe path.
- `SessionAppController` is the mobile boundary for connection state, auth state, offline mode, expired-session lock, pending-sync status text, login/register/logout, manual connection, and opportunistic session refresh.
- `SessionStore` persists session token metadata through secure key-value storage. `DeviceIdentityStore` persists a stable mobile device id/name/platform separately so logout clears the session without changing the device identity.
- `AuthApiClient` wraps the W13 mobile auth endpoints and maps backend device-limit rejection to the exact required mobile copy: `This account already has 3 active devices. Log out from another device or remove one in the server admin console.`
- Backend server-info responses now include `allow_mobile_registration`, sourced from `AdminRepository.is_mobile_registration_allowed()`, so mobile registration UI follows server policy instead of guessing.

## 2026-05-13 M06 Mobile App Shell Architecture Update

- M06 app shell lives under `APP/mobile_app/lib/app/` and uses GoRouter for route ownership plus Riverpod providers for global app/session state.
- `AppStateController` bridges the optional session controller and exposes startup, ready-local, login-required, and locked/session-expired states. Locked and login-required states redirect away from learning content.
- `AppShell` provides the shared mobile top status bar and drawer navigation for Home, Global Search, Mastered Cards, Deleted / Removed, Settings, Server Connection, Card Detail, and Card Edit entry points.
- Learning exits call `attemptSyncOnLearningExit`, so shell-level navigation records the intended sync attempt before returning to Home.
- Placeholder M06 screens are intentionally thin route surfaces for later M16-M20 modules; M06 owns navigation and state gates, not the full feature behavior of those later modules.

## 2026-05-13 M10 Mobile Flashcard Layout Architecture Update

- M10 replaces the learning placeholder with `FlashcardLearningScreen` under `APP/mobile_app/lib/features/learning/presentation/`.
- Flashcard screen content is supplied through the `FlashcardContentRepository` interface in `features/learning/domain/flashcard_content.dart`; the current M10 route uses `MockFlashcardContentRepository` only. No server sync, queue engine, or SQLite schema was changed for M10.
- The screen keeps the two-page First/Second Page body inside a horizontal `PageView` and keeps `FamiliarityRatingBar` outside that `PageView`, so bottom familiarity buttons remain fixed while swiping pages.
- Translation display is modeled as `TranslationDisplayMode` with Chinese only, English only, and Chinese + English modes, ready for later group/global settings integration.
- Missing fields are hidden on the Second Page; missing word/example audio keeps visible disabled `AudioControlButton`s.

## 2026-05-14 Mobile Flashcard Visual Update

- `FlashcardLearningScreen` now renders the learning card as a dark gender-themed surface: masculine cards use blue, feminine cards use pink, and mixed-gender cards use a blue/pink dark gradient.
- The top translation under the French word is a single concatenated line/scroll area, for example `Chinese English`, without a divider. French word and French examples are white; translations use the card theme accent.
- First-page concept text and top translation areas have internal scrollbars and vertically center short content. The concept panel height is fixed to roughly five text lines.
- The image block supports right-side vertical image dots for 2-4 images; the dots are hidden for 0-1 image and can be tapped to change the current image. The first four images are still the display cap.
- The top-right learning action is an edit pencil menu. It opens card text editing and also contains the existing remove-from-group and delete-from-all-groups recovery actions.

## 2026-05-13 M05 Mobile Sync Architecture Update

- M05 sync lives under `APP/mobile_app/lib/features/sync/` with application orchestration separated from the HTTP client.
- Local user-state persistence stays under `APP/mobile_app/lib/data/repositories/`: `UserStateRepository` owns user-state writes, remote latest-wins application, sync markers, and last-successful-sync settings; `SyncQueueRepository` owns durable pending/failed/conflict queue rows.
- `sync_queue.updated_at` is treated as the user-state entity timestamp while unresolved. Retry attempts update attempt/error metadata without changing that timestamp, preserving latest-`updated_at` conflict semantics.
- Visibility/image changes use `LearningCardStateDraft` as an in-memory buffer and are persisted only when familiarity is committed. Text overrides, global deletes, and group removals persist and enqueue immediately.
- Remote pull reconciliation compares both stored state rows and unresolved queue rows, so local restore/clear actions represented by deleting a row still participate in latest-wins decisions.

## 2026-05-13 M00 Mobile Project Structure Update

- `APP/mobile_app` is a Flutter project baseline for the French Vocabulary mobile client.
- The app entry remains thin: `lib/main.dart` wires local storage, discovery/auth clients, and `FrenchVocabularyApp`; feature code lives under `lib/app`, `lib/core`, `lib/data`, `lib/features`, and legacy compatibility helpers under `lib/src`.
- State management baseline uses Riverpod providers around app/session state, with GoRouter owning named routes and shell navigation. Mock/local mode can start without a server through the in-memory group repository.
- M00-required folders exist for core constants/design/errors/network/storage/utils, data api/db/models/repositories, and planned feature modules including auth, server connection, library import, sync, groups, learning, flashcard, mastered, deleted cards, search, card edit, and settings.
- Platform runners are present for Android and iOS. iOS deployment target is 18.0; Android namespace/application id is `com.local.frenchvocab.french_vocabulary`.

## 2026-05-13 M01 Mobile Data Architecture Update

- M01 mobile contracts are centralized in `APP/mobile_app/lib/data/models/` and `APP/mobile_app/lib/data/api/mobile_contracts.dart`.
- Content library models are separate from user-state models. Content contains library/group/card/noun/example/media/membership facts; user state contains progress, visibility, current image, text overrides, global deletes, and group-specific removals keyed by user/card/group identifiers.
- `contract_values.dart` owns fixed wire values for noun word type, gender, media asset type, sync status, visible element keys, and editable field keys. Compatibility aliases are accepted only where current W13/W14 server contracts already emit or accept them.
- `json_parsing.dart` provides the shared strict parsing/range/key guards used by both model and API DTO layers, including `_fr` card-key enforcement and UTC timestamp normalization.
- Current server manifest compatibility is handled at the DTO boundary: mobile accepts both build-manifest fields and active-library fallback fields from W13.

## 2026-05-12 W18 Architecture Update

- W18 Backup/Restore is implemented inside `APP/local_web_admin_server` with thin FastAPI routes in `backend/app/api/backups.py` and archive/restore logic in `backend/app/services/backup_service.py`.
- Admin backup routes are localhost-only through the existing local-admin dependency: `GET /api/backups/status`, `POST /api/backups`, `GET /api/backups/{backup_name}`, and `POST /api/backups/restore`.
- Backup archives are ZIP files under the runtime `backups/` directory and intentionally include `server.sqlite`, `import_plans/`, `libraries/`, `media/`, `bundles/`, `settings/`, and `backup_manifest.json`; nested `backups/` content is excluded to avoid recursive archives.
- SQLite backup uses the SQLite backup API before writing the ZIP, so `server.sqlite` is copied consistently instead of by raw file copy. The ZIP is written in a hidden staging directory and moved into its final `french_vocab_backup_*.zip` name only after the archive is complete, preventing partial backups from being listed or downloaded.
- Restore requires the exact confirmation phrase `RESTORE LOCAL DATA`, validates archive entries for path traversal/absolute paths/unexpected roots/encryption, checks `server.sqlite` with `PRAGMA integrity_check`, applies into the runtime data directory through staging plus rollback, then reinitializes runtime directories and migrations.
- `backend/app/services/storage_paths.py` now treats `settings/` as a first-class runtime directory so W18 archives preserve local settings even when the directory is otherwise empty.
- The Web/Admin shell mounts `frontend/src/features/backups/BackupWorkspace.tsx` under the `Backups` section, showing the data directory/database/backup directory, downloadable backup list, create action, and restore form.

## 2026-05-12 W20 Architecture Update

- W20 security boundary is centralized in `backend/app/security/network_boundary.py` and installed as FastAPI middleware from `backend/app/main.py`.
- Admin UI, static admin assets, API docs, backup/import/validation/build/dashboard/log management endpoints are localhost-only until an admin login layer exists; mobile auth/library/sync/discovery APIs remain available to LAN clients when they present valid bearer sessions.
- CORS policy is configured by `ServerSettings.cors_allowed_origins`; defaults only allow local Vite preview/dev origins, and wildcard/public origins from `FRENCH_VOCAB_CORS_ORIGINS` are rejected and reported.
- `/api/health` and `/api/server/info` now include `security_boundary`, and the Web/Admin Settings page displays network scope, admin access, mobile API access, public internet status, CORS origins, rejected origins, and security warnings.
- Security response headers are applied globally, including CSP, nosniff, frame deny, no-referrer, and restrictive permissions policy.

## 2026-05-12 W17 Architecture Update

- W17 Final Library Excel export is implemented as a thin FastAPI route in `backend/app/api/library.py` backed by `backend/app/services/library_exports.py`.
- The export route is `GET /api/library/final-library.xlsx`; it resolves the active library via `server_settings.active_library_id` and `libraries.active_version_id`, then returns an XLSX attachment with `X-Library-Version`.
- The workbook contains an `ExportSummary` sheet plus one worksheet per mobile group. Duplicate or unsafe worksheet names are normalized by `backend/app/utils/xlsx_writer.py`.
- Group worksheets use the fixed W07 input schema columns followed by `source_excel_file`, `source_sheet_name`, and `source_row_number`.
- A card that belongs to multiple mobile groups is exported once in each group worksheet. User learning/progress state is intentionally not exported.
- W17 Import Plan Excel export reuses the W09 export path and workbook structure: `PlanSummary`, `MobileGroups`, `GroupSheets`, `SourceSheets`, and `ValidationSummary`.
- The Web/Admin shell shows `Export Final Library Excel` only when `/api/health` reports a built library version.

## 2026-05-12 W21 Architecture Update

- W21 is implemented as a local-only boundary, not as cloud/sharing functionality.
- `/api/server/info` now exposes `capabilities.deployment_mode = local_only` and marks cloud uploads, library sharing, marketplace, public profiles, internet storage, and payments/subscriptions as disabled reserved features.
- Runtime path handling is centralized in `backend/app/services/storage_paths.py`; library bundles and import plans now resolve through this local data-dir abstraction, keeping a future storage backend from leaking into business services.
- Library/user/card IDs are named as explicit Pydantic schema aliases in `backend/app/schemas/identifiers.py`; W12 library build responses and W04 auth responses use these aliases without changing existing JSON field names.
- Sync service persistence now depends on `backend/app/sync/contracts.py::SyncStateStore`, with SQLite remaining the only current implementation.
- W21 regression tests assert that no `/api/cloud`, `/api/sharing`, `/api/marketplace`, `/api/public`, `/api/payments`, `/api/subscriptions`, or billing-style routes are registered.

## 2026-05-12 W15 Architecture Update

- W15 user/device administration is implemented as thin FastAPI routes in `backend/app/api/admin.py`, service logic in `backend/app/services/admin_service.py`, and SQLite access in `backend/app/repositories/admin_repository.py`.
- Admin endpoints are intentionally local-admin guarded for now: localhost/testclient can manage users/devices, LAN callers receive 403 until W20 defines the final admin-auth boundary.
- The frontend W15 surface lives in `frontend/src/features/users/UserDeviceManagement.tsx` and is mounted from the existing W05 shell for both `Users` and `Devices` navigation entries.
- Passwords are accepted only as write-only request payloads for create/reset flows; API responses and UI notices never echo plaintext secrets. Device identifiers are displayed only as shortened fingerprints.
- W15 uses existing W04 auth/session/device tables and W13/W14 sync logs for account/device status and sync summaries; content library state remains separate from user state.
- Deep recheck fix: user list active-device counts now require an active device plus an unrevoked, unexpired session, matching the devices table status logic.

用途：保存当前真实/目标架构。代码实现后必须同步更新。

## 技术栈

| 层 | 技术 | 版本/约束 | 备注 |
|---|---|---|---|
| Mobile UI | Flutter stable | iOS 18+；Android compatible | iPhone portrait quality first |
| Mobile data | SQLite + repositories | offline-first | 内容与 user state 分离 |
| Backend | Python + FastAPI | local server | admin UI + mobile API |
| Local discovery | zeroconf | `_french_vocab_server._tcp.local` | mDNS best effort；失败后仍支持手动 IP |
| Web Admin | React + Vite + TypeScript | local browser UI | 不用 PySide/PyQt |
| Data | SQLite | local data dir | content/user/session/sync |
| Import parsing | openpyxl | `.xlsx` workbook parser | W07 固定列校验 |
| Import planning UI | React reducer + HTML drag/drop | local admin only | W08 sheet-to-mobile-group mapping |
| Import plan storage/export | runtime JSON files + generated XLSX | local data dir `import_plans/` | W09 save/load/import/export；未来可迁入 SQLite |
| Media | local folders/ZIP + stable hashed assets | images/audio | W11 保存 stored_path/sha256，缺失 media 可 warning |
| Build | Windows BAT + Python/npm/Flutter tools | robust logs | Mac support reserved |
| Test | pytest, frontend tests, Flutter tests | module-specific | 详见 `docs/TESTING.md` |

## 目标路径

```text
APP/
  local_web_admin_server/
    README.md
    install_local_web_env_robust.bat
    start_local_web_admin.bat
    backend/
      requirements.txt
      app/
        main.py
        config.py
        api/
        db/
        importers/
        models/
        repositories/
        security/
        services/
        sync/
        utils/
      tests/
    frontend/
      package.json
      vite.config.ts
      src/
        main.tsx
        app/
        components/
        features/
          dashboard/
          import-plans/
          import/
          validation/
          users/
          devices/
          settings/
          logs/
        styles/
      tests/
    data/
      .gitkeep
    docs/
  mobile_app/
    pubspec.yaml
    lib/
      main.dart
      app/
      core/
      data/
      features/
    test/
```

## 当前实现状态

- W00 已创建 `APP/local_web_admin_server` 的 FastAPI + React/Vite/TypeScript 可开发骨架。
- W01 已完善 Web/Admin Windows 安装与启动脚本：installer 会检查 Windows/架构、网络、管理员权限、winget/App Installer、Git/Python/Node/npm、backend venv 与 frontend npm deps；启动脚本支持 production-style 与 Vite dev 模式。
- W02 已实现 FastAPI server core：`python -m backend.app` 可按环境变量启动 host/port，`/api/health` 和 `/api/server/info` 暴露 local/manual connection 信息，mDNS 会 best-effort 注册 `_french_vocab_server._tcp.local`，失败不阻塞手动 IP 使用；未知 `/api/*` 返回 JSON 404。
- W03 已实现 SQLite schema、受控迁移和基础 repository：`backend/app/db/sql_migrations/0001_initial_schema.sql` 创建 content/user/session/sync/import/validation 表；`initialize_database()` 在 server 启动时初始化 `%LOCALAPPDATA%/FrenchVocabLocalServer/server.sqlite`；基础 repositories 覆盖 settings、library、card、user、user card state，且用户状态不写入 content tables。
- W04 已实现 Auth/users/password/session/device backend：`/api/auth/register`、`/api/auth/login`、`/api/auth/logout`、`/api/auth/refresh`、`/api/auth/session` 使用 Pydantic schema + service + repository 分层；密码使用 salted PBKDF2-SHA256 hash；session token 仅存 SHA256 hash；成功连接刷新 30 天；每个账号最多 3 台 active devices；`allow_mobile_registration` 控制手机注册；device/session creation 使用单个 SQLite `BEGIN IMMEDIATE` 写事务，避免并发新设备登录绕过 3-device limit；service 层保留 force logout 能力供 W15 UI/API 使用。
- 后端可在 production-style 模式下从 `frontend/dist` 提供构建后的前端文件；dev mode 仍由 Vite 与 backend 分开运行。
- W05 已实现 Web/Admin 设计系统与 App Shell：React shell 使用 W05 navy/gold/warm surface tokens、左侧完整导航、顶部 server status/LAN URL/library version、page-specific workspace；顶部 server status 会调用现有 `/api/health`。
- W06 已实现 import intake：`/api/import/excel-files` 接受多个 `.xlsx/.xlsm` workbook 并返回 workbook/sheet/row/media reference summary；`/api/import/resources` 接受 folder-style files 与 ZIP，扫描 jpg/jpeg/png/webp/mp3/wav/m4a，按 Excel 中的 filename 或 relative path 精确匹配。
- W07 已实现 `backend/app/importers/excel_parser.py`，可解析 Excel workbook/sheet/card structures，生成带 Excel/sheet/row/field/source metadata 的 validation issues。
- W08 已实现 Import Library 页面内的 sheet-to-mobile-group builder：source sheet 从右侧复制进左侧 mobile group，source 可复用到多个 groups，同一 group 内禁止重复 source sheet；支持 group 新增/删除确认、group name 编辑、默认名由顶部 sheet 生成、group 内 sheet 重排、usage badges、card count estimate 与 group 内 duplicate `card_key` build readiness 阻断。`/api/import/excel-files` 的 sheet summary 现在包含 `card_key_references`，用于前端展示重复来源行。
- W09 已实现 Import Plan 保存/加载/导入/导出：后端提供 `/api/import-plans` CRUD、duplicate、JSON import/export、Excel `.xlsx` export；service 将 plan JSON 原子写入 runtime `import_plans/`，Excel export 生成 `PlanSummary`、`MobileGroups`、`GroupSheets`、`SourceSheets`、`ValidationSummary` 五个 sheet。前端 `Import Plans` 页面提供 saved plan table、JSON editor、导入 JSON、保存/更新/复制/删除、导出 JSON/Excel。
- W10 已实现重复 `card_key` 与校验报告：后端提供 `/api/validation/report` 和 `/api/validation/report/export`，将 validation run/issues 持久化到 SQLite，按 severity/file/sheet/card_key 过滤，聚合 global/group duplicate locations，并以 error count 控制 build gate；前端 `Validation Report` workspace 提供 summary、filters、issue table、duplicate panel、CSV export 和 Build Library disabled state。
- W11 已增强 media ingestion：folder-style 文件和 ZIP 中的图片/音频会先写入 batch staging，全部校验通过后复制到 runtime `media/images/` 或 `media/audio/`，保留安全 relative path，返回 `stored_path` 与 `sha256`；Excel 媒体引用按 exact filename/relative path 匹配，输出 invalid media filename errors、missing media warnings、unreferenced media infos；ZIP 解压前会完整校验成员路径，拒绝 path traversal；失败请求不会覆盖已有 stable media 或留下半次导入。
- W13/W14 已实现 Mobile API 与 Sync Engine：`/api/mobile/auth/*` 复用 W04 auth service；`/api/mobile/health` 与 `/api/mobile/server/info` 复用 discovery/server info；`/api/mobile/library/version|manifest|bundle` 读取 active library bundle 且要求 Bearer session；`/api/mobile/sync/push|pull|full` 与 `/api/sync/*` 共用 sync service/repository，写入 user-state tables、sync events/logs，并按最新 `updated_at` 胜出。Sync `updated_at/since` 会先规范化为 UTC，避免 offset 字符串比较造成漏拉/多拉。所有 protected/sync successful calls 会刷新 30 天 session 并更新 device `last_seen_at`；sync 会拒绝 invalid token、request `device_id` 与 session 设备不一致、unknown card/group、invalid familiarity/field/element/image/timestamp/missing override text。
- 运行时数据目录默认使用 `%LOCALAPPDATA%/FrenchVocabLocalServer/`，可用 `FRENCH_VOCAB_SERVER_DATA_DIR` 覆盖；项目内 `APP/local_web_admin_server/data/` 只保留占位，不存真实运行库。
- 根目录已执行 `git init`，并添加 `.gitignore` 忽略 `.venv`、`node_modules`、构建输出、日志和本地数据库。

## 模块边界

| 模块 | 路径 | 职责 | 不应承担 |
|---|---|---|---|
| Web backend API | `APP/local_web_admin_server/backend/app/api/` | HTTP API, auth, mobile endpoints | UI 状态逻辑 |
| Web services | `backend/app/services/` | import, validation, build, sync rules | React 组件 |
| Web repositories | `backend/app/repositories/` | SQLite access, W03 基础 CRUD, W04 auth/session/device persistence, W13 sync persistence | 业务决策 UI |
| Web frontend | `frontend/src/` | admin shell, pages, tables, drag/drop | 直接操作 DB |
| Mobile features | `APP/mobile_app/lib/features/` | UI + feature state | 原始 SQL 细节 |
| Mobile data | `APP/mobile_app/lib/data/` | SQLite, repositories, DTOs | 页面布局 |
| Shared API contracts | spec + generated/manual models | auth/library/sync JSON | 任意漂移 |

## 数据流

```text
Excel + media
  → Web Admin upload/select
  → Parser validates fixed columns
  → Import Plan maps source sheets to mobile groups
  → Build Library creates manifest + bundle + asset references
  → Mobile login/auth downloads manifest/bundle
  → Mobile imports content into local SQLite
  → User studies offline/online
  → User state changes queue sync
  → Server applies latest updated_at wins
  → Other devices pull changes
```

## 依赖原则

- 新依赖必须说明收益、替代方案、许可证和安全风险。
- 精准小改默认不新增依赖。
- 导入/校验/同步逻辑要高内聚、可单测。
- API contract 变更必须同时更新两端 tests 和 docs。

## 架构风险

| 风险 | 影响 | 缓解 |
|---|---|---|
| Web/Mobile contract 漂移 | 两端无法同步 | 先定义 DTO/schema + contract tests |
| `card_key` 不稳定 | 学习进度丢失/串卡 | 导入校验 `_fr` + 禁止自动改名 |
| 媒体路径混乱 | 图片/音频丢失 | asset manifest + sha256 + warnings |
| SQLite schema 快速膨胀 | 迁移困难 | migrations + repository tests |
| Import Plan 文件存储后续迁移 | JSON 文件与 SQLite `import_plans` 表可能并存 | 后续若统一 SQLite，新增兼容迁移并导入现有 JSON |
| 本地 server 暴露过宽 | 局域网安全风险 | 默认 local/LAN 边界、CORS 限制、日志脱敏 |
## 2026-05-12 W12 Architecture Update

- W12 library build is implemented in `backend/app/services/library_build.py` with thin FastAPI routes in `backend/app/api/library.py` and mobile aliases in `backend/app/api/mobile.py`.
- Build input is normalized `cards/groups/media_assets/validation_summary`; blocking validation errors, unsafe media paths, unstable `card_key`, and duplicate `card_key` inside one mobile group stop the build.
- Successful builds create a bundle directory containing `content.sqlite`, copied `assets/images|audio`, and `manifest.json`, then zip it under the runtime `bundles/` directory and persist `library_versions`.
- Version suffix hashing includes high-resolution build time and processed media checksums so same-second rebuilds and same-path media byte changes produce a new visible `library_version`.
- Server DB content tables are upserted/archived for current content while user-state tables are preserved, keeping content and user progress separated.
- Rebuilds also delete mobile groups that are absent from the new build, allowing foreign-key cascade to clear stale group memberships and group-specific removals without deleting card-level user progress.
- Active library resolution reads `server_settings.active_library_id` and `libraries.active_version_id`; manifest responses fill missing legacy fields from `library_versions` so Web and Mobile endpoints share one contract.

## 2026-05-13 M04 Architecture Update

- Mobile M04 is implemented under `APP/mobile_app/lib/features/library_import/` with a thin `LibraryApiClient`, `LibraryBundleReader`, `LibraryDownloadPolicy`, and `LibraryImportService`.
- `LibraryBundleReader` treats downloaded bundles as untrusted input: every archive path is normalized and rejected if absolute, empty, drive-qualified, or containing traversal; bundle and media SHA256 are verified before import.
- Downloaded media is stored content-addressed under `media_by_sha/<sha256>/...`, allowing unchanged media to be reused instead of re-downloaded/re-written.
- Content import writes only content tables through `LibraryRepository`; user state and text overrides remain in separate tables and are preserved across library updates.
- `LearningStateRepository.ensureInitialStatesForLibrary` seeds only missing `user_card_states`, so existing familiarity/mastered/delete state wins after re-import.
