# docs/DOCUMENT_POLICY.md

用途：保证文档是“可接力的长期记忆”，不是垃圾场。

## 文档分层

| 层 | 文件/目录 | 放什么 | 不放什么 |
|---|---|---|---|
| 入口 | `AGENTS.md` | 稳定工作协议 | 任务流水账 |
| 人类指南 | `README_FIRST_使用说明.md`、`USER_GUIDE.md` | 使用方法 | 项目进度细节 |
| 项目基线 | `PROJECT_BRIEF.md` | 目标、平台、MVP、硬约束 | 每轮实现细节 |
| 模块索引 | `docs/MODULE_INDEX.md` | Wxx/Mxx 链接和分工 | 任务日志 |
| 规格 | `docs/specs/` | Wxx/Mxx 详细验收标准 | 已废弃草稿 |
| 产品事实 | `docs/PROJECT_CONTEXT.md`、`FEATURES_AND_SCOPE.md`、`BUSINESS_RULES.md` | 流程、规则、不可破坏行为 | 长日志 |
| 架构/测试 | `ARCHITECTURE.md`、`TESTING.md`、`SECURITY.md` | 当前真实命令和规则 | 愿望清单 |
| 任务 | `docs/worklog/` | active/paused/blocked 接力状态 | 已完成历史堆积 |
| 临时 | `../AI Work Temp/` | 临时脚本、截图、长日志 | 长期记忆 |

## 更新规则

- 新事实写进最对应的一个地方，避免多处重复。
- 旧事实失效时删除或标记 superseded。
- 完成 TASK 必须迁移长期结论、从索引移除并删除 TASK 文件。
- 长日志放 `docs/worklog/logs/` 或 `TEMP_ROOT`。
- 默认不创建 archive。
- 中文优先，短准；英文只用于代码、路径、命令、API、固定术语。
