# TASK_BOOTSTRAP_PROJECT.md

- Task ID：TASK_BOOTSTRAP_PROJECT
- 状态：active
- 优先级：P0
- 类型：kickoff / feature
- 创建日期：2026-05-12

## Goal

建立本项目第一阶段可开发骨架：

1. W00：`APP/local_web_admin_server` 工程结构。
2. W01：robust Windows installer/start scripts。
3. M00：`APP/mobile_app` Flutter 工程结构。
4. 保证后续 Wxx/Mxx 能并行实现且不冲突。

## Non-goals

- 不实现完整导入、同步、学习 UI。
- 不实现公网云端/市场/TTS/模板系统。
- 不改变 `card_key`、auth/session、sync 规则。

## Change Radius

- Allowed paths：`APP/local_web_admin_server/`、`APP/mobile_app/`、`docs/ARCHITECTURE.md`、`docs/TESTING.md`、`docs/worklog/*`、必要根脚本。
- Avoid paths：两个详细 spec，除非发现明确错误或用户要求。
- Forbidden paths：真实密钥、旧版本目录、生产数据、`.codex-ecc-link.json` 手写修改。
- Behavior budget：只建立骨架和启动链路，不承诺完整功能可用。
- Dependency budget：允许 W00/M00 必要依赖；必须记录理由。
- Migration budget：不允许。

## Required Reading

- `AGENTS.md`
- `PROJECT_BRIEF.md`
- `docs/MODULE_INDEX.md`
- `docs/specs/local_web_admin_server_codex_spec_detailed_v2.md` 的 W00/W01
- `docs/specs/mobile_app_codex_spec_detailed_v2.md` 的 M00

## Acceptance Criteria

- [x] `APP/local_web_admin_server` 有 backend/frontend/data/tests 基本结构。
- [x] `install_local_web_env_robust.bat` 路径正确，失败时能输出 failed step 和 log。
- [x] `start_local_web_admin.bat` 存在，能在后端创建后启动或给出清楚错误。
- [x] `APP/mobile_app` 是 Flutter 工程或明确记录创建 Flutter 所需命令。
- [x] 根检查 `ECC_MENU.bat daily` 或 `python scripts/check_template.py` 通过或仅有可解释 warning。
- [x] 相关测试/静态检查已运行或说明环境缺失。
- [x] `docs/ARCHITECTURE.md` 和 `docs/TESTING.md` 更新到真实命令。

## Work Log

### 2026-05-13 M00

- Completed: rechecked and finished the `APP/mobile_app` Flutter project setup baseline for M00. The scaffold includes `pubspec.yaml`, Android/iOS runners, thin `lib/main.dart`, app shell/router/state providers, core/data/feature directories, `test/`, `integration_test/`, and `test_data/`.
- Modified files: `APP/mobile_app/` Flutter scaffold and tests; Android/iOS runner metadata; M00 placeholder folders; `docs/ARCHITECTURE.md`; `docs/TESTING.md`; `docs/PROJECT_STATE.md`; `docs/worklog/CURRENT_TASK.md`; `docs/qa/QA_2026-05-13_M00_mobile_project_setup.md`.
- Verification run: `flutter pub get`; `dart format --set-exit-if-changed .`; `flutter analyze`; full `flutter test --reporter expanded` (65 passed); `flutter build apk --debug` attempted; `flutter doctor -v`; `java -version`; root template/app-clean checks recorded in the QA report.
- Result: M00 code-level scaffold is analyzable, testable, and starts in mock/local mode without a server. Android APK build is environment-blocked before compilation because this machine has no Android SDK / `ANDROID_HOME` and Java is not on PATH; iOS simulator build is unavailable on Windows.
- Next: install/configure Android SDK + JDK before rerunning `flutter build apk --debug`, or continue to the next requested Mxx module using the current verified scaffold.

### 2026-05-13 M05

- 已完成：按用户指令实现 M05 User State Sync Engine；由于 Mobile 工程此前未作为已提交工程存在，本轮也保留了当前 Flutter Mobile baseline，使 M05 能在真实 Flutter 测试中运行。
- 已修改文件：`APP/mobile_app/` 下 Flutter project、M05 sync feature、user-state repository、SQLite sync queue 相关代码与测试；`docs/ARCHITECTURE.md`、`docs/TESTING.md`、`docs/PROJECT_STATE.md`、`docs/worklog/CURRENT_TASK.md`、`docs/qa/QA_2026-05-13_M05_user_state_sync_engine.md`。
- 已运行命令：`flutter pub get --offline`；`flutter analyze --no-pub`；M05 focused Flutter test 8 passed；full Flutter test sequential 70 passed；full Flutter test default mode 70 passed；`flutter build apk --debug --no-pub` attempted；`python scripts/check_template.py`；`python scripts/check_app_clean.py APP`。
- 结果：M05 行为已通过实测/拟实测验证：pending restart retention、visibility/image draft save timing、push/pull round trip、latest-wins conflict resolution、row-deletion restore latest-wins、offline pending retention。Android build 受本机缺 Android SDK / `ANDROID_HOME` 阻塞，未进入代码编译；iOS build 在 Windows 环境未运行。
- 下一步：如继续 Mobile，建议做 M06/M08-M12 学习 UI 集成或在安装 Android SDK 后重跑 `flutter build apk --debug`。

