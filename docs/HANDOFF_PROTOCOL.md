# docs/HANDOFF_PROTOCOL.md

用途：多窗口、多天、长任务接力时保证上下文不丢。

## 接力入口

用户说：

```text
继续：<TASK_ID>
```

Agent 必须读：

1. `AGENTS.md`
2. `docs/PROJECT_STATE.md`
3. `docs/worklog/TASKS_INDEX.md`
4. `docs/worklog/CURRENT_TASK.md`
5. `docs/worklog/tasks/TASK_<id>.md`
6. 该任务引用的 Wxx/Mxx spec、QA、research、源码

## 每轮结束必须写入 TASK

- 当前结论。
- 已完成内容。
- 已改文件。
- 已运行命令和结果。
- 失败、阻塞、风险。
- 下一步精确动作。
- 不要重复做的事。

## 多窗口规则

- 一个窗口尽量只做一个 Wxx/Mxx 或一个明确 TASK。
- 不同窗口共用接口时，先写/读 contract，不各自发明字段。
- 发现 spec 冲突时暂停并问用户或创建 ADR，不私自分叉。

## 完成任务时

1. 验证结果。
2. 长期结论写入长期文档。
3. 删除过期信息。
4. 从 `TASKS_INDEX.md` 移除。
5. 删除 TASK 文件。
6. 更新 `CURRENT_TASK.md`。
