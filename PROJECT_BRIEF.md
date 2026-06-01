# PROJECT_BRIEF.md

用途：保存项目最核心、最稳定的启动信息。

---

## 1. 项目一句话

开发一个**法语名词词汇闪卡学习系统**：用本地 Web 管理台导入 Excel/图片/音频资源并构建词库，手机端 Flutter App 下载词库、离线学习、同步学习进度和用户改写内容。

## 2. 目标用户

- 主要用户：需要系统学习法语名词、并用中英辅助理解的学习者。
- 初始用户：项目所有者本人，后续可扩展给类似学习者。
- 用户技术水平：学习端应普通用户可用；管理台允许偏高级但必须清晰。
- 使用场景：电脑上整理词库/媒体资源；手机上高频碎片化学习；局域网内同步数据。

## 3. 产品目标

- 北极星目标：让法语名词学习卡片内容完整、视觉高级、学习节奏快、状态不丢失。
- MVP 必做：本地 Web 管理台 + 手机 App + Excel/media 导入 + 词库构建 + 账号/session + 3 设备限制 + 下载词库 + 离线学习 + latest-wins 同步。
- 明确非目标：第一版不做公网云端、公开分享、词汇市场、TTS、卡片模板系统、图片/音频编辑、复杂 SRS 算法。
- 长期愿景：保留未来更多语言、更多词性/卡片类型、云端/分享能力的架构扩展点。

## 4. 平台与技术栈

| 项 | 当前选择 | 备注 |
|---|---|---|
| 项目实体 | `APP/local_web_admin_server` + `APP/mobile_app` | 一个产品，两端协作 |
| 手机端 | Flutter stable | iPhone 竖屏优先，Android 兼容 |
| iOS | 最低 iOS 18.0 | 不要求 iOS 26-only API |
| 本地后端 | Python + FastAPI | 提供 admin UI 和 mobile API |
| Web 前端 | React + Vite + TypeScript | 本地浏览器管理台 |
| 数据库 | SQLite | 内容库、用户、设备、session、sync state |
| 内容输入 | Excel + image/audio folders/ZIP | 固定列校验，media matching |
| 包管理 | Python venv/pip 或 pyproject；npm | 以 W00/W01 实现为准 |
| 测试 | pytest / frontend tests / Flutter tests | 详见 `docs/TESTING.md` |

## 5. 体验偏好

- 默认质量：产品级，不交低配 demo。
- 视觉：高级、紧凑、冷静、学习专注；不要花哨。
- 语言：文档/汇报中文优先；代码、路径、命令英文。
- 多窗口：允许 Codex 按 Wxx/Mxx 模块并行开发。
- 小改：严格影响半径隔离。
- 大功能：先读 spec，必要时补规格，再实现和验证。

## 6. 高风险边界

- 密码：必须 salted hash，不能明文存储或明文展示。
- Session：30 天规则必须一致；过期锁定但不删数据。
- 设备：每账号最多 3 台 active devices。
- 用户状态：必须与内容库分离；library 更新不得破坏学习进度。
- `card_key`：必须稳定，当前 French noun 使用 `_fr` 后缀，例如 `chat_fr`。
- 本地网络：默认局域网使用；第一版不做公网暴露。
- 真实数据：导入/备份/日志不得泄露敏感信息。

## 7. 当前版本目标

- 本版本目标：建立可运行的两端项目骨架，然后按 Wxx/Mxx 模块实现完整 MVP。
- 本版本不做：云端服务、公开分享、市场、模板系统、TTS、图片/音频编辑、复杂 SRS。
- 交付方式：开发协作包交付整个目录；最终软件交付默认只交付 `APP/`。
