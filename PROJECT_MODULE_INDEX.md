# PROJECT_MODULE_INDEX.md

用途：给 Codex 多窗口分工使用。用户可以直接说“只做 W07”或“只做 M10”。

## 使用规则

```text
只实现 <Wxx/Mxx>。读取对应 spec 的该模块，遵守 AGENTS.md，不做无关模块。必要时只写接口桩。完成后运行相关验证并更新文档。
```

## Web/Admin + Server 模块

| Module | 名称 | Spec 链接 | 建议路径 |
|---|---|---|---|
| W00 | Monorepo Setup and Folder Structure | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W00) | `APP/local_web_admin_server/` |
| W01 | Robust Windows Installer BAT and Start Scripts | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W01) | `APP/local_web_admin_server/` |
| W02 | FastAPI Server Core and Local Service Lifecycle | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W02) | `APP/local_web_admin_server/` |
| W03 | SQLite Schema, Migrations, and Data Access Layer | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W03) | `APP/local_web_admin_server/` |
| W04 | Auth, Users, Password Hashing, Sessions, 3 Devices | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W04) | `APP/local_web_admin_server/` |
| W05 | Web Admin Design System and App Shell | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W05) | `APP/local_web_admin_server/` |
| W06 | Excel and Resource Upload / Selection | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W06) | `APP/local_web_admin_server/` |
| W07 | Excel Parser and Fixed Column Validation | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W07) | `APP/local_web_admin_server/` |
| W08 | Drag-and-Drop Sheet-to-Mobile-Group Builder | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W08) | `APP/local_web_admin_server/` |
| W09 | Import Plan Save / Load / Export JSON / Export Excel | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W09) | `APP/local_web_admin_server/` |
| W10 | Duplicate card_key and Validation Report UI | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W10) | `APP/local_web_admin_server/` |
| W11 | Media Asset Ingestion: Folder and ZIP | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W11) | `APP/local_web_admin_server/` |
| W12 | Library Build, Versioning, Manifest, Bundle | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W12) | `APP/local_web_admin_server/` |
| W13 | Mobile API: Discovery, Auth, Library, Sync | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W13) | `APP/local_web_admin_server/` |
| W14 | Sync Engine and Conflict Resolution | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W14) | `APP/local_web_admin_server/` |
| W15 | User and Device Management UI | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W15) | `APP/local_web_admin_server/` |
| W16 | Server Dashboard, Logs, Health, Status | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W16) | `APP/local_web_admin_server/` |
| W17 | Export Final Library Excel and Import Plan Excel | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W17) | `APP/local_web_admin_server/` |
| W18 | Backup, Restore, and Local Data Directory | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W18) | `APP/local_web_admin_server/` |
| W19 | Tests, Fixtures, and Demo Data | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W19) | `APP/local_web_admin_server/` |
| W20 | Security Rules and Local-Network Boundaries | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W20) | `APP/local_web_admin_server/` |
| W21 | Future Cloud / Sharing Reserved but Not Implemented | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W21) | `APP/local_web_admin_server/` |
| W22 | Explicitly Forbidden Features | [Go](docs/specs/local_web_admin_server_codex_spec_detailed_v2.md#W22) | `APP/local_web_admin_server/` |

## Mobile App 模块

| Module | 名称 | Spec 链接 | 建议路径 |
|---|---|---|---|
| M00 | Project Setup, Folder Structure, Packages | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M00) | `APP/mobile_app/` |
| M01 | Domain Models and Data Contracts | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M01) | `APP/mobile_app/` |
| M02 | Local SQLite Database and Repositories | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M02) | `APP/mobile_app/` |
| M03 | Server Discovery, Login, Sessions, Device Limit | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M03) | `APP/mobile_app/` |
| M04 | Library Download, Versioning, and Import | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M04) | `APP/mobile_app/` |
| M05 | Sync Engine for User State | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M05) | `APP/mobile_app/` |
| M06 | App Shell, Navigation, Routing, Global State | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M06) | `APP/mobile_app/` |
| M07 | Visual Design System and Reusable Components | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M07) | `APP/mobile_app/` |
| M08 | Group List / Home Dashboard | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M08) | `APP/mobile_app/` |
| M09 | Learning Queue Engine | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M09) | `APP/mobile_app/` |
| M10 | Flashcard Screen Layout — First Page and Second Page | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M10) | `APP/mobile_app/` |
| M11 | Flashcard Interactions and Gesture Conflict Rules | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M11) | `APP/mobile_app/` |
| M12 | Familiarity Buttons and Card Transition Animation | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M12) | `APP/mobile_app/` |
| M13 | Previous Card Recovery Gesture | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M13) | `APP/mobile_app/` |
| M14 | Audio Playback and Disabled Audio States | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M14) | `APP/mobile_app/` |
| M15 | Image Display, Image Cache, Hidden Image State | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M15) | `APP/mobile_app/` |
| M16 | Mastered Cards Screen | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M16) | `APP/mobile_app/` |
| M17 | Deleted and Removed Cards Recovery | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M17) | `APP/mobile_app/` |
| M18 | Global Search | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M18) | `APP/mobile_app/` |
| M19 | Card Edit Screen and Restore Defaults | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M19) | `APP/mobile_app/` |
| M20 | Settings: Translation, Haptics, Download, Server | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M20) | `APP/mobile_app/` |
| M21 | Offline Mode, Session Expiry Lock, Local Data Protection | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M21) | `APP/mobile_app/` |
| M22 | Tests, Mock Data, and QA Fixtures | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M22) | `APP/mobile_app/` |
| M23 | Performance, Accessibility, and Polish Rules | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M23) | `APP/mobile_app/` |
| M24 | Explicitly Cancelled / Forbidden Features | [Go](docs/specs/mobile_app_codex_spec_detailed_v2.md#M24) | `APP/mobile_app/` |

## 推荐并行批次

| 批次 | 模块 | 目标 |
|---|---|---|
| P0 | W00, W01, M00 | 两端工程骨架、安装/启动脚本 |
| P0 | W03, M01, M02 | 数据模型、SQLite、repository 合同 |
| P0 | W02, W04, W13, M03, M04, M05, M21 | server/auth/library/sync/offline |
| P1 | W05, M07 | 两端设计系统，防 UI 跑偏 |
| P1 | W06-W12, W17 | Excel/media/import plan/validation/library build |
| P1 | M06, M08-M15, M20 | 手机学习核心 UI 与交互 |
| P2 | W15-W20, M16-M19, M22-M23 | 管理、恢复、搜索、QA、性能、安全 |
| Reserve | W21, W22, M24 | 保留未来能力与禁止项，不实现禁用功能 |
