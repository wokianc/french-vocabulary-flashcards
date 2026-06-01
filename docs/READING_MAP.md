# docs/READING_MAP.md

用途：让 Agent 根据任务类型快速决定该读哪些文档。

| 任务类型 | 必读 | 按需读 |
|---|---|---|
| 启动/kickoff | `AGENTS.md`、`PROJECT_BRIEF.md`、`docs/PROJECT_STATE.md`、`docs/MODULE_INDEX.md` | `CHATGPT_PRO_PROJECT_KICKOFF.md` |
| Wxx 模块 | `AGENTS.md`、`docs/specs/local_web_admin_server_codex_spec_detailed_v2.md` 对应 Wxx | `docs/ARCHITECTURE.md`、`docs/BUSINESS_RULES.md`、`docs/UI_GUIDELINES.md` |
| Mxx 模块 | `AGENTS.md`、`docs/specs/mobile_app_codex_spec_detailed_v2.md` 对应 Mxx | `docs/ARCHITECTURE.md`、`docs/BUSINESS_RULES.md`、`docs/UI_GUIDELINES.md` |
| API/同步 | W13/W14 + M03/M04/M05/M21 | `docs/SECURITY.md`、`docs/TRACEABILITY_MATRIX.md` |
| 导入/词库构建 | W06-W12/W17 | `docs/BUSINESS_RULES.md`、`docs/TESTING.md` |
| 手机学习 UI | M07-M15/M20 | `docs/UI_GUIDELINES.md`、`docs/PRODUCT_EXPERIENCE.md` |
| 账号/设备/session | W04/W15 + M03/M21 | `docs/SECURITY.md` |
| 精准小改 | `docs/CHANGE_RADIUS_ISOLATION.md`、相关源码、相关 spec | 相关 tests |
| Bug 修复 | `docs/TESTING.md`、`docs/QUALITY_GATES.md`、相关源码和 tests | `docs/INCIDENTS/*`、`docs/qa/*` |
| UI/UX | `docs/UI_GUIDELINES.md`、相关 W/M UI 模块 | `docs/global/ACCESSIBILITY.md` |
| 测试/回归 | `docs/TESTING.md`、`docs/qa/*`、相关 TASK | `docs/QUALITY_GATES.md` |
| 发布/打包 | `docs/RELEASE.md`、`docs/OPERATIONS.md`、`docs/DELIVERY_CHECKLIST.md` | `docs/delivery/*` |
| 接力/继续 | `docs/HANDOFF_PROTOCOL.md`、`docs/worklog/TASKS_INDEX.md`、`docs/worklog/CURRENT_TASK.md`、对应 TASK | 相关 spec / QA |
| 文档治理/health | `docs/DOCUMENT_POLICY.md`、`docs/worklog/*`、`docs/PROJECT_STATE.md` | 所有长期文档 |
