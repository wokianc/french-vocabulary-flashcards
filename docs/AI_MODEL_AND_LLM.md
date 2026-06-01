# docs/AI_MODEL_AND_LLM.md

用途：保存 AI / LLM / Agent 功能的工程规则。

## 当前产品范围

第一版产品本身**不包含 LLM 功能**。Codex/ChatGPT 只用于开发协作，不是运行时功能。

## 若未来加入 AI 功能

- 必须先让用户确认产品目标、成本、隐私和失败降级。
- 模型输出必须 schema 校验；不能直接写入词库覆盖用户数据。
- 不把 Excel 原始数据、密码、session token、私有媒体上传给第三方模型，除非用户明确授权。
- prompt injection、工具越权、成本失控作为默认风险。

## 当前 Agent 使用规则

- Codex 修改代码前读 `AGENTS.md` 和对应 Wxx/Mxx spec。
- 不懂或互斥先问。
- 完成后更新文档与 TASK，不依赖聊天历史。
