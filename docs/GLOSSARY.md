# docs/GLOSSARY.md

用途：记录项目术语，避免 AI 在不同窗口里换叫法。

| 术语 | 含义 | 备注 |
|---|---|---|
| Local Web Admin Server | 本地 Web 管理台 + FastAPI server | 第一版不是公网云端 |
| Source Excel File | 被导入/选择的 Excel workbook | 可多个 |
| Source Sheet | Excel 文件里的一个 sheet | 可复制进多个 mobile group |
| Mobile Group | 手机端学习分组 | 不是单独 App |
| Import Plan | sheet 到 mobile group 的映射 | 可保存/加载/导出 |
| Library | 构建出的词库内容包 | mobile 下载 |
| Library Manifest | 描述 library version、数量、bundle URL 的 JSON | mobile 先拉 manifest |
| Card | 一个词汇卡片 | `card_key` 唯一 |
| `card_key` | 稳定卡片 ID | 当前必须如 `chat_fr` |
| User State | 用户学习状态 | 不属于内容库 |
| Familiarity | 熟悉度 0-10 | 10 = mastered |
| Mastered | 已掌握状态 | 常规学习队列排除 |
| Global delete | 从所有组删除/隐藏 card | card-specific |
| Group removal | 只从某个 group 移除 card | group-specific |
| Text override | 用户覆盖显示文本 | 可恢复默认 |
| Element visibility | 卡片元素隐藏/显示 | 评分时持久化 |
| Latest-wins | 冲突用最新 `updated_at` 胜出 | server/mobile 一致 |
| Active device | 未过期且未 logout 的设备 session | 每账号最多 3 台 |
