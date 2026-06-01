# docs/RISKS_AND_DEBT.md

用途：保存长期风险和技术债，不放临时任务流水账。

| ID | 类型 | 描述 | 影响 | 优先级 | 缓解方案 | 状态 |
|---|---|---|---|---|---|---|
| RISK-001 | architecture | 两端 contract 可能不一致 | auth/library/sync 返工 | P0 | 先定义 DTO/schema/contract tests | active |
| RISK-002 | data | `card_key` 不稳定会破坏用户状态 | 学习记录串卡/丢失 | P0 | `_fr` 校验 + 禁止自动改名 | active |
| RISK-003 | UX | Codex 可能把 UI 做花哨或过松 | 不符合产品审美 | P1 | W05/M07 + UI guidelines 先做 | active |
| RISK-004 | environment | Windows 机器环境差异大 | 安装失败 | P1 | robust BAT + logs + fallback | active |
| RISK-005 | security | LAN server 暴露边界不清 | 本地数据风险 | P1 | W20 已集中限制 admin surface、CORS 与 security headers；公网/分享仍禁用 | mitigated_core |
| RISK-006 | performance | 大 Excel/media 导入阻塞 UI | 管理台卡死 | P1 | 后台任务、进度、取消、分页 | active |
| RISK-007 | mobile | 手势冲突影响学习体验 | 误触/状态错存 | P1 | M11 gesture priority tests | active |