### 2026-05-13 M06

- Completed: implemented and rechecked M06 App Shell, Navigation, Routing, and Global State for `APP/mobile_app`.
- Modified files: `APP/mobile_app/lib/app/`, M06 shell placeholder screens, group/learning/settings shell integration, M06 app-shell tests, and supporting mobile model/API/repository fixes required for the full mobile regression; documentation updated in `docs/ARCHITECTURE.md`, `docs/TESTING.md`, `docs/PROJECT_STATE.md`, `docs/worklog/CURRENT_TASK.md`, and `docs/qa/QA_2026-05-13_M06_mobile_app_shell_navigation_state.md`.
- Verification run: `flutter pub get`; `dart format lib test`; `flutter analyze`; focused M06 app-shell tests; full `flutter test --no-pub --concurrency=1` with 70 passed; `flutter build apk --debug --no-pub` attempted; `python scripts/check_template.py`; `python scripts/check_app_clean.py APP`.
- Result: M06 routing/state behavior is verified for startup/login/register/login-required/home/learning/search/mastered/deleted/card detail/card edit/settings/server connection, locked-state learning blocking, and learning-exit sync attempt recording. Android build is blocked before compilation because this machine has no Android SDK / `ANDROID_HOME`; iOS build was not run on Windows.
- Next: continue with the next requested Mobile UI module, likely M07 visual system polish or M09-M15 learning flow, or install Android SDK/JDK and rerun `flutter build apk --debug --no-pub`.

### 2026-05-12 W19 Continue Verification

- Completed: rechecked W19 with focused tests, full backend regression, clean-copy frontend regression, and real Uvicorn HTTP smoke. Found the demo fixture was valid but produced extra empty-audio parser warnings; generated example audio references now have matching media files, leaving exactly one intentional missing audio warning and one intentional missing image warning.
- Verification: W19 focused pytest 3 passed; backend full pytest 138 passed; frontend clean-copy lint/typecheck/Vitest 33/build/audit passed; real Uvicorn W19 HTTP smoke passed including mobile bundle download and downloaded `content.sqlite` inspection.
- Result: W19 remains complete with tighter demo-data behavior and stronger assertions.

### 2026-05-12

- 已完成：模板特化和任务创建。
- 已修改文件：项目文档、specs、APP 子目录 seed。
- 已运行命令：由模板生成者运行结构检查。
- 结果：等待 Codex 实现代码骨架。
- 下一步：执行 W00/W01/M00。

### 2026-05-12 W00

- 已完成：根目录 `git init`；创建 Web/Admin backend/frontend/data/docs 骨架；补充 `.gitignore`；迁出 APP 内历史 installer logs。
- 已修改文件：`APP/local_web_admin_server/`、`.gitignore`、`docs/ARCHITECTURE.md`、`docs/TESTING.md`、`docs/PROJECT_STATE.md`、`docs/worklog/*`。
- 已运行命令：后端 pytest、前端 `npm.cmd run lint/typecheck/test/build`、Vite dev server HTTP 200 smoke、FastAPI `/api/health` 进程 smoke、`python scripts/check_template.py`、`python scripts/check_app_clean.py APP`。
- 结果：W00 骨架已验证；W01/M00 尚未完成。
- 下一步：继续 W01 robust installer/start scripts，或执行 M00 Flutter 工程结构。

### 2026-05-12 W01

- 已完成：增强 `install_local_web_env_robust.bat`，补齐管理员提权、毫秒级+GUID timestamp log、Windows/架构/网络检查、winget/App Installer repair、official installer fallback、PATH refresh、Git/Python/Node/npm 验证、backend venv/frontend deps 安装、损坏 `.venv` 自动重建与 pip/install 失败重试一次、frontend build 失败显式失败、非安装 `--check-only` 验证与失败诊断；增强 `start_local_web_admin.bat`，支持 `--prod`、`--dev`、`--no-browser`、`--no-pause`、LAN URL 和清晰缺依赖提示；补充 W01 Windows script pytest，覆盖 BAT 参数、非管理员诊断、安全扫描与 CRLF line endings。
- 已修改文件：`APP/local_web_admin_server/install_local_web_env_robust.bat`、`APP/local_web_admin_server/start_local_web_admin.bat`、`APP/local_web_admin_server/backend/tests/test_windows_scripts.py`、`APP/local_web_admin_server/backend/tests/conftest.py`、`APP/local_web_admin_server/README.md`、`docs/ARCHITECTURE.md`、`docs/TESTING.md`、`docs/PROJECT_STATE.md`、`docs/worklog/*`、`docs/qa/QA_2026-05-12_W01_verification.md`。
- 已运行命令：`python scripts/check_template.py`；W01 script pytest 7 passed；`install_local_web_env_robust.bat --help`；`install_local_web_env_robust.bat --check-only --no-pause`；`install_local_web_env_robust.bat --no-pause --unknown-option`；`install_local_web_env_robust.bat --no-self-elevate --no-pause`；installer 并发 log 唯一性实测；installer full-path dry run（临时副本绕过管理员检测，损坏 `.venv` 自动重建，deps install/build 成功）；`start_local_web_admin.bat --help`；`start_local_web_admin.bat --no-pause --unknown-option`；后端完整 `pytest` 112 passed；前端 `npm.cmd run lint/typecheck/test/build`，27 tests passed；`start_local_web_admin.bat --prod --no-browser --no-pause` 缺 `dist` 自动 build + `/api/health` 与 `/` smoke；脚本敏感/破坏性关键词静态扫描；`python scripts/check_app_clean.py APP`。
- 结果：W01 脚本参数解析、非安装系统工具检查、非管理员失败诊断、真实 start script production runtime smoke、BAT CRLF 兼容性与静态检查通过；根检查和 APP 清洁检查均通过。
- 未验证：未在干净 Windows 11 管理员环境中真实运行 installer 安装 Git/Python/Node，因为当前 shell 非管理员且该动作会安装机器级工具。
- 下一步：继续 M00 Flutter 工程结构；不要重复做 W00/W01。

