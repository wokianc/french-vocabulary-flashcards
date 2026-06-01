# docs/RELAY_TESTING.md

用途：接力 + 边测边修的短入口。

## 每轮必须记录

- 当前 Wxx/Mxx/TASK 目标和非目标。
- Allowed paths / Avoid paths / Forbidden paths。
- 已改文件。
- 已运行命令和结果。
- 失败原因、已排除方案、风险。
- 下一步第一件事。
- 长日志位置。

## 不能做

- 不能为了通过测试删除断言、隐藏错误、扩大无关改动或伪造结果。
- 不能只在聊天里记录关键结论；必须写入 TASK 或长期文档。
- 不能在一个窗口同时做多个无关模块。
- 不能擅自改变 `card_key`、auth/session、sync conflict 规则。
