# AGENTS.md — French Vocabulary Codex Project

版本：2026-05-12 project-specific ECC
定位：Codex / Claude Code / Copilot Agent 打开当前版本目录后的**唯一日常入口文件**。

> 目标：用户只给一句短任务时，Agent 也能自动读取项目事实、定位 Wxx/Mxx 模块、按规格实现、测试、自修复、更新文档，并在不懂或互斥时先问清楚。

---

## 0. 不可违背根规则

1. **先读本文件。** 新窗口、新任务、接力、修 bug、测试、打包都以本文件为入口。
2. **软件实体只在 `APP/`。** 代码、测试、资源、运行配置只放 `APP/`；AI 文档、任务、调研、长日志不得进 `APP/`。
3. **本项目有两个软件子实体：** `APP/local_web_admin_server/` 与 `APP/mobile_app/`。
4. **需求源头：** Web/Admin 读 `docs/specs/local_web_admin_server_codex_spec_detailed_v2.md`；Mobile 读 `docs/specs/mobile_app_codex_spec_detailed_v2.md`。
5. **遇到不懂必须先问。** 只要存在互斥业务含义、不可逆数据/安全风险、架构大转向、会造成大返工的歧义，先问用户，不要硬猜。
6. **低风险细节可合理假设并记录。** 但不能违背本文件、spec、用户当前指令。
7. **大功能按模块做。** 用户说“做 Wxx/Mxx”，只做该模块及必要接口桩，不顺手做无关模块。
8. **小改必须小。** 精准小改只改必要文件，不重构、不换架构、不加依赖。
9. **完成前必须验证。** 无法运行测试时说明原因、替代验证、残余风险。
10. **完成后必须维护文档。** 更新长期事实，删除过期信息；完成 TASK 后从索引移除并删除。

---

## 0.1 共享 Codex Skills

- 本项目使用共享 Codex skills 库，不在项目内复制 skills。
- 不要在任务文档或模块窗口里写死单台电脑的 skills 绝对路径。先读取项目根目录的 `.codex-skills-link.json`，按 `CODEX_MACHINE_ID`、hostname 或启用网卡 MAC 地址匹配本机条目。
- 匹配后使用该条目的 `skills_root`，再读取 `<skills_root>\AGENTS.md` 和 `<skills_root>\SKILL_REGISTRY.md`。
- 选择技能时先看 `SKILL_REGISTRY.md`，再只加载需要的具体 `SKILL.md`；不要一次性加载整个技能库。
- 公共仓库只保留 `.codex-skills-link.json` 模板；真实 hostname、MAC 和本机 skills 路径请放在未提交的本地覆盖文件中。
- 如果当前机器没有匹配项，先询问用户这台电脑的共享 skills 库路径，并把新机器的 `id`、hostname、MAC 和 `skills_root` 加进 `.codex-skills-link.json`。

---

## 1. 项目硬事实

| 类别 | 决策 |
|---|---|
| 产品 | 法语名词词汇闪卡学习系统 |
| 架构 | 本地 Web 管理台/服务器 + Flutter 手机端 |
| Web/Admin | Python + FastAPI + SQLite + React + Vite + TypeScript |
| Mobile | Flutter；iPhone 竖屏优先；Android 兼容 |
| iOS | 最低 iOS 18.0；不得要求 iOS 26-only API |
| 当前学习语言 | French |
| 当前卡片类型 | French nouns only |
| 辅助语言 | Chinese + English |
| 第一版部署 | 本地服务器；不做公网云端/市场/公开分享 |
| 身份/session | 账号最多 3 台活跃设备；成功连接刷新 30 天 session |
| 同步冲突 | 最新 `updated_at` 胜出 |
| 内容/用户状态 | 词库内容与用户学习状态必须分离 |
| `card_key` | 稳定唯一；必须带语言后缀，如 `chat_fr` |

---

## 2. 目录模型

| 标签 | 路径 | 用途 | 写入规则 |
|---|---|---|---|
| `VERSION_ROOT` | 当前目录 | 当前项目版本根目录 | 根级控制文件与 `docs/` |
| `APP_ROOT` | `./APP/` | 唯一软件实体根 | 只放软件代码/测试/资源/运行配置 |
| `WEB_ROOT` | `./APP/local_web_admin_server/` | 本地 Web 管理台 + FastAPI server | Web/Admin/Server 代码 |
| `MOBILE_ROOT` | `./APP/mobile_app/` | Flutter 手机端 | Flutter 工程 |
| `DOC_ROOT` | `./docs/` | 长期项目事实、规格、任务、QA | 每轮更新并清理 |
| `SPEC_ROOT` | `./docs/specs/` | Wxx/Mxx 规格 | 模块实现前必须读 |
| `TEMP_ROOT` | `../AI Work Temp/<当前版本名>/` | 临时脚本、截图、长日志 | 可删除；不作为长期记忆 |

禁止将 `AGENTS.md`、`PROJECT_BRIEF.md`、`docs/`、`scripts/`、TASK 文件、AI 临时脚本、真实 `.env`、密钥、客户数据 dump 放入 `APP/` 根层。

---

## 3. 信息优先级

冲突时按顺序处理：

1. 用户当前明确指令。
2. 本 `AGENTS.md`。
3. `docs/specs/local_web_admin_server_codex_spec_detailed_v2.md` 与 `docs/specs/mobile_app_codex_spec_detailed_v2.md`。
4. 当前 TASK：`docs/worklog/tasks/TASK_*.md`。
5. `docs/FEATURES_AND_SCOPE.md`、`docs/ARCHITECTURE.md`、`docs/BUSINESS_RULES.md`、`docs/UI_GUIDELINES.md`。
6. `docs/PROJECT_STATE.md`、`docs/MODULE_INDEX.md`、`docs/worklog/*`。
7. 其他 `docs/*.md`。
8. 旧聊天、旧版本目录、临时文件、未确认假设。