### 2026-05-12 W02

- 已完成：按用户指令实现 FastAPI server core 与本地服务生命周期；补充 `python -m backend.app` 启动入口、可配置 host/port、LAN 暴露警告、`/api/server/info`、mDNS best-effort discovery、未知 `/api/*` JSON 404、production frontend serving fallback。
- 已修改文件：`APP/local_web_admin_server/backend/app/`、`APP/local_web_admin_server/backend/tests/test_health.py`、`APP/local_web_admin_server/backend/requirements.txt`、`APP/local_web_admin_server/start_local_web_admin.bat`、`APP/local_web_admin_server/README.md`、相关 docs/QA。
- 已运行命令：后端完整 pytest 51 passed、`compileall backend/app backend/tests`、直接后端进程 smoke、production frontend serving smoke、Vite dev smoke、前端 `npm.cmd run lint/typecheck/test/build`（6 tests passed）、`pip check`、`npm.cmd audit --audit-level=moderate`、密钥/debug scan、`python scripts/check_template.py`、`python scripts/check_app_clean.py APP`。
- 结果：W02 已验证完成；mDNS 在测试中禁用/失败降级路径已覆盖，真实局域网 mDNS 仍需在同 Wi-Fi 设备上手动验收。
- 下一步：等待用户指定下一模块；若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W03

- 已完成：按用户指令实现 SQLite Schema、Migrations 与 Data Access Layer；新增 SQL migration runner、完整 W03 初始 schema、legacy auth schema 兼容迁移、基础 repository dataclasses/CRUD、pytest 隔离 runtime 目录。
- 已修改文件：`APP/local_web_admin_server/backend/app/db/`、`APP/local_web_admin_server/backend/app/models/`、`APP/local_web_admin_server/backend/app/repositories/`、`APP/local_web_admin_server/backend/app/main.py`、`APP/local_web_admin_server/backend/app/config.py`、`APP/local_web_admin_server/backend/tests/`、相关 docs/QA。
- 已运行命令：W03 database tests 6 passed；后端完整 pytest 33 passed；frontend 临时副本 `npm.cmd run lint/typecheck/test/build` 通过；`python scripts/check_template.py` 通过。
- 结果：W03 已验证完成；content tables 与 user state tables 分离，现有 legacy auth schema 可迁移且保留旧 user/settings。
- 下一步：等待用户指定下一模块；若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W05

- 已完成：按用户要求复查打磨 Web/Admin 设计系统与 App Shell；保留 W05 navy/gold/warm surface tokens、完整 sidebar、顶部 server status/LAN URL/library version，并接入现有 `/api/health`。
- 已修改文件：`APP/local_web_admin_server/frontend/src/app/App.tsx`、`APP/local_web_admin_server/frontend/src/styles/global.css`、`APP/local_web_admin_server/frontend/tests/App.test.tsx`、`APP/local_web_admin_server/frontend/src/features/import-plans/.gitkeep`、相关 docs/QA。
- 已运行命令：前端 `npm ci`、`npm.cmd run lint`、`npm.cmd run typecheck`、`npm.cmd run test`、`npm.cmd run build`；后端临时数据目录完整 `pytest` 34 passed；`python scripts/check_template.py`。
- 结果：W05 复查通过；Browser 插件连接和 Vite 联动 smoke 受本机同步盘依赖目录不稳定影响未作为最终证据。
- 下一步：等待用户指定下一 Wxx/Mxx；若回到 bootstrap，则执行 M00 Flutter 工程结构。

### 2026-05-12 W06

