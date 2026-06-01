# 法语词汇 Local Web Admin + Server — Codex 详细工程规格 v2（中文版）

> 目标读者：负责构建本地 Web 管理台与本地服务器的 Codex 或其他编程 Agent。
> 产品：Local Web Admin Console + FastAPI Server，用于导入 Excel/媒体词汇数据、构建词库、为手机端提供下载，并同步用户学习进度。
> 第一版：**仅本地服务器**。文档中任何“server/cloud”措辞，除非用户之后明确要求真实互联网云服务，否则都指这个本地服务器。

---

## 0. 不可妥协的产品规则

1. 这不是 PySide/PyQt 桌面 UI。必须构建一个在浏览器中打开的 **local web admin console**。
2. 后端：Python + FastAPI + SQLite。
3. 前端：React + Vite + TypeScript。
4. 服务器运行在用户电脑本地，并同时提供：
   - 浏览器管理后台 UI；
   - 手机 App API。
5. 第一版只做本地版。不要实现公网托管、公开词库分享、 marketplace 或多租户云端。
6. 架构必须为未来 cloud/sharing 预留空间，但现在不要实现。
7. 管理台初期必须能在 Windows 上使用，并且不能阻塞未来 Mac 支持。
8. 用户账户数据、密码、session、设备、学习进度、文本覆盖、同步日志都存储在这个本地服务器中。
9. 密码绝不能明文保存。必须保存加盐后的 password hash。
10. 一个账户最多允许 **3 台 active devices**。
11. 手机端每次成功连接服务器后，session 过期时间刷新为 **30 天**。
12. 手机端注册由管理台设置 `allow_mobile_registration` 控制。
13. 导入器必须支持多个 Excel 文件。
14. 每个 source sheet 可以复制进多个 mobile learning groups。
15. 同一个 mobile group 内不能包含重复 `card_key`。
16. 整个 library 内重复 `card_key` 是阻塞导入的错误，除非该重复来自同一个 source 被 import plan 复制到另一个 group。详见重复规则。
17. Import UI 必须精准，不要花哨。使用高级感 admin 设计、清晰表格、清晰校验，不要装饰性杂乱元素。
18. 安装/设置必须通过 robust Windows `.bat` 脚本自动化完成，并记录失败日志、说明失败原因。

---

## 1. 术语

全项目统一使用这些术语。

```text
Source Excel File:
  用户上传/选择的 Excel workbook。

Source Sheet:
  Source Excel File 内的一个 sheet。

Mobile Group:
  显示在手机 App 中的学习分组。
  一个 Mobile Group 可以包含一个或多个 Source Sheets。

Import Plan:
  保存 Source Sheets 到 Mobile Groups 的映射方案，包括 group 名称和顺序。

Library:
  最终构建出来并提供给手机端的词库内容。

Card:
  由 card_key 识别的一个词汇项。

User State:
  熟悉度、隐藏状态、图片索引、文本覆盖、删除/移除状态等。
```

重要澄清：“mobile group” 指的是 **手机 App 内的一个学习分组**，不是单独的 App。

---

## 2. 如何把本文档交给 Codex 使用

打开多个 Codex 窗口，每个窗口只分配一个模块：

```text
Implement only module Wxx from local_web_admin_server_codex_spec_detailed_v2.md.
Do not implement unrelated modules except minimal stubs/interfaces.
Follow all UI, security, and validation rules.
```

---

## 3. 功能模块索引