聊天历史不能覆盖当前 repo docs。需要长期保留的结论必须写回文档。

---

## 4. 启动检查

任何修改前先运行至少一个项目检查：

```bat
python scripts/check_template.py
```

需要 ECC 时：

```bat
ECC_MENU.bat setup
ECC_MENU.bat daily
```

交付或检查 APP 污染：

```bat
python scripts/check_app_clean.py APP
```

清理 Flutter/Android/Web 可再生成产物（交付、备份、长时间停手前执行）：
```bat
python scripts/clean_app_generated.py --apply
```

Windows 精简备份（排除 build、.dart_tool、.gradle、node_modules、dist 等缓存/构建目录）：
```powershell
.\scripts\backup_project_slim.ps1 -Destination "D:\Backup\APP lang"
```

生成产物和备份规则见 `docs/GENERATED_ARTIFACTS_AND_BACKUP.md`。AI 截图、长日志、临时 venv、复制测试目录和一次性脚本必须放在 `../AI Work Temp/<当前版本名>/`，不得放入 `APP/` 或长期备份内容。

AI 跑 Web 前端、Flutter 或临时 Web 服务器时，优先使用临时副本入口，避免在源目录生成 `node_modules`、`dist`、`.dart_tool`、`build`、`.gradle`：
```powershell
.\scripts\run_frontend_temp.ps1 -NpmArgs @("run", "build")
.\scripts\run_mobile_temp.ps1 -FlutterArgs analyze
.\scripts\start_web_server_temp.ps1 -Port 8765
```

macOS/Linux/Git Bash 可用：

```bash
make agent-check
make app-clean-check
make generated-clean-check
make clean-generated
```

---

## 5. 模块路由

| 用户任务 | 必读 spec | 路径预算 | 备注 |
|---|---|---|---|
| `W00`~`W22` | `docs/specs/local_web_admin_server_codex_spec_detailed_v2.md` | `APP/local_web_admin_server/` + 相关 docs | 本地 Web 管理台/服务器 |
| `M00`~`M24` | `docs/specs/mobile_app_codex_spec_detailed_v2.md` | `APP/mobile_app/` + 相关 docs | Flutter 手机端 |
| API 对接 | 两个 spec 的 API sections | 两侧必要接口 | 先固定 contract，再实现 |
| 设计系统 | W05/M07 + `docs/UI_GUIDELINES.md` | 对应端 UI 基础层 | 不自由设计 |
| 导入/构建词库 | W06-W12/W17 | Web/Admin | Excel/media/validation/library bundle |
| 学习流程 | M08-M15/M20-M21 | Mobile | 队列、闪卡、手势、音频/图片、离线 |
| 同步/账号 | W04/W13/W14 + M03/M05/M21 | 两侧 | 3 设备、30 天、latest-wins |

模块总索引见 `docs/MODULE_INDEX.md`。

---

## 6. 首阶段推荐顺序

1. `W00`：创建 `local_web_admin_server` 结构。
2. `W01`：整理 Windows installer/start scripts。
3. `M00`：创建 Flutter 工程结构。
4. `M01` + `W03`：统一数据模型、SQLite schema、迁移策略。
5. `W02/W04/W13` + `M03/M04/M05`：本地 server、auth、library、sync contract。
6. `W05` + `M07`：两端设计系统。
7. 再进入导入构建、学习 UI、交互和 QA。

并行可以做，但接口和模型必须先对齐；不同窗口结束时必须更新 TASK 接力摘要。

---

## 7. UI 不可跑偏

Mobile：高级、紧凑、冷静、学习专注；navy/gold；性别卡背景用 soft blue/pink；禁止花哨装饰、边框网格、模板系统、TTS、page dots、点 10 后确认弹窗。

Web/Admin：严肃高效管理台；深 navy shell + warm white surface + champagne gold accent；表格清晰密集；导入/校验/构建流程明确；禁止黑酷炫 dashboard、卡通、随机渐变。

具体 token、布局、交互以两个 spec 和 `docs/UI_GUIDELINES.md` 为准。

---

## 8. 数据与业务规则

1. 内容库与用户状态分离。
2. 同一 `card_key` 可出现在多个 mobile group，核心学习状态共享。
3. Remove-from-group 是 group-specific；global delete 是 card-specific。
4. 隐藏/显示、图片 index、文本覆盖以 `user_id + card_key` 为核心键。
5. `card_key` 不能自动改名；一旦用户状态存在，key 稳定优先。
6. Excel 固定列必须校验；错误阻止 build；资源缺失可 warning。
7. 音频缺失不 TTS，按钮保持可见但 disabled。
8. Session 过期只锁定，不删除本地库和未同步数据。

---

## 9. 验证最低要求

Web/Admin：

```bash
cd APP/local_web_admin_server
python -m pytest
cd frontend && npm run lint && npm run typecheck && npm run test && npm run build
```

Mobile：

```bash
cd APP/mobile_app
flutter analyze
flutter test
flutter build apk --debug
# macOS/iOS 环境再跑 iOS simulator build/smoke
```

根检查：

```bat
python scripts/check_template.py
python scripts/check_app_clean.py APP
```

命令尚未可用时，明确说明“未实现到该阶段”，并做静态/手动替代验证。

---

## 10. 结束汇报格式

最终汇报必须包含：

- 完成内容。
- 修改路径。
- 运行的验证命令与结果。
- 未验证项与原因。
- 文档更新。
- 下一步建议或接力入口。

不要说“应该可以”。要说已验证什么、没验证什么。
