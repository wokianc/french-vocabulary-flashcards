# docs/USER_DECISIONS.md

用途：保存用户明确做过的长期决策。

| Decision ID | 日期 | 决策 | 影响范围 | 可否反悔 | 备注 |
|---|---|---|---|---|---|
| UD-001 | 2026-05-12 | 手机端使用 Flutter | Mobile | 可，但会大返工 | iPhone 优先，Android 兼容 |
| UD-002 | 2026-05-12 | 本地 Web 管理台 + server，不用 PySide/PyQt | Web/Admin | 可，但会大返工 | 浏览器打开管理台 |
| UD-003 | 2026-05-12 | Backend 使用 FastAPI + SQLite | Web/Admin | 可，但会影响 W00-W14 | local-only 第一版 |
| UD-004 | 2026-05-12 | Web frontend 使用 React + Vite + TypeScript | Web/Admin | 可，但会大返工 | premium admin UI |
| UD-005 | 2026-05-12 | 当前只做 French noun cards | Domain | 可扩展，不先实现 | 保留未来多语言/多 card type |
| UD-006 | 2026-05-12 | `card_key` 必须带语言后缀，如 `chat_fr` | Data/import/sync | 不建议反悔 | 防未来跨语言冲突 |
| UD-007 | 2026-05-12 | 第一版 local-only，不做公网云端/分享/市场 | Product/security | 可未来重评估 | W21 只保留设计余地 |
| UD-008 | 2026-05-12 | 无 TTS，音频只来自用户文件 | Mobile/media | 可未来重评估 | 缺 audio 禁用按钮 |