- 已完成：按用户指令实现 Excel 与资源上传/选择模块；后端新增 `/api/import/excel-files` 与 `/api/import/resources`，支持多 Excel workbook、sheet row count、media references、folder-style media files、ZIP media scan、missing media warnings 与 path traversal 防护；前端 Import Library workspace 支持上传 Excel、资源文件夹、资源 ZIP，并显示 source sheets、media scan、warnings。
- 已修改文件：`APP/local_web_admin_server/backend/app/api/imports.py`、`APP/local_web_admin_server/backend/app/services/import_uploads.py`、`APP/local_web_admin_server/backend/app/main.py`、`APP/local_web_admin_server/backend/requirements.txt`、`APP/local_web_admin_server/backend/tests/test_import_uploads.py`、`APP/local_web_admin_server/frontend/src/app/App.tsx`、`APP/local_web_admin_server/frontend/src/styles/global.css`、`APP/local_web_admin_server/frontend/tests/App.test.tsx`、相关 docs/QA。
- 已运行命令：后端在 `%TEMP%/french-vocab-backend-w06-venv` 完整 pytest 34 passed；前端因 synced workspace 中 `node_modules` 安装持续 EBUSY/ENOENT，已复制前端源码到 `%TEMP%/french-vocab-frontend-w06` 后运行 `npm ci`、`npm run lint`、`npm run typecheck`、`npm run test`、`npm run build` 全通过；`python scripts/check_template.py` 与 `python scripts/check_app_clean.py APP` 均为 0 错误 0 警告。
- 结果：W06 已验证完成；W07 固定列强校验、W08 drag plan、W12 build 不包含在本模块内。
- 下一步：等待用户指定下一模块；若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W11

- 已完成：按用户指令实现媒体资源导入：Folder 与 ZIP；后端将图片/音频复制到 runtime `media/images/` / `media/audio/`，保留安全 relative path，返回 `stored_path`、`sha256`、size、source_type；媒体引用区分 invalid media filename error、missing media warning、unreferenced media info；ZIP 成员会先整体校验，path traversal 不会部分落盘。前端 Import Library 已展示 invalid/missing/unreferenced 资源问题汇总与明细。
- 已修改文件：`APP/local_web_admin_server/backend/app/api/imports.py`、`APP/local_web_admin_server/backend/app/services/import_uploads.py`、`APP/local_web_admin_server/backend/app/services/sync_service.py`、`APP/local_web_admin_server/backend/tests/test_import_uploads.py`、`APP/local_web_admin_server/frontend/src/app/App.tsx`、`APP/local_web_admin_server/frontend/src/styles/global.css`、`APP/local_web_admin_server/frontend/tests/App.test.tsx`、相关 docs/QA。
- 已运行命令：`python scripts/check_template.py`；W11 focused pytest 6 passed；W11 + library build pytest 14 passed；W11 + parser pytest 15 passed；frontend `npm.cmd run lint`、`npm.cmd run typecheck`、`npm.cmd run build` 均通过；W11 focused Vitest 1 passed；最终又用 `%TEMP%` 隔离环境重跑同一组 W11 backend/frontend focused 验证并通过；APP clean 0 errors、4 warnings（现有 W13/W15 代码字段或测试假值里的 `password=`/`token=` 文本，已人工确认不是密钥）。
- 结果：W11 范围已验证完成；当时记录的 broader regression 缺口已在后续 W08/W09/W10/W13 收敛，W13 当前状态以 `docs/qa/QA_2026-05-12_W13_mobile_api.md` 为准。
- 下一步：等待用户指定下一模块；若继续 Web/Admin import flow，建议收敛 W08/W09/W10/W12；若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W11 Continue Verification

- 已完成：按用户“继续检查、实测/拟实测、不行就修”要求复核 W11；发现并修复失败请求可能半落盘/覆盖已有 stable media 的风险。资源导入现在先写 batch staging，全部路径与 ZIP 成员校验通过后才提交到 runtime `media/images/` / `media/audio/`。
- 已补充测试：失败请求不覆盖已有媒体、不留下半次导入；无 Excel references 时 media 会作为 unreferenced info；前端 resource upload 保留 `webkitRelativePath` 作为 multipart filename。
- 深度复验：W11 focused pytest 8 passed；W11 + library build 17 passed；W11 + parser 17 passed；backend full pytest 101 passed；frontend clean temp copy lint/typecheck/build、W11 focused Vitest 1 passed、frontend full Vitest 25 passed；API 拟实测、真实临时 Uvicorn HTTP smoke、`pip check`、W11 code secret scan、frontend audit、`git diff --check` 均通过。
- 最终复查：再次运行 W11 focused pytest 8 passed、backend full pytest 105 passed、API 拟实测、真实临时 Uvicorn HTTP smoke、frontend clean copy lint/typecheck/build、W11 focused Vitest 1 passed、frontend full Vitest 27 passed、`pip check`、frontend audit、W11 code secret scan、diff check；均通过。初始根检查发现 APP 内 `frontend/node_modules`/`dist` 产物回潮，已作为交付卫生问题清理。
- 结果：W11 行为已通过实测/拟实测复验；未发现新的 W11 bug。

### 2026-05-12 W08

