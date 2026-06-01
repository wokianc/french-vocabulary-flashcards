# docs/TRACEABILITY_MATRIX.md

用途：把项目目标、功能、模块、测试连起来。

| 需求/目标 | Web/Admin 模块 | Mobile 模块 | 关键测试 |
|---|---|---|---|
| 本地 server + admin UI | W00-W02/W05/W16 | M03 | server start, UI opens, LAN URL reachable |
| Excel/media 导入 | W06-W11 | M04/M15 | parser/media validation fixtures |
| Library build/download | W12/W17 | M04 | manifest/bundle/import merge tests |
| Auth/session/device | W04/W15 | M03/M21 | 3 devices, 30-day expiry, logout |
| User state sync | W13/W14 | M05/M21 | latest-wins, pending offline changes |
| Group/progress/queue | W12 | M08/M09/M16/M17 | progress, sorting, mastered exclusion |
| Flashcard UI | none | M10-M15/M20 | widget/manual gesture and media tests |
| Text override/edit | W14 | M19 | override/restore/sync tests |
| Search/recovery | W13/W14 | M16-M18 | search, deleted/group removal recovery |
| Security/local boundary | W20 | M03/M21 | auth failure, CORS, token/log checks |
| Backup/restore | W18 | none | backup contents, restore smoke |
| QA/performance/polish | W19 | M22/M23 | automated tests + manual checklist |
