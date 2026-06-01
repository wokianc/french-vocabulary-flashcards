# docs/PROJECT_CONTEXT.md

用途：保存产品背景和核心用户路径。

## 产品背景

本项目把“词库生产”和“手机学习”拆开：电脑端本地 Web 管理台负责导入 Excel、匹配图片/音频、校验、构建 library bundle；手机端负责下载、离线学习、记录熟悉度/隐藏状态/图片位置/文本覆盖，并与本地服务器同步。

## 核心用户路径

| ID | 用户路径 | 当前状态 | 不可破坏行为 |
|---|---|---|---|
| FLOW-001 | 管理员导入多个 Excel + 媒体资源 | spec_ready | 固定列校验；错误定位到文件/sheet/row/column |
| FLOW-002 | 管理员把 source sheet 拖入 mobile group | spec_ready | sheet 可复制到多个 group；同 group 禁止重复 card_key |
| FLOW-003 | 管理员验证并构建 library bundle | spec_ready | critical error 为 0 才能 build；资源缺失 warning 不阻塞 |
| FLOW-004 | 手机端发现/手动连接本地 server 并登录 | spec_ready | 3 设备限制；30 天 session；错误提示清楚 |
| FLOW-005 | 手机端下载/更新词库 | spec_ready | 相同 card_key 保留用户状态；缺失 card_key 标记 archived |
| FLOW-006 | 手机端学习闪卡并评分 1-10 | spec_ready | 点 10 直接 mastered；保存隐藏状态和图片 index；不卡顿 |
| FLOW-007 | 手机端离线学习后同步 | spec_ready | 离线可用；latest updated_at wins；过期后锁定但不删数据 |
| FLOW-008 | 用户编辑卡片显示文本并可恢复默认 | spec_ready | override 与默认内容分离，可恢复，不破坏原词库 |

## 关键对象 / 领域模型

| 对象 | 含义 | 关键字段 | 备注 |
|---|---|---|---|
| Library | 一次构建出的词库 | id, version, manifest | server 生成，mobile 下载 |
| Mobile Group | 手机学习分组 | group_id, name, sort_order | 由 import plan 决定 |
| Card | 词汇卡 | card_key, word_type, french_word | 当前只做 noun |
| NounDetails | 名词词形 | gender, masc/fem singular/plural | `0` 表示无该形式 |
| MediaAsset | 图片/音频资源 | type, index, sha256, path | 缺失 audio 禁用按钮 |
| UserCardState | 用户学习状态 | familiarity, mastered, deleted | `user_id + card_key` |
| UserGroupRemoval | 组内移除状态 | user_id, group_id, card_key | group-specific |
| UserTextOverride | 用户文本覆盖 | field_key, override_text | 可恢复默认 |
| DeviceSession | 登录设备/session | device_id, expires_at | 3 devices / 30 days |

## 默认体验原则

- 管理台是高效严肃工具，不是炫酷 dashboard。
- 手机学习页必须高级、紧凑、顺滑，优先 iPhone 竖屏手感。
- 所有长任务有进度、可诊断、不卡 UI。
- 所有导入错误能定位到来源。
- 用户学习状态永远不能被 library 更新无声覆盖。