- 已完成：按用户指令实现 Sheet 到 Mobile Group 的拖拽构建器；Import Library 页面左侧 mobile groups / 右侧 source sheets，支持拖拽复制与按钮添加替代路径、source usage badges、同一 group 内重复 source sheet 防重、同一 source sheet 跨 group 复用、group 新增/删除确认、group name 编辑、默认名跟随顶部 sheet、group 内 sheet 上下重排、card count estimate，以及 group 内 duplicate `card_key` build readiness 阻断并展示所有来源行。
- 已修改文件：`APP/local_web_admin_server/backend/app/api/imports.py`、`APP/local_web_admin_server/backend/app/services/import_uploads.py`、`APP/local_web_admin_server/backend/tests/test_import_uploads.py`、`APP/local_web_admin_server/frontend/src/app/App.tsx`、`APP/local_web_admin_server/frontend/src/features/import-plans/ImportPlanBuilder.tsx`、`APP/local_web_admin_server/frontend/src/features/import-plans/importPlanModel.ts`、`APP/local_web_admin_server/frontend/src/styles/global.css`、`APP/local_web_admin_server/frontend/tests/App.test.tsx`、`APP/local_web_admin_server/frontend/tests/importPlanModel.test.ts`、相关 docs/QA。
- 已运行命令：`python scripts/check_template.py`；导入相关 backend pytest 24 passed；frontend `npm.cmd run lint`、`npm.cmd run typecheck`、`npm.cmd run test -- --reporter=dot` 22 passed、`npm.cmd run build`、`npm.cmd audit --audit-level=moderate`、Vite preview HTTP 200 smoke、debug/secret scan；`python scripts/check_app_clean.py APP` 0 errors/0 warnings。
- 结果：W08 范围已验证完成；前端完整测试已从此前 W08 失败状态收敛为通过。当时记录的 mobile sync 问题已在后续 W13 完成，当前状态以 `docs/qa/QA_2026-05-12_W13_mobile_api.md` 为准。
- 下一步：等待用户指定下一模块；若继续 Web/Admin import flow，建议做 W09/W10/W12；若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W08 Continue Verification

- 已完成：按用户“继续、详细检查方案、实测或拟实测、不行修复再测”的要求，对 W08 重新做深度复查；检查方案覆盖规格对照、后端 full regression、前端 clean-copy regression、浏览器拟实测、debug/secret 扫描、生成物清理和根检查。
- 已修复：usage badge 在同名 group 下原来会显示重复 group name，现改为 `Group N: name` 以区分真实目标 group；补齐缺失的 `0003_validation_issue_group_metadata.sql` schema-history marker，保证 backend migration 测试和全量回归一致。
- 已运行命令：backend clean venv full pytest 最终 101 passed；`backend\tests\test_database.py` 10 passed；frontend clean temp copy lint/typecheck/test/build/audit 全通过，Vitest 25 passed；Vite preview + Playwright + 本机 Chrome 浏览器拟实测通过，覆盖拖拽、duplicate block、cross-group reuse、删除确认、移动端 overflow 和 console/network error 监听。
- 结果：W08 当前未发现未修复 bug；本轮复查证据已写入 `docs/qa/QA_2026-05-12_W08_import_plan_builder.md`。

### 2026-05-12 W09

- 已完成：按用户指令实现 Import Plan 保存/加载/导入/导出；后端新增 `/api/import-plans` list/create/load/update/duplicate/delete、JSON import/export、Excel `.xlsx` export，当前 plan 保存到 runtime `import_plans/` JSON 文件；Excel export 包含 `PlanSummary`、`MobileGroups`、`GroupSheets`、`SourceSheets`、`ValidationSummary` 五个 sheet。前端新增 `Import Plans` 管理页，支持 saved plan table、JSON editor、导入 JSON、保存/更新/复制/删除、导出 JSON/Excel。
- 已修改文件：`APP/local_web_admin_server/backend/app/api/import_plans.py`、`APP/local_web_admin_server/backend/app/schemas/import_plans.py`、`APP/local_web_admin_server/backend/app/services/import_plan_service.py`、`APP/local_web_admin_server/backend/app/utils/xlsx_writer.py`、`APP/local_web_admin_server/backend/app/main.py`、`APP/local_web_admin_server/backend/tests/test_import_plan_service.py`、`APP/local_web_admin_server/backend/tests/test_import_plan_api.py`、`APP/local_web_admin_server/frontend/src/features/import-plans/importPlanApi.ts`、`APP/local_web_admin_server/frontend/src/features/import-plans/ImportPlanManager.tsx`、`APP/local_web_admin_server/frontend/src/app/App.tsx`、`APP/local_web_admin_server/frontend/src/styles/global.css`、`APP/local_web_admin_server/frontend/tests/App.test.tsx`、相关 docs/QA。
- 已运行命令：`python scripts/check_template.py`；W09 focused backend pytest 9 passed；`%TEMP%/french-vocab-backend-w09-venv` 中 backend full pytest 95 passed；frontend `npm.cmd install`、`npm.cmd run lint`、`npm.cmd run typecheck`、`npm.cmd run test` 22 passed、`npm.cmd run build`；`python scripts/check_app_clean.py APP`。
- 结果：W09 范围已验证完成；同步盘内 `.venv` 曾出现依赖目录被移除的不稳定现象，最终后端验证改用 `%TEMP%` 干净 venv 作为准确信号。W09 当前使用文件存储，后续若统一 SQLite `import_plans` 表需要新增兼容迁移。
- 下一步：等待用户指定下一模块；若继续 Web/Admin import flow，建议做 W12/W17 或按用户要求继续收敛后续模块；若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W13

