# docs/specs/

本目录是 Codex 实现功能的规格源头。

| 文件 | 用途 |
|---|---|
| `local_web_admin_server_codex_spec_detailed_v2.md` | W00-W22：本地 Web 管理台、FastAPI server、SQLite、导入/构建/同步 |
| `mobile_app_codex_spec_detailed_v2.md` | M00-M24：Flutter 手机端、学习队列、闪卡 UI、手势、离线/同步 |
| `_FEATURE_SPEC_TEMPLATE.md` | 后续新增大功能时使用 |

## 关键规则

- 用户指定 Wxx/Mxx 时，只做对应模块和必要接口桩。
- 任何模块不得违背 `AGENTS.md`、`PROJECT_BRIEF.md`、`docs/BUSINESS_RULES.md`。
- `card_key` 当前必须使用 `_fr` 后缀，例如 `chat_fr`。
- 规格变更必须同步 `docs/CHANGE_CONTROL.md` 和相关长期文档。