| 模块 | 名称 | 可并行开发？ | 链接 |
|---|---|---:|---|
| W00 | Monorepo 初始化与目录结构 | 是 | [Go](#W00) |
| W01 | Robust Windows Installer BAT 与启动脚本 | 是 | [Go](#W01) |
| W02 | FastAPI Server Core 与本地服务生命周期 | 是 | [Go](#W02) |
| W03 | SQLite Schema、Migrations 与 Data Access Layer | 是 | [Go](#W03) |
| W04 | Auth、Users、Password Hashing、Sessions、3 Devices | W03 后是 | [Go](#W04) |
| W05 | Web Admin 设计系统与 App Shell | 是 | [Go](#W05) |
| W06 | Excel 与资源上传/选择 | 是 | [Go](#W06) |
| W07 | Excel Parser 与固定列校验 | 是 | [Go](#W07) |
| W08 | Sheet 到 Mobile Group 的拖拽构建器 | W06/W07 后是 | [Go](#W08) |
| W09 | Import Plan 保存/加载/导出 JSON/导出 Excel | W08 后是 | [Go](#W09) |
| W10 | 重复 card_key 与校验报告 UI | W07/W08 后是 | [Go](#W10) |
| W11 | 媒体资源导入：Folder 与 ZIP | W06 后是 | [Go](#W11) |
| W12 | Library Build、Versioning、Manifest、Bundle | W07-W11 后是 | [Go](#W12) |
| W13 | Mobile API：Discovery、Auth、Library、Sync | W02-W04 后是 | [Go](#W13) |
| W14 | Sync Engine 与 Conflict Resolution | W03/W13 后是 | [Go](#W14) |
| W15 | User 与 Device Management UI | W04 后是 | [Go](#W15) |
| W16 | Server Dashboard、Logs、Health、Status | 是 | [Go](#W16) |
| W17 | 导出 Final Library Excel 与 Import Plan Excel | W12 后是 | [Go](#W17) |
| W18 | Backup、Restore 与 Local Data Directory | 是 | [Go](#W18) |
| W19 | Tests、Fixtures 与 Demo Data | 是 | [Go](#W19) |
| W20 | Security Rules 与 Local-Network Boundaries | 是 | [Go](#W20) |
| W21 | 未来 Cloud/Sharing 预留但不实现 | 是 | [Go](#W21) |
| W22 | 明确禁止功能 | 是 | [Go](#W22) |

---

<a id="W00"></a>
## W00 — Monorepo 初始化与目录结构

### 目标
创建可维护的 local web admin + server 项目。

### 必需结构

```text
local_web_admin_server/
  README.md
  install_local_web_env_robust.bat
  start_local_web_admin.bat
  backend/
    pyproject.toml or requirements.txt
    app/
      main.py
      config.py
      db/
      models/
      repositories/
      services/
      api/
      importers/
      sync/
      security/
      utils/
    tests/
  frontend/
    package.json
    vite.config.ts
    src/
      main.tsx
      app/
      components/
      features/
        dashboard/
        import/
        validation/
        users/
        devices/
        settings/
        logs/
      styles/
    tests/
  data/
    .gitkeep
  docs/
```

### 运行时目录
使用用户数据目录，不要使用随机工作目录。

推荐本地数据布局：

```text
%LOCALAPPDATA%/FrenchVocabLocalServer/
  server.sqlite
  libraries/
  import_plans/
  uploads/
  media/
  bundles/
  backups/
  logs/
```

### 验收标准
- 后端可以独立启动。
- 前端可以在 dev mode 下独立启动。
- production mode 可以由 FastAPI 提供构建后的前端文件。
- 数据目录可配置。

---

<a id="W01"></a>
## W01 — Robust Windows Installer BAT 与启动脚本

### 目标
提供一个用户可用管理员权限运行的 Windows `.bat` 文件，自动安装必要环境/工具，并兼容不同 Windows 11 配置。

### 需要安装/验证的工具

```text
Git
Python 3.12+
Node.js LTS
npm
Python virtual environment
Backend Python dependencies
Frontend npm dependencies
```

### Robustness 要求
脚本必须：

1. 自动提权，或明确要求 Administrator 权限。
2. 创建带时间戳的 log 文件。
3. 显示每个主要阶段。
4. 检查 Windows 版本和架构。
5. 下载前检查网络连接。
6. 优先使用 `winget`。
7. 如果 `winget` 不可用，尝试安装或修复 App Installer / winget。
8. 如果 `winget` 仍失败，尽可能使用官方 installer fallback。
9. 安装工具后刷新 PATH。
10. 安装后验证每个命令：
    - `git --version`
    - `python --version` 或 `py -3 --version`
    - `node --version`
    - `npm --version`
11. 只有必需工具验证通过后才继续。
12. 创建 backend venv。
13. 如果存在 backend requirements，安装它们。
14. 如果存在 frontend `package.json`，安装 frontend dependencies。
15. 输出清晰的成功或失败总结。
16. 失败时输出准确的失败阶段和 log 文件路径。

### 重要诚实规则
没有任何 installer 能保证在所有被公司策略锁定、代理限制、离线、权限受限的 Windows 环境中 100% 成功。脚本必须尝试多种方法，并清楚诊断失败原因，而不是静默失败。

### 必需脚本

```text
install_local_web_env_robust.bat
start_local_web_admin.bat
```

`start_local_web_admin.bat` 应该：

1. 启动 backend FastAPI server。
2. 根据模式提供 frontend 或打开 Vite dev server。
3. 打开浏览器进入 admin console。
4. 显示 local URL 与 LAN URL。

### 验收标准
- 在有网络的干净 Windows 11 上运行 installer 能安装工具。
- 如果缺少 `winget`，脚本会尝试 fallback。
- 如果下载失败，错误信息会说明哪个下载失败。
- 写入 logs。
- 脚本不会让用户猜测发生了什么。

---

<a id="W02"></a>
## W02 — FastAPI Server Core 与本地服务生命周期

### 目标
构建承载 admin UI 与 mobile APIs 的后端服务器。

### 必需行为
- FastAPI app 在可配置 host/port 上启动。
- 默认 host 应允许本机与同局域网手机访问，例如 `0.0.0.0`，并给出清晰警告。
- Admin UI 可在 root path 访问。
- API 放在 `/api` 下。
- Health endpoint：

```text
GET /api/health
```

Response：

```json
{
  "status": "ok",
  "server_name": "French Vocabulary Local Server",
  "version": "...",
  "library_version": "...",
  "time": "..."
}
```

### 本地发现
使用 mDNS/Zeroconf 广播本地服务：

```text
_french_vocab_server._tcp.local
```

如果 mDNS 失败，服务器仍必须可以通过手动输入 IP 使用。

### Frontend serving
Production mode：
- 由 FastAPI 提供构建后的 React files。

Dev mode：
- Vite 前端与 backend 分开运行。

### 验收标准
- 浏览器打开 admin UI。
- 手机在同一 Wi-Fi 下可调用 health endpoint。
- mDNS 尝试广播服务。
- 手动 IP 可用。

---

<a id="W03"></a>
## W03 — SQLite Schema、Migrations 与 Data Access Layer

### 目标
创建可靠的 SQLite schema，将 content library 与 user state 分离。

### 必需内容表

```text
libraries
source_excel_files
source_sheets
mobile_groups
mobile_group_sources
cards
noun_details
examples
media_assets
card_group_memberships
library_versions
import_plans
validation_runs
validation_issues
```

### 必需用户表

```text
users
user_passwords
user_sessions
devices
user_card_states
user_group_removals
user_element_visibility_states
user_image_states
user_text_overrides
sync_events
sync_logs
server_settings
```

### 重要 keys
- `card_key` 识别唯一 card。
- `mobile_group_id + card_key` 识别 group membership。
- `user_id + card_key` 识别共享的 card user state。
- `user_id + mobile_group_id + card_key` 识别 group removal。
- `user_id + card_key + field_key` 识别 text override。

### Content/user 分离
绝不要把 familiarity 或 user text overrides 存在 content tables 中。

### Migrations
使用 migration files 或受控 migration 机制。不要永远只依赖 `create_all`。

### 验收标准
- DB 可从空状态初始化。
- 现有 DB 可无数据丢失迁移。
- 基础 repository functions 可用。

---

<a id="W04"></a>
## W04 — Auth、Users、Password Hashing、Sessions、3 Devices

### 目标
实现安全的本地用户账户系统。

### Users
字段：

```text
id
username
display_name
created_at
updated_at
is_active
```

### Password storage
保存：

```text
password_hash
password_salt or encoded hash format
password_algorithm
created_at
updated_at
```

优先使用 Argon2id；如果不现实，则使用 bcrypt/PBKDF2。绝不能保存明文密码。

### Session rules
- 成功 login 会创建/刷新 session。
- 成功 server connection 会把 session 刷新到 now + 30 days。
- 过期 sessions 无效。
- Device record 跟踪 active status。

### Device limit
- 每个 user 最多 3 台 active devices。
- 如果新 login 会超过 3 台 active devices，拒绝 login。
- Devices 变为 inactive 的情况：
  - mobile logout；
  - admin force logout；
  - 30 天未连接。

### Mobile registration setting
`allow_mobile_registration` 控制手机端是否可以注册用户。

### Endpoints

```text
POST /api/auth/register
POST /api/auth/login
POST /api/auth/logout
POST /api/auth/refresh
GET  /api/auth/session
```

### 验收标准
- 保存的是 password hash，不是明文密码。
- 强制执行 3 active devices 上限。
- Force logout 会使 session 无效。
- 手机端注册遵守 setting。

---

<a id="W05"></a>
## W05 — Web Admin 设计系统与 App Shell

### 目标
构建精准、高级、不花哨的 Web admin interface。

### 视觉风格

```text
Deep navy admin shell
Warm white content surfaces
Champagne gold accent
Compact spacing
Clear tables/forms
No noisy decoration
```

### Color tokens

```text
Navy900      #071A2E
Navy800      #0B223A
Navy700      #102B47
Gold500      #C9A45C
Gold200      #E7D3A0
Surface      #FFF9EE
SurfaceAlt   #F7F2E8
TextDark     #102033
TextMuted    #667085
Error        #B42318
Warning      #B54708
Success      #027A48
BorderSubtle #E4E7EC
```

### Layout

```text
Top bar:
  product name
  server status
  LAN URL
  current library version

Left sidebar:
  Dashboard
  Import Library
  Import Plans
  Validation
  Users
  Devices
  Settings
  Logs

Main content:
  page-specific workspace
```

### UI 严格规则
- 不要 animated background。
- 不要 cartoon icons。
- 不要随机 gradients；必要时只允许细微 header/surface gradient。
- 不要 oversized cards 和大片空白。
- 表格必须可读且足够紧凑。
- 拖拽区域必须看起来像功能型工具，不要做得玩具化。

### 验收标准
- Admin UI 像严肃管理控制台。
- 导航清晰。
- Server status 可见。

---

<a id="W06"></a>
## W06 — Excel 与资源上传/选择

### 目标
允许用户提供多个 Excel 文件与媒体资源。

### Excel input
- 选择/上传多个 Excel 文件。
- 显示已选择 Excel 文件列表。
- 解析 workbook names 与 sheet names。
- 解析后显示 sheet row counts。

### Resource input
同时支持：

1. **Folder upload / drag folder**：浏览器支持时使用 directory upload。
2. **ZIP upload**：包含图片/音频。

为什么两者都要支持：
- 本地浏览器中 folder upload 更方便。
- ZIP upload 更适合未来 cloud 与某些浏览器/安全环境。

### Media matching
Excel cells 中保存 filenames。匹配基于这些 filenames，不要自动猜测。

### 验收标准
- 接受多个 Excel 文件。
- 接受 ZIP。
- 浏览器支持时接受 folder upload。
- 生成 missing media warnings。

---

<a id="W07"></a>
## W07 — Excel Parser 与固定列校验

### 目标
解析 Excel workbooks，并强制固定 schema。

### 必需 columns
每个相关 sheet 必须支持这些 columns：

```text
card_key
french_word
gender
zh_translation
en_translation
concept_explanation
example1_fr
example1_zh
example1_en
example2_fr
example2_zh
example2_en
image1
image2
image3
image4
word_audio
example1_audio
example2_audio
masc_singular
masc_plural
fem_singular
fem_plural
initial_familiarity
```

### Column rules
- Column names 固定。
- `card_key` 必填。
- `french_word` 必填。
- `gender` 必填，且必须是 `m`、`f` 或 `mf`。
- `initial_familiarity` 可选；如果存在，必须为 0-10。默认 0。
- Examples 可以为空。
- Images 可以为空。
- Audio 可以为空，但会生成 warning。
- Noun forms 使用 `0` 表示不存在的形式。

### Source metadata
每个 row/card record 必须包含：

```text
source_excel_file
source_sheet_name
source_row_number
```

### 验收标准
- Parser 返回 workbook/sheet/card structures。
- 无效 columns 产生 validation issues。
- 允许 empty examples。
- 允许 0 images。

---

<a id="W08"></a>
## W08 — Sheet 到 Mobile Group 的拖拽构建器

### 目标
构建核心 import UI，让用户把 source sheets 映射进 mobile learning groups。

### 必需布局

```text
Left side: Mobile Groups panel
  Group 1
  Group 2
  ... Group N

Right side: Source Sheets panel
  Excel file / Sheet name list
```

### Left group panel
每个 group card 显示：

```text
Group number
Editable group name
List of included source sheets
Card count estimate
Validation status
```

### Right sheet panel
每个 source sheet row 显示：

```text
Excel file name
Sheet name
Row/card count
Used in: group names or badge count
Validation status
```

### Drag behavior
- 从右侧 panel 拖动 sheet 到左侧 group。
- 拖动是把 sheet 复制进 group；不会从右侧移除。
- 同一个 source sheet 可以复制进多个 groups。
- 同一个 source sheet 不能重复加入同一个 group。
- 用户可以 reorder group 内的 sheets，但 sheet order 不影响学习顺序。
- Group 默认名称是顶部 sheet name。
- 用户可以自定义 group name。

### Add/remove groups
- 用户可以添加 Group N。
- 用户确认后可以删除 group。
- 用户可以从 group 中移除 sheet。

### Duplicate rule in group
同一个 mobile group 不能包含重复 `card_key`。

如果发现重复：

```text
Group: Daily Food
card_key: chat
Source 1: ExcelA.xlsx / Food / Row 12
Source 2: ExcelB.xlsx / Pets / Row 8
```

必须阻止 build，直到解决。

### 验收标准
- 拖拽可用。
- Sheet use badges 会更新。
- Group name 默认使用顶部 sheet，但可编辑。
- 同一 sheet 可进入多个 groups。
- 同一 group 不能包含重复 source sheet 或重复 card_key。

---

<a id="W09"></a>
## W09 — Import Plan 保存/加载/导出 JSON/导出 Excel

### 目标
持久化并导出 import plan mappings。

### Saved import plan 包含

```text
plan_id
plan_name
created_at
updated_at
source_excel_file references
mobile group list
mobile group custom names
mobile group order
source sheets included in each group
sheet order inside each group
```

### Features
- 保存当前 plan。
- 加载已保存 plan。
- 复制 plan。
- 删除 plan。
- 导出 plan 为 JSON。
- 导入 plan JSON。
- 导出 plan 为 Excel。

### Import plan Excel export
导出的 workbook 应包含 sheets：

```text
PlanSummary
MobileGroups
GroupSheets
SourceSheets
ValidationSummary
```

它用于记录 mapping，不是最终词库内容。

### 验收标准
- Plan 可以保存并恢复。
- JSON export/import 可用。
- Excel plan export 可用。

---

<a id="W10"></a>
## W10 — 重复 card_key 与校验报告 UI

### 目标
让 validation errors 精确且可操作。

### Validation issue types

```text
missing_required_column
invalid_gender
invalid_initial_familiarity
duplicate_card_key_global
duplicate_card_key_in_group
missing_image_warning
missing_audio_warning
empty_required_value
invalid_media_filename
```

### Duplicate global card_key rule
同一个 `card_key` 如果作为不同 source rows 出现在 library 中，是危险的。

- 如果重复来自 import plan 把完全相同的 source card 复制进多个 mobile groups，则允许。
- 如果重复来自两个不同 source rows，则是 error。

### Required issue fields

```text
severity: error/warning/info
issue_type
message
excel_file
sheet_name
row_number
card_key
field_name
suggested_fix
```

### UI
Validation page 应允许：
- 按 severity 过滤。
- 按 Excel file 过滤。
- 按 sheet 过滤。
- 按 card_key 搜索。
- 导出 validation report。

### 验收标准
- 重复 `card_key` 显示所有 locations。
- Missing audio 是 warning，不阻塞。
- Blocking errors 阻止 build。

---

<a id="W11"></a>
## W11 — 媒体资源导入：Folder 与 ZIP

### 目标
从资源中解析 image/audio filenames。

### Accepted media
Images：

```text
jpg, jpeg, png, webp
```

Audio：

```text
mp3, wav, m4a
```

### Matching
Excel cells 指定 filenames：

```text
image1 = chat_1.jpg
word_audio = chat.mp3
example1_audio = chat_ex1.mp3
```

先使用 exact filename match。如果存在 subfolders，则保存 relative path。不要根据 `french_word` 猜测。

### Warnings
- Excel 引用的 image 缺失：warning。
- Excel 引用的 audio 缺失：warning。
- 未被引用的多余 media：info。

### Import result
把 media 复制进 server data directory：

```text
media/images/
media/audio/
```

或者复制进 library versioned folder。

### 验收标准
- Folder 与 ZIP resources 都可用。
- Missing media issues 包含 source row。
- Media 以稳定路径保存。

---

<a id="W12"></a>
## W12 — Library Build、Versioning、Manifest、Bundle

### 目标
从 parsed Excel + import plan + media 构建最终 library content。

### Build process

```text
1. Parse Excel files
2. Parse resources
3. Apply import plan
4. Validate duplicates and required fields
5. Build content database
6. Copy media assets
7. Create manifest
8. Create library bundle zip
9. Update active library version
```

### Library version
使用 timestamp 和 hash 生成 version ID，例如：

```text
2026-05-11T153012Z_ab12cd
```

### Manifest

```json
{
  "library_id": "...",
  "library_name": "...",
  "version": "...",
  "created_at": "...",
  "group_count": 10,
  "card_count": 1200,
  "asset_count": 3000,
  "bundle_sha256": "..."
}
```

### Content rules
- 每个 mobile group 包含到 card_key 的 memberships。
- 同一个 card_key 可以出现在多个 groups 中。
- User progress 不包含在 content bundle 中。

### 验收标准
- 生成 library bundle。
- 生成 manifest。
- Build 后 active version 改变。
- 手机端可下载 bundle。

---

<a id="W13"></a>
## W13 — Mobile API：Discovery、Auth、Library、Sync

### 目标
暴露给 Flutter App 使用的 APIs。

### Endpoints

```text
GET  /api/health
GET  /api/server/info
POST /api/auth/register
POST /api/auth/login
POST /api/auth/logout
POST /api/auth/refresh
GET  /api/auth/session
GET  /api/library/version
GET  /api/library/manifest
GET  /api/library/bundle
POST /api/sync/push
GET  /api/sync/pull
POST /api/sync/full
```

### Auth
除 health/server info 外，所有 library download 和 sync endpoints 都需要 valid token。

### Library bundle
返回当前 active bundle。Headers 中包含 version 与 checksum。

### 验收标准
- 手机端可以 login。
- 手机端可以下载 library。
- 手机端可以 push/pull sync changes。
- 过期 sessions 被拒绝。

---

<a id="W14"></a>
## W14 — Sync Engine 与 Conflict Resolution

### 目标
存储并解决来自 mobile devices 的 user-state sync。

### User states synced

```text
user_card_states
user_group_removals
user_element_visibility_states
user_image_states
user_text_overrides
```

### Conflict resolution
最新的 `updated_at` 胜出。

### Device/session validation
- Sync 需要 valid active session。
- Sync 会刷新 session expiry。
- Device `last_seen` 更新。

### Data validation
- `card_key` 必须存在于 library，或是 archived-known。
- `familiarity` 必须为 0-10。
- `field_key` 必须属于 allowed 列表。
- `element_key` 必须属于 allowed 列表。

### 验收标准
- Push 更新 server tables。
- Pull 返回 since timestamp 之后的 server changes。
- 最新 timestamp 胜出。
- Invalid token 被拒绝。

---

<a id="W15"></a>
## W15 — User 与 Device Management UI

### 目标
从 admin console 管理本地 accounts 与 active devices。

### User features
- 创建 user。
- 编辑 display name。
- 重置 password。
- Activate/deactivate user。
- 查看 sync summary。

### Mobile registration setting
Admin Settings：

```text
Allow mobile registration: ON/OFF
```

### Device features
按 user 显示：

```text
Device name
Platform
Device ID short fingerprint
Last seen
Session expires at
Status active/inactive
Force Logout button
```

### 3-device rule UI
显示：

```text
Active devices: 2 / 3
```

### 验收标准
- 可以创建 user。
- 可以重置 password。
- 可以 force logout device。
- 可以切换 mobile registration。

---

<a id="W16"></a>
## W16 — Server Dashboard、Logs、Health、Status

### 目标
让用户清楚看到本地 server state。

### Dashboard fields

```text
Server running status
Local URL
LAN URL
mDNS status
Current library version
Last build time
Group count
Card count
Media count
Users count
Active devices count
Last sync time
Recent validation issues
```

### Logs
- 在 admin UI 中显示 recent logs。
- 同时把 logs 写入文件。
- Installer logs 单独保存。

### 验收标准
- 用户可以看到 server URL。
- 用户可以看到 last sync/build status。
- Logs 可以解释 failures。

---

<a id="W17"></a>
## W17 — 导出 Final Library Excel 与 Import Plan Excel

### 目标
支持用户要求的 Excel exports。

### A. Export Import Plan Excel
描述 source sheets 如何被映射。

Sheets：

```text
PlanSummary
MobileGroups
GroupSheets
SourceSheets
ValidationSummary
```

### B. Export Final Library Excel
导出最终构建后的 vocabulary content。

规则：
- 每个 mobile group 变成一个 Excel sheet。
- Sheet columns 与固定输入 schema 一致。
- 在末尾添加 source metadata columns：

```text
source_excel_file
source_sheet_name
source_row_number
```

如果同一个 card 出现在多个 mobile groups，它会出现在每个导出的 group sheet 中。

### 第一版不需要
不要实现 user learning progress export，除非之后用户要求。

### 验收标准
- Plan Excel export 可用。
- Final library Excel export 可用。
- Exports 可读且有说明。

---

<a id="W18"></a>
## W18 — Backup、Restore 与 Local Data Directory

### 目标
保护用户数据。

### Backup contents

```text
server.sqlite
import_plans
libraries
media
bundles
settings
```

### Features
- 创建 backup zip。
- 经确认后 restore backup zip。
- 显示 data directory path。

### 验收标准
- Backup 创建成功。
- Restore 在测试环境中可用。
- User state 被保留。

---

<a id="W19"></a>
## W19 — Tests、Fixtures 与 Demo Data

### 目标
提供足够的 tests 与 demo data 便于开发。

### Demo data
创建 sample Excel files 与 sample media references：

- 至少 2 个 Excel files；
- 每个 file 至少 2 个 sheets；
- 包含 m/f/mf genders；
- 包含 missing audio warning case；
- 包含 missing image warning case；
- 包含 duplicate card_key error case；
- 包含 same sheet copied into two groups case。

### Test coverage
- Excel parser。
- Validation。
- Drag plan model。
- Library build。
- Auth/session。
- Device limit。
- Sync latest-wins。

### 验收标准
- Tests 可在本地运行。
- 修复故意制造的 duplicate 后，demo import plan 可以 build 成功。

---

<a id="W20"></a>
## W20 — Security Rules 与 Local-Network Boundaries

### 目标
保证本地服务器安全，避免危险默认设置。

### Rules
- Passwords 必须 hash。
- Tokens 随机生成；可行时在 server-side 只保存 hashed token。
- 如果 admin UI 暴露到 localhost 以外，应要求 admin login。
- LAN access 对 mobile APIs 是必要的。
- 清晰显示 LAN URL。
- 第一版不要暴露到 public internet。
- 不要实现 public sharing。

### CORS
允许 mobile app 与 local frontend。尽量不要在 production 使用 unrestricted CORS。

### 验收标准
- 没有 plaintext password。
- 过期 tokens 无效。
- 没有 public cloud features。

---

<a id="W21"></a>
## W21 — 未来 Cloud / Sharing 预留但不实现

### 目标
为未来 cloud vocabulary uploads 与 sharing 预留架构，但现在不构建。

### Reserve by design
- API 保持 clean。
- User IDs 明确。
- Library IDs 明确。
- Import plans 可导出。
- Media storage paths 抽象化。
- Sync 与 local-only implementation 解耦。

### 现在不要实现
- Public vocabulary upload website。
- 与他人分享 library。
- Marketplace。
- Public user profiles。
- Internet cloud storage。
- Payment/subscription。

---

<a id="W22"></a>
## W22 — 明确禁止功能

除非用户之后明确要求，否则不要实现：

```text
No PySide/PyQt desktop UI.
No public internet cloud service in first version.
No vocabulary sharing in first version.
No public marketplace.
No TTS generation.
No mobile card template system.
No editing images/audio from mobile.
No ignoring duplicate card_key errors.
No storing passwords plaintext.
No hiding installer failures.
No flashy admin UI.
```

---

## 4. 最终 Web/Admin 验收清单

local web admin + server 满足以下条件才算合格：

- Installer script 安装/验证 Git、Python、Node、backend deps、frontend deps。
- Server 本地启动，并打开浏览器 admin UI。
- 手机端可从同一 Wi-Fi 访问 server。
- Admin 可上传/选择多个 Excel 文件。
- Admin 可上传 folder/ZIP media resources。
- Parser 校验固定 columns。
- 右侧 sheet list 与左侧 mobile group drag UI 可用。
- 一个 sheet 可以复制进多个 groups。
- Duplicate card_key 报告准确的 Excel/sheet/row。
- Import plan 可 save/load/export JSON/export Excel。
- Final library Excel 可导出。
- Library bundle 可 build，手机端可下载。
- Users/passwords/sessions/devices 可用。
- 强制执行 3-device limit。
- Sync latest-wins 可用。
- Future cloud/sharing 已预留但未实现。

---

# 7. Web 管理台页面级蓝图

## 7.1 全局布局

```text
左侧导航栏：Dashboard / Import Library / Validation / Build / Users / Devices / Backups / Settings
顶部状态栏：Server running, LAN IP, Port, Library version, Last build time
主内容区：根据页面显示
```

颜色：

```text
Sidebar: Deep Navy
Active nav: Navy Surface Soft + Champagne Gold left border
Content background: Warm Ivory / very light gray
Cards: White / Ivory with subtle shadow
Error: muted red
Warning: muted amber
Success: muted green
```

不要把管理台做成黑色酷炫 dashboard。它是高效工具。

## 7.2 Dashboard

显示：

```text
Server status
LAN IP and port
Current library version
Group count
Card count
Asset count
Last build time
Last phone sync
Active users/devices
```

提供快捷按钮：

```text
Import Library
Build Library
Open API Docs
Export Backup
```

## 7.3 Import Library 页面

页面分三段：

```text
A. Upload/Select files
B. Drag sheets into mobile groups
C. Validate and build
```

### A. Upload/Select

支持：

```text
Upload Excel files
Upload resource folder
Upload resource zip
Clear uploads
Re-scan files
```

### B. Drag sheets

必须是左右结构：

```text
左侧：手机端分组列表
右侧：Sheet list
```

左侧每个分组卡片：

```text
Group name input
Sheet chips/list inside group
Card count summary
Duplicate warning badge
Drag handle for group order
Delete group button
```

右侧 sheet item：

```text
Excel file name
Sheet name
Card count
Used in: xxx, yyy
Usage count badge
Validation status badge
```

### C. Validate/Build

按钮：

```text
Validate Plan
Build Library
Save Plan
Export Plan JSON
Export Plan Excel
Export Final Library Excel
```

Build Library 只有在 critical errors 为 0 时可用。

## 7.4 Validation 页面

分为：

```text
Critical Errors
Warnings
Resource Issues
Summary
```

每个错误行：

```text
Severity
Message
Excel file
Sheet
Row
Column
card_key
Action hint
```

点击错误可高亮对应 sheet/source row 信息。

## 7.5 Users 页面

功能：

```text
Create user
Reset password
Disable/enable user
View user detail
Toggle Allow Mobile Registration
```

不要在页面上显示明文密码。创建/重置时只显示一次临时密码或让管理员输入新密码。

## 7.6 Devices 页面

显示：

```text
User
Device name
Platform
Device ID shortened
Last seen
Session expires
Status active/inactive/logged out
Force logout
```

顶部显示：

```text
Active devices limit: 3 per account
```

## 7.7 Settings 页面

设置：

```text
Server port
mDNS enabled
Allow mobile registration
Default build after import
Backup location
Download policy placeholder for future cloud
```

端口改动后提示需要重启 server。

---

# 8. API 合约详细建议

## 8.1 Auth

### Login

```text
POST /api/mobile/auth/login
```

Request：

```json
{
  "username": "wokian",
  "password": "***",
  "device_id": "stable-device-id",
  "device_name": "Wokian iPhone",
  "platform": "ios"
}
```

Response：

```json
{
  "user_id": "uuid",
  "session_token": "token",
  "expires_at": "2026-06-10T12:00:00Z",
  "active_device_count": 1,
  "active_device_limit": 3
}
```

Errors：

```text
401 invalid username/password
403 device limit exceeded
403 mobile registration disabled
```

## 8.2 Library manifest

```text
GET /api/mobile/library/manifest
Authorization: Bearer session_token
```

Response：

```json
{
  "library_id": "default",
  "library_version": "2026-05-11T120000Z_abcd",
  "group_count": 8,
  "card_count": 1200,
  "bundle_size_bytes": 12345678,
  "bundle_url": "/api/mobile/library/bundle"
}
```

## 8.3 Sync push

```json
{
  "device_id": "...",
  "last_sync_at": "...",
  "changes": {
    "user_card_state": [],
    "user_element_visibility": [],
    "user_image_state": [],
    "user_text_overrides": [],
    "user_deleted_cards": [],
    "user_group_removed_cards": []
  }
}
```

Server 使用最新 `updated_at` 规则，并返回 accepted/rejected counts。

## 8.4 Sync pull

```text
GET /api/mobile/sync/pull?since=2026-05-01T00:00:00Z
```

Response 使用同样的 grouped format。

---

# 9. 导入校验细节表

| 情况 | 等级 | 是否阻止构建 | UI 提示 |
|---|---|---|---|
| 缺少固定列 | Error | 是 | 显示文件、sheet、缺失列 |
| gender 不是 m/f/mf | Error | 是 | 显示 row + 当前值 |
| initial_familiarity 不在 0-10 | Error | 是 | 显示 row + 当前值 |
| 不同 source row 重复 card_key | Error | 是 | 显示所有来源位置 |
| 同一手机端分组内重复 card_key | Error | 是 | 显示分组 + 来源 sheet/row |
| 图片文件缺失 | Warning | 否 | 显示文件名和引用 row |
| 音频文件缺失 | Warning | 否 | 显示文件名和引用 row |
| 例句为空 | Info | 否 | 可以折叠显示 |
| 没有图片 | Info | 否 | 手机端显示占位图 |
| 词形为 0 | Info | 否 | 正常 |

---

# 10. BAT 安装器错误提示要求

安装器必须把失败说清楚。例如：

```text
[FAILED]
Failed step: Python install failed.
Log file: C:\...\logs\install_env_....log
Common causes:
- No internet connection
- winget missing
- Chocolatey blocked by antivirus
- PowerShell execution policy restricted
- Need Windows restart for PATH refresh
```

不要只显示 “安装失败”。

## 不可能保证成功的环境

如果出现以下环境，脚本只能提示，不可能 100% 自动修复：

```text
无网络
公司/学校策略禁止安装软件
管理员权限被禁用
杀毒软件拦截所有脚本
PowerShell 被禁用
Windows Store/winget/chocolatey 全部不可用
```

但脚本必须尽最大可能 fallback，并保留日志。

---

# 11. Codex 并行开发交接规则

每个 Codex 窗口必须：

```text
1. 只做指定 W 模块。
2. 如果需要别的模块，先写 interface/mock。
3. 不擅自修改固定 Excel 列名。
4. 不擅自改变 card_key 唯一规则。
5. 不擅自把第一版改成互联网云端。
6. 不擅自做公开分享词库。
7. 完成后列出改动文件和测试方法。
```

示例：

```text
请只实现 W09 拖拽式导入方案 UI。使用 mock API，不要实现 Excel parser 和 build engine。
```

---

# 12. 最终验收流程

完成后必须能演示：

```text
1. 运行 install_local_web_env_robust.bat
2. 运行 start_local_web_admin.bat
3. 浏览器打开管理台
4. 上传两个 Excel 文件和资源 zip/文件夹
5. 看到右侧 sheet 列表
6. 创建左侧手机端分组
7. 把同一个 sheet 拖进两个分组
8. 保存导入方案
9. 导出 JSON
10. 导出导入方案 Excel
11. 校验发现重复 card_key 并显示来源行
12. 修复后 build library
13. 手机 API manifest 返回新 library_version
14. 创建用户
15. 手机登录
16. 第 4 台设备登录失败
17. 强制 logout 设备
18. 手机同步熟悉度和文字覆盖
19. 导出最终词库 Excel
20. 备份本地数据
```