- 已完成：按用户指令实现 Mobile API：Discovery、Auth、Library、Sync；`/api/mobile/auth/*` 复用 W04 auth，`/api/mobile/health` 与 `/api/mobile/server/info` 复用 discovery/server info，`/api/mobile/library/version|manifest|bundle` 要求 Bearer session 并返回 active library 信息，`/api/mobile/sync/push|pull|full` 与 `/api/sync/*` 共用 sync service/repository。
- 已修改文件：`APP/local_web_admin_server/backend/app/api/dependencies.py`、`APP/local_web_admin_server/backend/app/api/auth.py`、`APP/local_web_admin_server/backend/app/api/mobile.py`、`APP/local_web_admin_server/backend/app/api/sync.py`、`APP/local_web_admin_server/backend/app/main.py`、`APP/local_web_admin_server/backend/app/schemas/sync.py`、`APP/local_web_admin_server/backend/app/services/sync_service.py`、`APP/local_web_admin_server/backend/app/repositories/sync_repository.py`、`APP/local_web_admin_server/backend/tests/test_w13_mobile_api.py`、`APP/local_web_admin_server/backend/tests/test_sync.py`、相关 docs/QA。
- 已运行命令：`python scripts/check_template.py`；W13 focused pytest 7 passed；W13+sync focused pytest 13 passed；validation/database focused 17 passed；backend full pytest 101 passed；frontend clean temp copy `npm.cmd run lint`、`npm.cmd run typecheck`、`npm.cmd run test` 22 passed、`npm.cmd run build`；`pip check`；`npm audit --audit-level=moderate`；`python scripts/check_app_clean.py APP`。
- 结果：W13 范围已验证完成；sync latest-wins、invalid token/session、invalid state rejection、sync logs/events、session/device refresh 均有测试覆盖。同步盘内 frontend `node_modules` 当前损坏，最终前端验证使用 `%TEMP%/french-vocab-frontend-w13-verify-*` 干净副本。
- 下一步：等待用户指定下一模块；W14/W15/W20 后续均已完成，若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W14

- 已完成：按用户指令实现 Sync Engine 与 Conflict Resolution；`/api/sync/*` 与 `/api/mobile/sync/*` 共用 sync service/repository，支持 push/pull/full，写入 `user_card_states`、`user_group_removals`、`user_element_visibility_states`、`user_image_states`、`user_text_overrides`、sync events/logs；`updated_at/since` 先规范化为 UTC，再按最新 `updated_at` 胜出。
- 已修改文件：`APP/local_web_admin_server/backend/app/api/sync.py`、`APP/local_web_admin_server/backend/app/schemas/sync.py`、`APP/local_web_admin_server/backend/app/services/sync_service.py`、`APP/local_web_admin_server/backend/app/repositories/sync_repository.py`、`APP/local_web_admin_server/backend/app/db/migrations.py`、`APP/local_web_admin_server/backend/app/db/sql_migrations/0001_initial_schema.sql`、`APP/local_web_admin_server/backend/app/db/sql_migrations/0002_w14_sync_engine.sql`、`APP/local_web_admin_server/backend/tests/test_sync.py`、相关 docs/QA。
- 已运行命令：`python scripts/check_template.py`；W14 focused pytest 9 passed；W03/W04/W13/W14 focused pytest 42 passed；backend full pytest 110 passed；frontend clean temp copy `npm ci`、lint、typecheck、test 27 passed、build、audit；TestClient sync smoke 与真实 uvicorn HTTP offset smoke；`python scripts/check_app_clean.py APP` 0 errors/0 warnings。
- 结果：W14 范围已验证完成；invalid token、request device mismatch、unknown/archived-known card、unknown group、invalid familiarity/field/element/image/timestamp/missing override text、UTC timestamp normalization、latest-wins、session/device refresh 均有测试覆盖。同步盘内 frontend `node_modules` 本轮反复恢复/丢失 `.bin`/包目录，最终前端验证使用 `%TEMP%/french-vocab-frontend-w14-recheck-*` 干净副本。
- 下一步：等待用户指定下一模块；W15/W20 后续均已完成，若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W12

