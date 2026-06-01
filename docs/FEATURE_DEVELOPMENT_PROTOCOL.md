# docs/FEATURE_DEVELOPMENT_PROTOCOL.md

用途：把“添加一个功能”变成可重复的产品级工程流程。

## 生命周期

### 1. Intake

- 解析用户目标。
- 判断任务类型和风险。
- 识别功能 archetype。
- 检查项目事实是否足够。

### 2. Research

满足调研触发条件时：

- 查官方文档、成熟产品、开源项目、安全/UX 规范。
- 记录到 `docs/PRODUCT_RESEARCH.md` 或 `docs/research/`。
- 转成验收标准。

### 3. Specification

为大功能创建或更新 `docs/specs/FEATURE_<id>.md`：

- 用户故事。
- 非目标。
- 用户路径。
- 状态矩阵。
- 数据/权限/安全。
- 性能目标。
- 测试计划。
- 文档更新计划。

### 4. Change Radius

按 `docs/CHANGE_RADIUS_ISOLATION.md` 明确：允许路径、避免路径、禁止路径、依赖预算、行为预算。

### 5. Implementation

- 小步实现。
- 避免无关重构。
- 关键逻辑保持简洁、可测试、可诊断。
- 优先高内聚、低耦合、快算法、少依赖。

### 6. Verification

- 运行相关自动化测试。
- 手动 smoke 核心路径。
- 验证失败路径和边界。
- 性能/大数据量/并发按需验证。

### 7. Self-heal

- 测试失败先修。
- 体验缺口先补。
- 文档不一致先改。
- 再跑验证。

### 8. Documentation

- 更新 feature register、spec、testing、architecture、安全、release 等。
- 删除过期信息。
- 完成 TASK 后移除并删除。

### 9. Delivery Report

最终回复必须包含：完成内容、验证结果、文档更新、影响范围、风险/未验证项。
