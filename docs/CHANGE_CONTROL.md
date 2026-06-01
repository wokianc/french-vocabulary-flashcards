# docs/CHANGE_CONTROL.md

用途：记录影响功能范围、架构、数据、安全、发布方式的变化。

| Change ID | 日期 | 类型 | 摘要 | 影响 | 验证 | 文档同步 |
|---|---|---|---|---|---|---|
| CHG-001 | 2026-05-12 | docs | 通用 VIBE/Codex/ECC 模板特化为法语词汇项目 | 项目入口、规格、模块、任务、APP 子目录 | `python scripts/check_template.py` | AGENTS/PROJECT_BRIEF/docs/specs/docs/worklog |
| CHG-002 | 2026-05-12 | data | 明确 `card_key` 必须带 `_fr` 后缀 | Excel parser、DB、sync、mobile state | 待 W07/M01/W03 实现后测试 | specs/BUSINESS_RULES/FEATURES |

类型：`feature`、`bugfix`、`refactor`、`security`、`data`、`release`、`docs`。
