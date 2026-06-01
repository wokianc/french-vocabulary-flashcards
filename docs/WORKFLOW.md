# docs/WORKFLOW.md

## 标准工作流

```text
用户短提示
  → AGENTS.md
  → 判断 Wxx/Mxx/bugfix/小改/测试
  → 读取 READING_MAP 指向文档
  → 影响半径隔离
  → 读取对应 spec 验收标准
  → 实现最小闭环
  → 测试/lint/typecheck/build/manual smoke
  → 自修复
  → 文档同步
  → 任务关闭/接力摘要
```

## 首阶段工作流

```text
W00/W01/M00
  → 建立两端工程骨架
  → installer/start scripts 可运行或有明确失败提示
  → W03/M01/M02 统一 schema/models
  → W02/W04/W13/M03/M04/M05 打通 auth/library/sync contract
```

## 严格模式

适用于：数据模型、`card_key`、auth/session、设备限制、同步冲突、备份恢复、发布、删除/迁移。

严格模式下，Agent 必须先明确计划、风险、需要用户确认的动作。

## 快速模式

只适用于低风险可逆小改。即便快速，也不能跳过最小验证和最终说明。