- 已完成：按用户指令实现 Library Build、Versioning、Manifest、Bundle；`/api/library/build` 生成 `content.sqlite`、manifest、bundle zip，并写入 `library_versions`/active library；`/api/library/*` 与 `/api/mobile/library/*` 共用 active manifest/bundle；重建内容保留用户状态。
- 已修改文件：`APP/local_web_admin_server/backend/app/api/library.py`、`APP/local_web_admin_server/backend/app/api/mobile.py`、`APP/local_web_admin_server/backend/app/services/library_build.py`、`APP/local_web_admin_server/backend/app/schemas/library_build.py`、`APP/local_web_admin_server/backend/tests/test_library_build.py`、相关 sync/API 兼容文件与 docs/QA。
- 已运行命令：`python scripts/check_template.py`；W12 focused pytest 8 passed；W12+W13 focused pytest 15 passed；backend full pytest 95 passed；frontend clean temp copy `npm ci`、lint、typecheck、test 22 passed、build、audit；`python scripts/check_app_clean.py APP` 0 errors/0 warnings。
- 结果：W12 范围已验证完成；manifest/bundle/versioning/active library/content DB/user-state preservation/missing media warning/unsafe path rejection 均有测试覆盖。
- 下一步：等待用户指定下一模块；若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W19

- 已完成：按用户指令实现 Tests、Fixtures 与 Demo Data；新增生成式 demo Excel/media/import plan fixture，覆盖 intentional duplicate 与 fixed build 两条路径。
- 已修改文件：`APP/local_web_admin_server/backend/tests/fixtures/`、`APP/local_web_admin_server/backend/tests/test_w19_demo_data.py`、`APP/local_web_admin_server/backend/tests/test_admin_serving.py`、`APP/local_web_admin_server/frontend/tests/App.test.tsx`、`docs/TESTING.md`、`docs/PROJECT_STATE.md`、`docs/qa/QA_2026-05-12_W19_tests_fixtures_demo_data.md`、`docs/worklog/*`。
- 已运行命令：W19 focused pytest、W19 backend coverage set、backend full pytest、frontend clean temp-copy lint/typecheck/Vitest/build/audit、`pip check`、`compileall`、`git diff --check`、real Uvicorn W19 HTTP smoke。
- 结果：W19 质量层已通过；demo fixed import plan 可以 build，并支持 auth/device limit/sync latest-wins。
- 下一步：等待用户指定下一 Wxx/Mxx；若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W20

- 已完成：按用户指令实现 Security Rules 与 Local-Network Boundaries；集中添加 security boundary middleware、restricted CORS、security headers、`security_boundary` API 状态和 Settings UI 展示。
- 已修改文件：`APP/local_web_admin_server/backend/app/security/network_boundary.py`、`backend/app/config.py`、`backend/app/main.py`、`backend/app/api/health.py`、`backend/app/api/dependencies.py`、`backend/app/api/admin.py`、`backend/app/api/backups.py`、`backend/tests/test_w20_security.py`、`frontend/src/app/App.tsx`、`frontend/src/features/dashboard/ServerDashboard.tsx`、`frontend/tests/App.test.tsx`、相关 docs/QA。
- 已运行命令：W20 focused pytest 4 passed；W20+backup+dashboard focused 12 passed；backend full pytest 135 passed；frontend clean temp-copy `npm.cmd ci`、lint、typecheck、Vitest 31、build、audit 全通过；real Uvicorn W20 smoke 通过；`pip check`、`compileall`、debug scan、source secret-shape scan 通过。
- 结果：admin UI/docs/static/import/validation/build/backup/dashboard/log 管理面 localhost-only；mobile/discovery APIs LAN 可用；public internet disabled；wildcard/public CORS origins rejected。
- 下一步：等待用户指定下一 Wxx/Mxx；若回到 bootstrap，继续 M00 Flutter 工程结构。

### 2026-05-12 W16

- Completed: implemented W16 Server Dashboard, Logs, Health, and Status for `APP/local_web_admin_server`.
- Backend: added localhost-only `/api/server/dashboard` and `/api/server/logs`; dashboard aggregates runtime/server URLs, mDNS, active library version/build time/counts, user/device counts, last sync, and recent validation issues. Runtime request logging writes to rotating `server.log`; installer logs remain separate; log output redacts bearer/session/password/authorization-shaped text.
- Frontend: added live Dashboard and Logs workspaces wired into the existing admin shell; mobile fact rows stack cleanly at 390px width.
- Tests: W16 focused pytest 6 passed; W16+W20+backup adjacent pytest 14 passed; backend full pytest 137 passed; frontend lint/typecheck/Vitest 33/build/audit passed; real Uvicorn + Chrome dashboard/logs/mobile smoke passed.
- Continued recheck: found and fixed installer log filename/size-date visual collision in the Logs side panel; post-fix real-data Uvicorn + Chrome smoke verified active library, user/device, sync, validation issue, runtime POST logs, installer log summary, desktop/mobile screenshots, no console/network errors, no overflow; backend full now 142 passed.
- QA: `docs/qa/QA_2026-05-12_W16_server_dashboard_logs.md`.
- Next: wait for the user's next Wxx/Mxx instruction; if returning to bootstrap order, continue M00 Flutter project setup.

### 2026-05-12 W17

