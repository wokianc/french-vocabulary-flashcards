# docs/FEATURES_AND_SCOPE.md

用途：保存当前功能范围、非目标、验收标准和不可破坏行为。

## Feature Register

| Feature ID | 名称 | 状态 | 用户价值 | 验收标准摘要 | 不可破坏行为 | 相关 spec |
|---|---|---|---|---|---|---|
| F-WEB-SETUP | 本地 Web/Admin 工程骨架 | active | 可启动 server/admin | W00/W01/W02 通过 | 不把管理台做成桌面 PyQt | W00-W02 |
| F-WEB-IMPORT | Excel + 媒体导入 | active | 从现有材料生成词库 | 固定列、media matching、错误定位 | 不忽略 schema 错误 | W06-W11 |
| F-WEB-BUILD | Library build/version/bundle | active | 手机可下载词库 | manifest/bundle/version 正确 | 不把 user state 混进内容库 | W12/W17 |
| F-WEB-AUTH | 用户、密码、session、设备 | active | 手机登录和设备管理 | salted hash、3 devices、30 天 | 不存明文密码 | W04/W15 |
| F-WEB-SYNC | Mobile API + sync | active | 多设备学习状态同步 | auth/library/sync API 可用 | latest-wins 一致 | W13/W14 |
| F-WEB-OPS | dashboard/logs/backup/security | active | 可运行、排障、备份 | status/logs/backup/local boundary | 不公网暴露第一版 | W16/W18-W20 |
| F-WEB-FUTURE-RESERVE | Cloud/sharing 预留边界 | implemented | 未来扩展时有清晰边界且当前不误开放云功能 | local-only capabilities、存储路径抽象、sync store contract、禁止路由测试 | 不实现公网云/分享/市场/公开 profile/支付 | W21-W22 |
| F-MOB-SETUP | Flutter app 骨架 | active | 手机端可开发 | M00/M06 通过 | iPhone 优先但 Android 兼容 | M00/M06 |
| F-MOB-DATA | 本地 SQLite 与 repositories | active | 离线学习和状态保存 | models/db/repos 正确 | 不把 state 放 content model | M01/M02 |
| F-MOB-CONNECT | server discovery/login/session | active | 手机连接本地 server | 发现/手动/login/3 devices/30 天 | 过期锁定不删数据 | M03/M21 |
| F-MOB-LIBRARY | 词库下载/导入/更新 | active | 手机拿到最新内容 | version/merge/assets/cache | card_key 稳定保留状态 | M04 |
| F-MOB-SYNC | 用户状态同步 | active | 离线后可同步 | push/pull/latest-wins | 不丢 pending changes | M05 |
| F-MOB-LEARN | 学习首页、队列、闪卡 | active | 核心学习体验 | group/progress/queue/card pages | 点 10 直接 mastered | M08-M13 |
| F-MOB-MEDIA | 音频/图片显示与缓存 | active | 卡片内容完整 | missing audio disabled，图片浏览 | 不做 TTS/编辑 | M14-M15 |
| F-MOB-MANAGE | 搜索、已掌握、删除恢复、编辑 | active | 可找回和微调内容 | mastered/deleted/search/edit restore | override 不破坏默认内容 | M16-M19 |
| F-MOB-SETTINGS | 设置、翻译语言、触觉、下载/server | active | 个性化学习 | global/group translation priority | 不实现无关模板系统 | M20 |
| F-MOB-FUTURE-BOUNDARIES | Mobile 禁止功能边界 | implemented | 防止第一版误加取消功能 | M24 registry、route/dependency/import/widget tests | 不实现模板/TTS/page dots/云分享/市场/高级 SRS | M24 |
| F-QA-POLISH | 测试、性能、可访问性、打磨 | active | 产品级稳定 | fixtures/tests/60fps/accessibility | 不靠假数据掩盖问题 | W19/M22/M23 |

状态值：`draft`、`active`、`implemented`、`deprecated`、`removed`。

## Out of Scope

| ID | 不做什么 | 原因 | 何时重评估 |
|---|---|---|---|
| OOS-001 | 公网云端/公开分享/市场 | 第一版 local-only | 用户明确要求云端时 |
| OOS-002 | TTS fallback | 需求指定只用用户音频 | 用户明确改变音频策略时 |
| OOS-003 | 卡片模板系统/元素尺寸编辑/10 套模板 | 防 UI 和数据模型复杂化 | 用户重新定义产品方向时 |
| OOS-004 | 手机端 group membership 编辑 | 分组来自 admin import plan | 管理策略改变时 |
| OOS-005 | 复杂 SRS 算法 | 当前按 familiarity sorting | 用户要求 SRS 时 |
| OOS-006 | 图片/音频编辑 | 管理资源而不是媒体编辑器 | 用户要求素材编辑时 |

## 不可破坏行为

| ID | 行为 | 适用功能 | 验证方式 |
|---|---|---|---|
| INV-001 | `card_key` 稳定且当前用 `_fr` 后缀 | 全项目 | 导入校验 + model tests |
| INV-002 | 内容库与用户状态分离 | Web/Mobile data | schema/repository tests |
| INV-003 | 同 card 多 group 共享核心学习状态 | Mobile learning/sync | fixtures: card in two groups |
| INV-004 | Remove-from-group 是 group-specific | Mobile recovery | unit tests |
| INV-005 | 3 active devices 限制 | Auth | API tests |
| INV-006 | 30 天 session 过期锁定但不删数据 | Auth/offline | integration/manual tests |
| INV-007 | 缺音频不 TTS，只禁用按钮 | Mobile media | widget/manual tests |
| INV-008 | UI 高级紧凑不花哨 | UI | screenshot/manual checklist |
