# docs/BUSINESS_RULES.md

用途：保存业务规则、计算规则、权限规则、边界规则。

| Rule ID | 规则 | 适用范围 | 例外 | 验证方式 |
|---|---|---|---|---|
| BR-001 | 当前学习语言是 French，当前 card type 只做 noun | 全项目 | 未来扩展但不实现 | model/spec tests |
| BR-002 | `card_key` 必须稳定唯一并带 `_fr` 后缀，如 `chat_fr` | 导入、库、同步 | 旧数据迁移需用户确认 | parser validation |
| BR-003 | 内容库与用户状态分离 | DB/API/mobile | 无 | schema/repository tests |
| BR-004 | 同一 card 可在多个 mobile group 中出现 | import/mobile | 同 group 不能重复 | import plan tests |
| BR-005 | `user_id + card_key` 共享 familiarity、mastered、visibility、image index、text override | mobile/sync | group removal 例外 | fixture tests |
| BR-006 | Remove-from-group 使用 `user_id + group_id + card_key` | mobile/sync | global delete 不适用 | recovery tests |
| BR-007 | sync conflict 使用 latest `updated_at` wins，且 sync `updated_at` 必须是可解析 timestamp | server/mobile | clock issue 需记录风险 | sync tests |
| BR-008 | 账号最多 3 台 active devices | auth | admin force logout 后可登录 | API tests |
| BR-009 | 成功 server connection 刷新 30 天 session | auth/mobile | 手动 logout 立即锁定 | integration tests |
| BR-010 | session 过期锁学习，不删除 local library、pending changes、user data | mobile | 无 | expiry tests |
| BR-011 | 点 familiarity 10 立即 mastered，无确认弹窗 | mobile learning | 用户未来要求改变 | widget/manual tests |
| BR-012 | 隐藏/显示状态只在评分时持久化 | mobile flashcard | 无 | state tests |
| BR-013 | 音频只来自用户文件；缺失则按钮 visible disabled；不 TTS | media/mobile | 无 | media tests |
| BR-014 | Excel 缺固定列、gender 非 m/f/mf、initial_familiarity 非 0-10 阻止 build | import | 无 | parser tests |
| BR-015 | 图片/音频文件缺失是 warning，不阻止 build | import/media | 用户可改为严格模式 | validation tests |
| BR-016 | noun form 中 `0` 表示 unavailable，UI 显示 `—` 或 Not available | mobile card | DB 保留 `0` | widget tests |