- Completed: implemented W17 Export Final Library Excel and confirmed the W09 Import Plan Excel export remains the Import Plan side of W17.
- Backend: added `GET /api/library/final-library.xlsx` and `backend/app/services/library_exports.py`; the workbook exports `ExportSummary` plus one sheet per mobile group with fixed schema columns plus source metadata, repeated cards per group, and no user learning/progress state.
- Frontend: added the built-library export link in the Web/Admin shell; full frontend regression also required adding `frontend/src/features/backups/BackupWorkspace.tsx` to satisfy existing W18 backup/restore tests.
- Tests: W17/W12/W09 focused backend set 25 passed; backend full pytest 135 passed from a clean temp venv; `pip check` passed; frontend lint/typecheck/Vitest 31/build/audit passed; real Uvicorn W17 HTTP smoke passed; browser smoke with temp Vite + local Chrome downloaded a valid Final Library `.xlsx`.
- Note: workspace-local `.venv` was corrupted by synced-folder instability during install, so authoritative backend verification used `%TEMP%` and the partial local `.venv` is treated as generated cleanup. Extra smoke failures were test-harness/environment issues, not W17 behavior: case-sensitive header lookup, occupied/reserved Vite ports, Playwright Chromium install hang, and an overly broad heading locator.
- QA: `docs/qa/QA_2026-05-12_W17_exports.md`.
- Next: wait for the user's next Wxx/Mxx instruction; if returning to bootstrap order, continue M00 Flutter project setup.

## Handoff Summary

- Current supplemental conclusion (2026-05-12 W16): W16 Server Dashboard, Logs, Health, and Status is complete and verified; do not redo W16 unless the user asks for changed dashboard/log behavior.

- Current supplemental conclusion (2026-05-12 W17): W17 Export Final Library Excel and Import Plan Excel is complete and verified; do not redo W17 unless the user asks for changed export behavior.

- 当前补充结论（2026-05-12 W20）：W20 Security Rules 与 Local-Network Boundaries 已完成并验证；不要重复做 W00/W01/W02/W03/W04/W05/W06/W07/W08/W09/W10/W11/W13/W14/W19/W20 基础能力。

- W14 验证：`python scripts/check_template.py` 通过；backend full pytest 110 passed；W03/W04/W13/W14 focused pytest 42 passed；frontend clean temp copy lint/typecheck/test/build/audit 全通过；TestClient sync smoke 与真实 uvicorn HTTP offset smoke 通过；APP clean 0 errors/0 warnings。

- W09 验证：W09 focused backend pytest 9 passed；backend full pytest 95 passed；frontend lint/typecheck/test/build 全通过；详见 `docs/qa/QA_2026-05-12_W09_import_plans.md`。

- 当前结论：W00/W01/W02/W03/W04/W05/W06/W07/W08/W09/W10/W11/W13/W14/W17/W19/W20 已完成；规格足够继续 M00 或用户指定的下一 Wxx/Mxx。
- 关键风险：真实局域网 mDNS 需要物理同 Wi-Fi 设备验收；不要把第一版扩成公网服务。
- 下一窗口继续动作：从 M00 开始，或按用户指定模块执行。
- 不要重复做：不要重建 W00-W11/W13/W14/W17/W19/W20 已完成的 Web/Admin 基础能力或重新发明项目目标/技术栈。
### 2026-05-12 W18

- Completed: Implemented Backup, Restore, and Local Data Directory for `APP/local_web_admin_server`. Added localhost-only backup status/create/download/restore API, atomic staged ZIP archives for `server.sqlite`, `import_plans`, `libraries`, `media`, `bundles`, and `settings`, exact restore confirmation, archive traversal/root/manifest validation, SQLite integrity checks, staging/rollback restore, and the Web/Admin Backups workspace.
- Modified files: `APP/local_web_admin_server/backend/app/api/backups.py`, `APP/local_web_admin_server/backend/app/services/backup_service.py`, `APP/local_web_admin_server/backend/app/schemas/backups.py`, `APP/local_web_admin_server/backend/app/services/storage_paths.py`, `APP/local_web_admin_server/backend/app/main.py`, `APP/local_web_admin_server/backend/tests/test_backups.py`, `APP/local_web_admin_server/frontend/src/app/App.tsx`, `APP/local_web_admin_server/frontend/src/features/backups/`, `APP/local_web_admin_server/frontend/tests/App.test.tsx`, and W18 docs/QA entries.
- Verification: W18 focused pytest 8 passed; backend full pytest 142 passed; backend compileall and pip check passed; frontend clean temp-copy lint/typecheck/Vitest 33/build/audit passed; real Uvicorn create/download/reject/mutate/restore smoke passed; real Chrome browser QA passed; root `check_template.py` and `check_app_clean.py APP` passed with 0 errors / 0 warnings.
- Result: W18 behavior is verified for create/download/status/restore, no partial ZIP publication on archive failure, restore rollback on apply failure, manifest rejection, path traversal rejection, localhost-only admin guard, user-state retention, settings restoration, and frontend restore confirmation gating.
- Next: wait for the user's next Wxx/Mxx instruction; if returning to bootstrap order, continue M00 Flutter project setup.
