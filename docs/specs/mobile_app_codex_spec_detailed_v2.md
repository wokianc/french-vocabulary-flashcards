# 法语词汇 Flashcard Mobile App — Codex 详细工程规格 v2（中文版）

> 目标读者：负责构建 Flutter mobile app 的 Codex 或其他编程 Agent。
> 项目：法语名词词汇 flashcard 学习 App，通过 Local Web Admin Server 实现本地/在线同步。
> 主要平台：优先 iPhone，兼容 Android。
> 最低 iOS deployment target：**iOS 18.0**。
> Build policy：使用当前 Flutter stable；不要要求 iOS 26-only APIs。

---

## 0. 不可妥协的产品规则

这些规则覆盖任何旧需求文本，或 Codex 可能自行推断出的默认行为。

1. **Mobile framework:** Flutter。
2. **Primary device:** iPhone portrait mode。Android 必须可用，但 iPhone 布局质量优先。
3. **Minimum iOS:** iOS 18.0。
4. **当前学习语言:** French。
5. **当前卡片类型:** 只做 French nouns。
6. **当前辅助语言:** 中文和英文。
7. **架构必须预留未来扩展**，支持更多 card types 与更多 languages，但现在不要实现其他 card types。
8. **不要 template system。** 不要构建 custom card templates、custom element sizing 或 10 个 saved display templates。
9. **手机 App 内不要做 card group switching。** Group membership 来自 Local Web Admin import plan。
10. **不要 TTS。** Audio 只来自用户提供的 audio files。缺失时禁用 audio button。
11. **First Page 与 Second Page 之间不要 page indicator dots。**
12. **点击 familiarity 10 不要确认弹窗。** 立即变为 mastered。
13. **不要装饰性 gimmicks。** UI 必须冷静、紧凑、高级、专注学习。不要 neon、confetti、mascots、random gradients、cartoon decorations、animated backgrounds、thick borders 或 excessive shadows。
14. **Card element spacing 必须紧凑但可读。** 不要在卡片 sections 之间制造大空白。
15. **手绘 UI rectangles 只是布局参考。** 不要给每个元素都画可见边框。
16. **Learning state 属于用户账户，不属于 content library。** Content 与 user progress 必须分离。
17. **同一张 card 可以出现在多个 groups。** 其核心 user state 由 `user_id + card_key` 共享。
18. **同一张 card 在多个 groups 中共享：** familiarity、mastered state、hidden/revealed element state、image current index、user text overrides。
19. **Remove-from-group state 是 group-specific。** Global delete state 是 card-specific。
20. **所有 sync conflicts 使用最新 `updated_at` 胜出。**
21. **一个账户最多 3 台 active devices。** 超过时 login 失败，直到其他设备 logout 或过期。
22. **Session validity:** 成功 server connection 会刷新 30-day session。如果设备 30 天未连接 server，则锁定访问并要求重新 login。

---

## 1. 如何把本文档交给 Codex 使用

打开多个 Codex 窗口，每个窗口分配一个模块。下面每个模块都尽量独立，适合并行开发。分配模块时包含：

```text
Implement only module Mxx from mobile_app_codex_spec_detailed_v2.md.
Do not implement unrelated modules unless needed for interface stubs.
Follow the UI/design constraints exactly.
```

每个模块包含：

- **目标** — 要构建什么。
- **输入 / 依赖** — 需要其他模块提供什么。
- **实现细节** — 精确行为。
- **验收标准** — 如何验证完成。
- **不要做** — 避免常见错误。

---

## 2. 功能模块索引

| 模块 | 名称 | 可并行开发？ | 链接 |
|---|---|---:|---|
| M00 | Project Setup、目录结构、Packages | 是 | [Go](#M00) |
| M01 | Domain Models 与 Data Contracts | 是 | [Go](#M01) |
| M02 | Local SQLite Database 与 Repositories | M01 stubs 后是 | [Go](#M02) |
| M03 | Server Discovery、Login、Sessions、Device Limit | 是 | [Go](#M03) |
| M04 | Library Download、Versioning 与 Import | M01 后是 | [Go](#M04) |
| M05 | User State Sync Engine | M01/M02 后是 | [Go](#M05) |
| M06 | App Shell、Navigation、Routing、Global State | 是 | [Go](#M06) |
| M07 | Visual Design System 与 Reusable Components | 是 | [Go](#M07) |
| M08 | Group List / Home Dashboard | M01/M02 后是 | [Go](#M08) |
| M09 | Learning Queue Engine | M01/M02 后是 | [Go](#M09) |
| M10 | Flashcard Screen Layout — First Page 与 Second Page | M07 后是 | [Go](#M10) |
| M11 | Flashcard Interactions 与 Gesture Conflict Rules | M10 后是 | [Go](#M11) |
| M12 | Familiarity Buttons 与 Card Transition Animation | M09/M10 后是 | [Go](#M12) |
| M13 | Previous Card Recovery Gesture | M12 后是 | [Go](#M13) |
| M14 | Audio Playback 与 Disabled Audio States | 是 | [Go](#M14) |
| M15 | Image Display、Image Cache、Hidden Image State | 是 | [Go](#M15) |
| M16 | Mastered Cards Screen | M01/M02 后是 | [Go](#M16) |
| M17 | Deleted 与 Removed Cards Recovery | M01/M02 后是 | [Go](#M17) |
| M18 | Global Search | M01/M02 后是 | [Go](#M18) |
| M19 | Card Edit Screen 与 Restore Defaults | M01/M02 后是 | [Go](#M19) |
| M20 | Settings：Translation、Haptics、Download、Server | 是 | [Go](#M20) |
| M21 | Offline Mode、Session Expiry Lock、Local Data Protection | M03 后是 | [Go](#M21) |
| M22 | Tests、Mock Data 与 QA Fixtures | 是 | [Go](#M22) |
| M23 | Performance、Accessibility 与 Polish Rules | 是 | [Go](#M23) |
| M24 | 明确取消 / 禁止功能 | 是 | [Go](#M24) |

---

<a id="M00"></a>
## M00 — Project Setup、目录结构、Packages

### 目标
创建清晰的 Flutter project structure，能够支持 feature-based development、offline data、server sync，以及未来 card-type 扩展。

### 必需 project structure

```text
mobile_app/
  pubspec.yaml
  lib/
    main.dart
    app/
      app.dart
      router.dart
      app_state.dart
    core/
      constants/
      design/
      errors/
      network/
      storage/
      utils/
    features/
      auth/
      server_connection/
      library_import/
      sync/
      groups/
      learning/
      flashcard/
      mastered/
      deleted_cards/
      search/
      card_edit/
      settings/
    data/
      db/
      models/
      repositories/
      api/
    test_data/
  test/
  integration_test/
```

### Package guidance
使用稳定 Flutter packages，不要把 App 锁到冷门或实验性 framework。

推荐类别：

- State management：Riverpod 或 Bloc。优先只选一个；不要随机混用 patterns。
- Local DB：通过受维护的 Flutter package 使用 SQLite。
- Secure storage：保存 session token 与 device ID。
- HTTP：Dio 或其他稳定 HTTP client。
- Local network discovery：mDNS / Bonjour-compatible package。
- Audio：稳定 audio playback plugin。
- File paths：path_provider。
- Connectivity：connectivity plugin。
- Haptics：Flutter platform services 或 haptics plugin。

### 验收标准
- App 可在 iOS simulator 与 Android emulator 启动。
- Project 具有清晰 feature folders。
- 不把 feature code 直接放进 `main.dart`。
- Global design tokens 集中管理。
- 有 mock-data mode，可以无 server 运行。

### 不要做
- 不要直接在 `main.dart` 里构建 UI。
- 不要在整个 App 到处 hard-code API URLs。
- 不要把 tokens 明文存进 SharedPreferences。
- 不要使用多个互不相关的 state management approaches。

---

<a id="M01"></a>
## M01 — Domain Models 与 Data Contracts

### 目标
精确、一致地定义手机端所有 models，并与 Local Web Admin Server 对齐。

### Core content models

```text
Library
  id: string
  version: string
  name: string
  created_at: datetime
  updated_at: datetime

VocabularyGroup
  id: string
  library_id: string
  name: string
  sort_order: int

Card
  card_key: string
  library_id: string
  word_type: string       // currently only "noun"
  french_word: string
  zh_translation: string?
  en_translation: string?
  concept_explanation: string?
  initial_familiarity: int // 0-10, usually 0
  archived: bool

NounDetails
  card_key: string
  gender: string          // "m", "f", "mf"
  masc_singular: string   // "0" means absent
  masc_plural: string
  fem_singular: string
  fem_plural: string

Example
  id: string
  card_key: string
  example_index: int      // 1 or 2
  fr: string?
  zh: string?
  en: string?
  audio_asset_id: string?

MediaAsset
  id: string
  card_key: string
  type: string            // image, word_audio, example_audio
  index: int?             // image index 1-4, example index 1-2
  local_path: string
  remote_path: string?
  sha256: string?

CardGroupMembership
  group_id: string
  card_key: string
```

### User state models
所有 user state 都必须与 content 分离。除 group-specific removal 外，都必须由 `user_id` 与 `card_key` 作为 key。

```text
UserCardState
  user_id: string
  card_key: string
  familiarity: int        // 0-10
  is_mastered: bool       // true when familiarity == 10
  is_deleted_global: bool
  last_studied_at: datetime?
  updated_at: datetime
  sync_status: pending/synced/conflict

UserGroupRemoval
  user_id: string
  group_id: string
  card_key: string
  is_removed: bool
  updated_at: datetime

UserElementVisibilityState
  user_id: string
  card_key: string
  element_key: string
  is_visible: bool
  updated_at: datetime

UserImageState
  user_id: string
  card_key: string
  current_image_index: int
  updated_at: datetime

UserTextOverride
  user_id: string
  card_key: string
  field_key: string
  override_text: string?
  updated_at: datetime
```

### Element keys
使用固定 strings。不要随意发明新名称。

```text
translation_block
concept_explanation
image_block
example1_fr
example1_zh
example1_en
example2_fr
example2_zh
example2_en
```

### Editable field keys

```text
french_word
zh_translation
en_translation
concept_explanation
example1_fr
example1_zh
example1_en
example2_fr
example2_zh
example2_en
masc_singular
masc_plural
fem_singular
fem_plural
```

### Gender values

```text
m  = masculine, use soft blue card background
f  = feminine, use soft pink card background
mf = masculine + feminine, use left-blue/right-pink subtle split/gradient
```

### 验收标准
- Models 可以 parse server JSON。
- Models 可以 serialize user state 用于 sync。
- 未知 `word_type` 不会让 App 崩溃；显示 unsupported-card placeholder。
- `gender` 只接受 `m`、`f`、`mf`；无效值被拒绝或显示为 validation errors。

### 不要做
- 不要把 familiarity 放在 `Card` content model 上。
- 不要让 visibility state 变成 group-specific。
- 不要创建 display template model。

---

<a id="M02"></a>
## M02 — Local SQLite Database 与 Repositories

### 目标
离线存储 content 与 user state。下载 content 后，除非 session 已过期，否则 App 必须能无服务器连接运行。

### 必需 local tables

```text
libraries
vocabulary_groups
cards
noun_details
examples
media_assets
card_group_memberships
user_card_states
user_group_removals
user_element_visibility_states
user_image_states
user_text_overrides
sync_queue
server_sessions
app_settings
```

### Key rules
- Content tables 由 library import 更新。
- User state tables 由学习、编辑、删除动作和 sync 更新。
- 如果 `card_key` 不变，user state 必须在 library updates 后保留。
- 如果 server update 移除某个 `card_key`，把 content 标记为 archived；不要立即删除 user state。
- `card_key` 在一个 library 内全局唯一。
- 一张 card 可以属于多个 groups，因为同一个 source sheet 可以复制进多个 import groups。

### Repositories
创建 repository classes，不要在 UI 中直接调用 DB。

```text
LibraryRepository
GroupRepository
CardRepository
LearningStateRepository
VisibilityRepository
ImageStateRepository
TextOverrideRepository
SyncQueueRepository
SettingsRepository
```

### Progress calculation
对每个 group：

```text
visible_group_cards = group cards excluding:
  - user_card_state.is_deleted_global == true
  - user_group_removal.is_removed == true for this group

progress_percent = sum(familiarity for visible_group_cards) / (count(visible_group_cards) * 10) * 100
```

显示一位小数：

```text
0.0%
37.5%
100.0%
```

如果 group 没有 visible cards，显示 `0.0%` 和 disabled/empty state。

### 验收标准
- App 可以把 mock library bundle 导入 SQLite。
- 同一 `card_key` 下，library re-import 后 user state 保留。
- Progress 排除 globally deleted cards 与 group-removed cards。
- 同一张 card 出现在两个 groups 时共享 familiarity。

### 不要做
- 不要从 content table 计算 progress。
- 不要在 library update 时永久删除 user state。
- 对任何需要重启后保留的状态，不要只用 in-memory-only state。

---

<a id="M03"></a>
## M03 — Server Discovery、Login、Sessions、Device Limit

### 目标
在同一 Wi-Fi/网络下自动连接 Local Web Admin Server，完成用户认证，强制 session expiration，并处理最多 3 设备规则。

### Discovery behavior
App launch 时：

1. 尝试通过 mDNS / Bonjour 发现 local server service name。
2. 如果找到，连接到发现的 host 与 port。
3. 如果未找到，使用 last known server URL（如果有）。
4. 如果二者都失败，App 进入 offline mode。
5. Discovery 运行时绝不能阻塞 UI。

### Manual fallback
Settings 必须允许手动输入 server URL：

```text
http://192.168.x.x:port
```

这是给阻止 mDNS 的路由器使用的 fallback。

### Login behavior
- 用户使用 username 与 password 登录。
- 只有 server setting `allow_mobile_registration` 为 true 时，手机端才允许注册。
- 安全保存 session token。
- 安全保存 device ID，并跨 App 重启持久化。
- 每次成功 server connection 都把 session expiry 刷新到当前时间 + 30 days。
- 如果 30 天未连接 server，锁定本地学习内容并要求重新 login。

### Device limit
- 一个账户最多 3 台 active devices。
- 如果 login 会创建第 4 台 active device，server 拒绝 login。
- App 必须显示清晰错误：

```text
This account already has 3 active devices. Log out from another device or remove one in the server admin console.
```

### Status UI text
使用短且不打扰的状态文字：

```text
Connected · Synced
Server offline · Local mode
12 changes waiting to sync
Session expired · Login required
```

### 验收标准
- mDNS 可用时 App 能发现 server。
- App 可使用 manual URL fallback。
- Login 安全保存 token。
- 30 天无连接后 session expiry 锁定 learning content。
- Max-device error 显示清晰。

### 不要做
- 不要把 QR code 作为主要连接方式。
- 不要在手机上保存明文密码。
- session 过期前，不要阻止 offline study。

---

<a id="M04"></a>
## M04 — Library Download、Versioning 与 Import

### 目标
从 Local Web Admin Server 下载 vocabulary libraries，并导入本地 SQLite + local asset storage。

### Server content bundle format
Server 应提供可下载 bundle，例如：

```text
library_bundle.zip
  manifest.json
  content.sqlite or content.json
  assets/
    images/
    audio/
```

手机端必须支持约定的 server format。优先使用 SQLite content bundle，以保证速度和一致性。

### Versioning rules
- App 保存 current library version。
- 连接 server 时调用 library version endpoint。
- 如果 server version 更新，根据 user setting：
  - auto-download；或
  - ask before update。
- 如果未来 cloud download 使用非 Wi-Fi，下载大型 library/media 前显示确认。

### Import merge rules
- `card_key` 相同：更新 default content，保留 user state。
- 新 `card_key`：插入新 card，使用 `initial_familiarity`，通常为 0。
- 缺失 `card_key`：标记为 archived，不要立即删除 user state。

### Asset rules
- Images 与 audio 下载后存储在本地。
- Missing audio 导致 audio button disabled。
- Missing images 显示 image placeholder。

### 验收标准
- App 可以下载并导入 library。
- Library update 保留 familiarity 与 text overrides。
- 下载后 App 可 offline 运行。
- 非 Wi-Fi 大型下载场景显示确认。

### 不要做
- 不要不必要地重新下载 unchanged media。
- 不要在导入 updated default content 时覆盖 user text overrides。

---

<a id="M05"></a>
## M05 — User State Sync Engine

### 目标
同步 mobile 与 Local Web Admin Server 之间所有 user-specific states。

### States to sync

```text
UserCardState:
  familiarity
  is_mastered
  is_deleted_global
  last_studied_at

UserGroupRemoval:
  per-group removed state

UserElementVisibilityState:
  visible/hidden states for elements

UserImageState:
  current_image_index

UserTextOverride:
  edited text fields
```

### Sync timing
- App launch 时，如果 server available。
- 成功 login 后。
- 退出 group learning session 时。
- 进入 Settings sync section 且用户点击 manual sync 时。
- Server connected 时周期性同步，但不要打断学习。

### Offline behavior
- 如果 server offline，本地保存并标记 pending sync。
- 显示不打扰的 status 与 pending changes 数量。
- App 重启后不能丢失 pending changes。

### Conflict rule
最新 `updated_at` 胜出。

### Important save timing
对 hidden/revealed elements 与 image current index：

- UI memory 中立即变化。
- 只有当用户点击 familiarity button 时才持久化。
- 如果用户未评分就退出，这些 UI changes 丢弃。

对 text editing、deleted cards、removed-from-group actions：

- 立即持久化并加入 sync queue。

### 验收标准
- Pending changes 在 App 重启后保留。
- 模拟冲突时 sync latest-wins 可用。
- 退出 group 触发 sync attempt。
- Text overrides 与 `user_id` 同步。

### 不要做
- 不要把 content library data 当作 user progress 同步。
- 不要用 max 或 min 合并 familiarity。必须使用最新 timestamp。
- 不要每次 tap 都保存 hidden/image state，除非之后修改此规则。

---

<a id="M06"></a>
## M06 — App Shell、Navigation、Routing、Global State

### 目标
创建稳定的 App navigation system 与 global UI shell。

### Screens

```text
Splash / Startup Check
Login / Register
Home / Group List
Learning Screen
Mastered Cards
Deleted / Removed Cards
Global Search
Card Edit
Settings
Server Connection Detail
```

### Startup flow

```text
App launches
  -> initialize local DB
  -> load settings and secure session
  -> start server discovery in background
  -> if no valid session and session required: show Login
  -> if valid session or still within 30 days: show Home
  -> if session expired >30 days: lock content and show Login Required
```

### Navigation rules
- 从 Learning 返回 Group List，并触发 sync attempt。
- 从 Card Edit 返回之前的 card screen 或 search result。
- Deleted 与 Mastered screens 可以打开 full card view。
- 不要求 bottom tab bar；简单 home + settings 结构可以接受，只要实现干净。

### 验收标准
- 用户可进入所有 required screens。
- Learning back button 可用。
- 离开 group 时触发 sync attempt。
- Locked state 阻止进入 learning content。

### 不要做
- 不必要时不要做复杂 nested navigation。
- 不要完全隐藏 server/session status。

---

<a id="M07"></a>
## M07 — Visual Design System 与 Reusable Components

### 目标
锁定视觉风格，避免 Codex 做出花哨或不一致 UI。

### Visual keywords

```text
Premium
Compact
Calm
Focused
Luxury navy
Warm gold accent
Soft gender colors
No visible grid borders
No noisy decoration
```

### Color tokens
使用 tokens，不要在 widgets 内使用 random colors。

```text
AppBackgroundNavy      #071A2E
DeepNavySurface        #0B223A
NavySurfaceLight       #102B47
ChampagneGold          #C9A45C
WarmGoldSoft           #E7D3A0
WarmWhite              #FFF9EE
TextPrimaryDark        #102033
TextPrimaryLight       #F8FAFC
TextSecondary          #667085
SoftMasculineBlue      #D7ECFF
SoftFemininePink       #FFE0EA
SoftMixedBluePinkLeft  #D7ECFF
SoftMixedBluePinkRight #FFE0EA
DangerSoft             #FDE2E2
SuccessSoft            #DFF7E8
DisabledGrey           #B8C0CC
```

### Gender card background

```text
gender m  -> SoftMasculineBlue
gender f  -> SoftFemininePink
gender mf -> left-to-right soft blue/pink split or very subtle gradient
```

对于 `mf`，避免生硬的半屏色块。使用柔和的左右混合，但只出现在 card content background 内。

### Typography
使用 system fonts。不要导入 custom font files。

推荐 mobile sizes：

```text
French word A:        30-36sp, semibold/bold
Translations:         20-24sp, medium
Concept:              16-18sp, regular
Example FR:           18-21sp, medium
Example translations: 15-17sp, regular
Small labels:         12-13sp
Familiarity buttons:  17-19sp, semibold
```

### Spacing rules

```text
Screen horizontal padding: 14-18dp
Section vertical gap:      8-12dp
Large section gap max:     16dp unless needed by safe area
Top bar height:            about 52dp
Familiarity bar height:    104-124dp including safe area
```

Cards 内不要出现 30-50dp 的大间距。

### Borders and surfaces
- 不要画黑色 outlines。
- 不要给每个 content block 画 border。
- 使用细微 background elevation 或 tone differences。
- 只有绝对必要时使用 0-1px 很细的 separators。
- 手绘 rectangles 不是 UI borders。

### Buttons
- Familiarity buttons：紧凑 rounded pills 或 circles，两行，每行 5 个。
- Audio buttons：36-44dp icon buttons，根据背景使用 gold 或 navy。
- Disabled audio buttons：可见但灰色禁用，无 tap action。
- Press state：轻微 scale down 0.97 和/或 opacity change。

### Animation style
- 使用 spring/ease-out，不要 bouncy cartoon exaggeration。
- 大多数 micro animations：120-220ms。
- Card transition：260-360ms。
- Popup：160-240ms。
- 核心学习流中不要有超过 500ms 的 animations。
- Target 60fps。

### 验收标准
- UI 符合高级 navy/gold 风格。
- Card UI 在 iPhone 上紧凑且可读。
- 没有 debug borders、black outlines、neon gradients、mascot art 或 excessive shadows。

### 不要做
- 不要添加 decorative background particles。
- 不要把每个元素做成 thick bordered card。
- 不要创建不一致的 random colors。

---

<a id="M08"></a>
## M08 — Group List / Home Dashboard

### 目标
显示 vocabulary groups 与 learning progress。

### UI layout

```text
Top area:
  App title / library name
  Small server sync status bar
  Settings icon

Main list:
  Group row/card
    Left: group name
    Secondary: total visible cards
    Right: progress percentage 0.0%-100.0%
    Optional: small progress bar
```

### 每个 group 必需字段
- Name。
- Visible card count。
- Progress percent，保留一位小数。
- 可选：如果 group 有 pending sync changes，显示不打扰的 status。

### Row style
- 高级但紧凑。
- 不要 heavy borders。
- Background：根据选择的 home theme 使用 navy surface 或 warm white。
- 谨慎使用 champagne accent。

### Empty states
如果没有下载 library：

```text
No vocabulary library found.
Connect to your local server to download one.
```

如果 group 没有 visible cards：

```text
No active cards in this group.
```

### 验收标准
- Groups 显示正确 progress。
- Soft-deleted cards 与 group-removed cards 从 count/progress 中排除。
- 点击 group 打开 Learning Screen。

### 不要做
- 不要在 group list 显示所有 card details。
- 不要实现 card group switching。

---

<a id="M09"></a>
## M09 — Learning Queue Engine

### 目标
为一个 group 构建 deterministic card queue。

### Queue inclusion
包含 selected group 中满足以下条件的 cards：

```text
familiarity < 10
is_deleted_global == false
is_removed_from_this_group == false
archived == false
```

### Sorting
进入 group 时排序一次：

```text
1. familiarity ascending
2. french_word alphabetically ascending
```

当前 round 内每次点击 familiarity 后不要重新排序。

### Round behavior
- 用户进入 group -> 构建 queue。
- 用户按 queue 学习。
- 当 current index 到达倒数第二张 card 时，在后台准备下一轮 queue。
- 当前 round 结束后，使用重新计算出的 queue。
- Familiarity 10 cards 不出现在 regular queue。

### Preloading
预加载目标不是“加载整张卡”。目标是在滑到下一张时，用户第一眼能看到的 First Page 表面内容已经可用；较重或暂时不可见的内容延后加载。

始终为以下窗口维护轻量预备：

```text
current card
next card
next-next card
```

加载顺序必须是：

```text
1. current card 的 First Page 表面可见内容，但不含 audio 和非当前显示的图片。
2. next card 的 First Page 表面可见内容，但不含 audio 和非当前显示的图片。
3. next-next card 的 First Page 表面可见内容，但不含 audio 和非当前显示的图片。
4. current card 的 First Page 其他内容：audio 和第 2-4 张图片等。
5. current card 的第 2-N 页内容，按页面顺序加载。
```

First Page 表面可见内容包括：
- First Page 当前直接显示的文字内容。
- First Page 当前显示的 1 张图片。

First Page 表面可见内容不包括：
- Audio 文件本体。
- 同一 card 的非当前显示图片。
- 第 2-N 页内容。

不要 preload：
- Future cards 的 audio。只在 card 成为 current 后加载该 card audio。
- Future cards 的第 2-N 页内容。
- Future cards 的非当前显示图片。

### Release policy
学习页内存释放策略：

```text
1. 当 current 变成 last/previous card 时，只保留该 card 的 First Page 表面可见内容，释放 audio、非当前显示图片、第 2-N 页内容。
2. 当这个 last/previous card 被新的 last/previous card 踢出时，释放该旧 card 的所有内容。
3. 退出学习页返回上一级菜单时，释放所有学习卡片内容。
```

### 验收标准
- Sorting 稳定。
- Queue 不在 mid-round 重新洗牌。
- 完成一个 round 后 queue 重新计算。
- 过渡前 next two cards 的 First Page 表面可见内容已可用。
- Future cards 不预加载 audio、后续页、非当前显示图片。
- Previous card 只保留恢复手势需要的 First Page 表面可见内容；退出学习页释放全部学习卡片内容。

### 不要做
- 不要随机选 cards。
- 现在不要使用 spaced repetition algorithms。
- 不要包含 mastered/deleted/removed cards。

---

<a id="M10"></a>
## M10 — Flashcard Screen Layout — First Page 与 Second Page

### 目标
精确且紧凑地实现主 flashcard 两页 UI。

### Overall screen structure

```text
SafeArea
  Vertical layout
    Top/main card area: horizontally swipeable First/Second Page
    Fixed familiarity area: two rows of buttons 1-10
```

底部 familiarity area 固定，横向翻页时不移动。

### 两页共用 Top bar

```text
[A2 Back]        [A French noun centered]        [A1 word audio]
```

- Back button：左侧，44dp touch target。
- French word：居中或视觉居中，大字号。
- Audio button：右侧，36-44dp touch target。
- 如果缺少 word audio，audio button 仍可见但灰色禁用。

### First Page layout

```text
Top bar
Translation block: Chinese / English depending setting
Concept explanation block
Image block: up to 4 images, internal vertical browsing
```

详细布局：

```text
A2/A/A1 row: fixed height ~52dp
Translation block: compact, max 2 language lines
Concept block: flexible text, 2-5 lines initially depending screen
Image block: remaining flexible height, min useful height about 160dp
```

如果没有 image：
- 显示高级感 placeholder，带小 image icon。
- 保持 image area 可见。

### Second Page layout

```text
Top bar
Translation block
Example 1 FR row + example1 audio
Example 1 ZH
Example 1 EN
Example 2 FR row + example2 audio
Example 2 ZH
Example 2 EN
```

如果 field 为空：
- 隐藏该 field area，不要为它保留空间。

如果 example audio 缺失：
- 如果 FR example row 存在，显示灰色 disabled audio button。

### Translation language setting
Translation block 遵循：

```text
group setting > global setting > default both Chinese and English
```

Options：

```text
Chinese only
English only
Chinese + English
```

### Horizontal swipe
- 只在 main content area 内在 First Page 与 Second Page 间横向 swipe。
- 底部 familiarity buttons 不参与。
- 不要 page indicator dots。

### Compactness rules
- 避免大间隙。
- 避免可见 borders。
- 不要给每个元素都创建单独 outlined card。
- 使用 soft surface blocks 与 whitespace。

### 验收标准
- First Page 符合必需 fields。
- Second Page 符合必需 fields。
- Missing examples 正确隐藏。
- Bottom buttons 固定。
- Page swipe 不影响 bottom buttons。

### 不要做
- 不要添加第三页。
- 不要实现 templates。
- 不要把手绘 grid lines 当成真实 UI borders。

---

<a id="M11"></a>
## M11 — Flashcard Interactions 与 Gesture Conflict Rules

### 目标
实现所有 interactions，同时避免误触。

### Interactions

1. 点击 audio button -> 播放 audio。
2. 点击可隐藏/显示的 content block -> 在当前 card session 中 toggle visible/hidden。
3. 长按 French word A -> 打开 noun form speech bubble。
4. 点击 speech bubble 外部任意位置 -> 关闭 bubble。
5. 在 main area 横向 swipe -> 切换 First/Second Page。
6. 在 image block 内纵向 swipe -> 浏览 images。
7. 在非 image area 长按 + 向下拖动 -> 回到上一张 card。
8. 点击 familiarity button -> 保存分数并移动到下一张。

### Gesture priority
使用以下优先级：

```text
1. Familiarity button tap
2. Audio button tap
3. Long-press French word A
4. Image block vertical swipe
5. Previous-card long-press-down gesture in non-image area
6. Horizontal page swipe
7. Element tap reveal/hide
```

### 重要冲突规则
- Long press 不能同时触发 tap。
- Swipe 不能同时触发 tap。
- Audio button tap 不能 toggle parent element hidden/visible。
- Image vertical swipe 不能触发 previous-card recovery。
- Previous-card recovery 不能在 image area 触发。
- Horizontal page swipe 应要求明确的水平移动 threshold。

### Element hidden/visible behavior
Hideable elements：

```text
translation_block
concept_explanation
image_block
example1_fr
example1_zh
example1_en
example2_fr
example2_zh
example2_en
```

Hidden 表示：
- Content 被隐藏。
- 如果 field 存在，原 area 保留。
- 显示细微 placeholder/cover 与小 icon。
- 用户可点击 reveal。

Visible 表示：
- Content 显示。
- 用户可再次点击 hide。

Persisting：
- 只有点击 familiarity 后才持久化 hidden/visible state。
- 如果用户未评分就退出，不保存这些临时 visibility changes。

### Noun form speech bubble
Trigger：

```text
Long press A French noun area
```

Content：

```text
Masculine singular
Masculine plural
Feminine singular
Feminine plural
```

如果 value 是 `0`，显示淡化的 `—` 或 `Not available`，不要直接显示难看的 0，除非用户特别选择。数据库值仍保持 `0`。

Visual：
- 其他元素变暗。
- French word 保持视觉强调。
- Speech bubble 指向 word。
- Bubble 以 scale/fade spring animation 出现。
- 点击任意位置以 shrink/fade 关闭。

### 验收标准
- Long press 不会误触 hidden state toggle。
- Image swipe 不会触发 previous card。
- Bubble 正确打开/关闭。
- Hidden state 只在评分后持久化。

### 不要做
- 不要用 long press 进入编辑。
- 不要让所有 gestures 同时触发。

---

<a id="M12"></a>
## M12 — Familiarity Buttons 与 Card Transition Animation

### 目标
实现底部 1-10 familiarity buttons 与向上替换 card 的动画。

### Button layout

```text
Row 1: 1 2 3 4 5
Row 2: 6 7 8 9 10
```

- 固定在底部区域。
- 适配 safe area。
- 紧凑等距。
- 每个 button 最小 44dp touch target。
- 使用 navy/gold styling，不要 colorful rainbow buttons。

### Button behavior
点击 1-9：

```text
save familiarity
save current hidden/visible states
save current image index
update last_studied_at
queue sync event
animate next card upward
```

点击 10：

```text
save familiarity = 10
is_mastered = true
save current hidden/visible states
save current image index
queue sync event
animate next card upward
```

10 不要 confirmation dialog。

### Animation
必需效果：

```text
next card comes from below and pushes current card upward out
```

Animation 应该高级，不要 cartoonish。

建议参数：

```text
duration: 260-360ms
curve: easeOutCubic or spring-like easing
button locked during transition
```

### 验收标准
- Buttons 正确保存 state。
- 10 会把 card 从 regular queue 移除。
- Double taps 不会导致跳过 cards。
- Animation 平滑。

### 不要做
- 不要给 10 显示 confirmation。
- 不要使用随机 fade-only transitions。
- 不要把 buttons 做成彩虹色。

---

<a id="M13"></a>
## M13 — Previous Card Recovery Gesture

### 目标
允许用户纠正错误的 familiarity 选择。

### Gesture

```text
Long-press + drag downward in non-image area
```

### Behavior
示例：

```text
User is on card A
User taps wrong familiarity
App moves to card B
User long-presses and drags down
App returns to card A
User picks correct familiarity
App returns to card B
```

### Cache
内存中只保留一张 previous card。

### Trigger area
- 允许：non-image main card area。
- 不允许：image block。
- 不允许：familiarity button area。

### Visual feedback
- 达到 long press threshold 时：如果 haptics enabled，轻微震动。
- 拖动时：previous card 以克制动效露出。
- 如果拖动超过 threshold：recover previous card。
- 如果未超过：snap back。

### 验收标准
- Previous card 可以恢复一次。
- Corrected score 后，App 返回 recovery 前的当前 card。
- Gesture 不在 image block 内触发。

### 不要做
- 不要维护长 undo stack。
- 不要把它做成普通下滑，不要求 long press。

---

<a id="M14"></a>
## M14 — Audio Playback 与 Disabled Audio States

### 目标
播放用户提供的 words 与 examples audio。

### Audio fields

```text
word_audio
example1_audio
example2_audio
```

### Behavior
- 点击 enabled audio icon -> 播放 audio。
- 如果 audio missing -> 显示灰色 disabled icon。
- 不要 TTS fallback。
- 新 audio 开始时停止或暂停 previous audio。
- Loading state 应该细微。

### Current-card loading
只在 card 成为 current 后加载该 card audio。不要 preload next / next-next card 的 audio。

Audio 加载顺序：
- First Page 表面可见内容先可用。
- current card 的 First Page audio 在 First Page 表面内容之后加载。
- 第 2-N 页的 example audio 跟随对应页面内容按顺序加载。

### 验收标准
- Word audio 可以播放。
- Example audio 可以播放。
- Missing audio 显示 disabled icon。
- 快速点击不会让 audio player 崩溃。

### 不要做
- 不要合成 audio。
- 不要隐藏 disabled button；用户要求 disabled visible state。

---

<a id="M15"></a>
## M15 — Image Display、Image Cache、Hidden Image State

### 目标
每张 card 最多显示 4 张 images，支持内部浏览与状态持久化。

### Image block
- 只在 First Page。
- 支持 0-4 images。
- 如果 0 images，显示高级感 placeholder。
- 如果多张 images，用户可在 image block 内浏览。
- current / next / next-next 只预加载 First Page 当前会显示的 1 张图片。
- 同一 card 的其他图片只在该 card 成为 current 后，再按 image index 顺序加载。

### Browsing
需求要求 images 在 image window 内纵向浏览。实现方式可选：

- vertical PageView；或
- vertical scroll snapping list。

优先使用 vertical PageView-like 体验，以稳定跟踪 index。

### State
- 在当前 card session 中跟踪 current image index。
- 只在点击 familiarity 时持久化。
- 由 `user_id + card_key` 共享，即使 card 出现在多个 groups。

### Hidden image
如果 `image_block` 被隐藏：
- 保持 image area。
- 显示 dim cover / eye icon / tap-to-reveal placeholder。
- 不显示实际图片。

### 验收标准
- Images 从 local cache 显示。
- No-image placeholder 出现。
- 评分后 image index 持久化。
- Image state 跨 groups 共享。

### 不要做
- 除非小屏 fallback 必须，不要让整个 First Page 只是为了浏览 images 而滚动。
- 不要在 image block 内触发 previous-card gesture。

---

<a id="M16"></a>
## M16 — Mastered Cards Screen

### 目标
允许 review 与恢复 familiarity 10 的 cards。

### Contents
显示满足以下条件的 cards：

```text
familiarity == 10
is_deleted_global == false
```

### Features
- 按 group 过滤。
- 在 mastered cards 中搜索。
- 显示 French word、translation、group names、last studied date。
- 点击 card -> 打开 full card view。
- 在 full card view 中，用户可重新评分为 1-9，使其回到 regular queue。

### 验收标准
- Mastered cards 不在 regular queue 中。
- 用户可以打开 full card UI。
- 重新评分低于 10 后 card 回到 learning queue。

### 不要做
- 不要让 mastered cards 无法恢复。

---

<a id="M17"></a>
## M17 — Deleted 与 Removed Cards Recovery

### 目标
支持 global delete 与 group-specific removal 的恢复。

### Delete menu from card
当用户对可能出现在多个 groups 的 card 选择 delete action 时，显示 menu：

```text
Remove from this group
Delete from all groups
Cancel
```

### Remove from this group
- 保存 `UserGroupRemoval(user_id, group_id, card_key, is_removed=true)`。
- Card 只从当前 group 消失。
- 其他 groups 仍显示。
- 不影响共享 familiarity。

### Delete from all groups
- 保存 `UserCardState.is_deleted_global=true`。
- Card 从所有 regular queues 消失。
- 不永久删除 content。

### Recovery UI
提供 Deleted / Removed Cards 区域，包含两个 sections：

```text
Globally deleted cards
Removed from group cards
```

Actions：
- Restore globally deleted card。
- Restore card to a specific group。

### Progress
- 排除 globally deleted cards。
- 只在对应 group 排除 group-removed cards。

### 验收标准
- Remove-from-group 不会在其他 groups 隐藏 card。
- Global delete 会在所有 groups 隐藏 card。
- 两者都可恢复。

### 不要做
- 不要永久删除 content。
- 不要只使用一种 delete mode。

---

<a id="M18"></a>
## M18 — Global Search

### 目标
允许在整个 library 中查找 cards。

### Search fields
Search 应匹配：

```text
card_key
french_word
zh_translation
en_translation
concept_explanation
example French
example Chinese
example English
```

### Result row
显示：

```text
French word
Chinese/English depending setting
Group names
Status badge: mastered / deleted / removed / active
```

### Actions
- 打开 full card view。
- 打开 edit screen。
- 如果 deleted/removed，则恢复。

### 验收标准
- Search offline 可用。
- Search 返回 deleted/mastered cards 并带 status。
- 显示 result 时，如存在 text overrides，应使用 overrides。

### 不要做
- Search 不应要求 server。

---

<a id="M19"></a>
## M19 — Card Edit Screen 与 Restore Defaults

### 目标
允许 text-only editing，并为每个 field 提供独立 restore default button。

### Entry
使用 card 右上角 more menu 或 edit icon：

```text
More -> Edit card
```

不要在学习卡片上用 long-press text editing。

### Editable fields

```text
french_word
zh_translation
en_translation
concept_explanation
example1_fr
example1_zh
example1_en
example2_fr
example2_zh
example2_en
masc_singular
masc_plural
fem_singular
fem_plural
```

### Not editable

```text
card_key
images
audio
group membership
library version
```

### UI requirements
每个 editable field：

```text
Label
Text input
Restore default icon button
```

如果 field 有 override：
- 显示小 `Edited` badge。

Restore default：
- 只清除该 field 的 override。
- 不影响其他 overrides。
- 加入 sync queue。

Save behavior：
- 用户编辑 text。
- Save 写入 `UserTextOverride` rows。
- 使用 `user_id + card_key + field_key` 同步到 server。

### 验收标准
- 每个 field 都可编辑。
- 每个 field 都可独立 restore。
- Overrides 会显示在 card 与 search 上。
- Default content 保持完整。

### 不要做
- 不要编辑 media。
- 不要覆盖 content library table。
- 不要编辑 group membership。

---

<a id="M20"></a>
## M20 — Settings：Translation、Haptics、Download、Server

### 目标
实现 user settings。

### Translation settings
Global setting：

```text
Chinese only
English only
Chinese + English
```

Group override：

```text
Use global
Chinese only
English only
Chinese + English
```

Priority：

```text
group setting > global setting > default both
```

### Haptics
Global toggle：

```text
Haptic feedback: on/off
```

使用 haptics 的位置：
- Familiarity tap。
- Reveal/hide toggle。
- Long-press noun form popup。
- Previous-card recovery threshold。

### Download policy
- Auto-download library updates: on/off。
- 如果未来 cloud/non-Wi-Fi large download：先询问用户。

### Server settings
- Connection status。
- Last server URL。
- Manual URL input。
- Last sync time。
- Pending sync count。
- Current library version。
- Logout。

### 验收标准
- Translation setting 影响 card display。
- Group override 可用。
- Haptics 可以 disabled。
- Manual server URL 可用。

### 不要做
- 不要实现 display templates。

---

<a id="M21"></a>
## M21 — Offline Mode、Session Expiry Lock、Local Data Protection

### 目标
定义 server unavailable 或 session expired 时的行为。

### Server offline but session still valid
- 用户可以 offline study。
- Local changes 被保存。
- Pending sync count 增加。
- Status bar 显示 server offline/local mode。

### Session expired
如果设备 30 天没有成功连接 server：

- 锁定 learning content。
- 保留本地 library 与 user data。
- 不删除 pending changes。
- 显示 login required。
- Login 后解锁并 sync。

### Logout
手动 logout 时：
- 清除 active session token。
- 保留本地 library 与 user data，但锁定。
- 用户必须 login 才能解锁。

### 验收标准
- 过期前 offline study 可用。
- 过期后 learning screens 被阻止。
- Re-login 恢复访问。
- Local data 不被删除。

### 不要做
- 不要在 logout 时删除 local data。
- 不要允许 expired session 继续学习。

---

<a id="M22"></a>
## M22 — Tests、Mock Data 与 QA Fixtures

### 目标
让 Codex 与 developer 无 live server 也能测试。

### Mock library
创建小型内置 dev fixture：

```text
Groups:
  Animals
  Daily Food
Cards:
  at least 8 cards
  include gender m, f, mf
  include card with no image
  include card with missing audio
  include card appearing in two groups
  include card with empty example2
```

### Test cases
- Progress calculation。
- Queue sorting。
- Familiarity save。
- Mastered exclusion。
- Delete global vs remove group。
- Shared card state across groups。
- Text override display and restore。
- Session expiry lock。
- Gesture conflict where possible。

### 验收标准
- Unit tests pass。
- Mock mode 无 server 可运行。
- 包含 manual QA checklist。

---

<a id="M23"></a>
## M23 — Performance、Accessibility 与 Polish Rules

### Performance
- Card transitions 目标 60fps。
- Maintain a three-card loading window: current, next, next-next。
- Preload only First Page surface-visible content for next and next-next cards。
- For images, preload only the image that will be visible first; load other images after the card becomes current。
- 不要 preload next-card / next-next-card audio。
- Load current card audio and page 2-N content only after the card is current, in page order。
- Release hidden heavy content when current becomes last/previous; release old last/previous when it is replaced; release all learning card content when leaving the learning page。
- 避免小状态变化时重建 entire screen。
- 使用 local cached media paths。

### Accessibility
- Minimum touch target 44dp。
- Icon buttons 有 semantic labels。
- Text 应合理缩放；中等 text scale 下不能破坏布局。
- Accessibility enabled 时，disabled audio buttons 应播报 unavailable state。

### Polish
- Button press feedback 应该细微。
- Reveal/hide 用柔和 opacity/blur/scale animation。
- Popup dark overlay 应克制。
- 不要 noisy UI。

### 验收标准
- iPhone simulator 上流畅。
- Card transition 无明显 jank。
- 核心 controls accessible。

---

<a id="M24"></a>
## M24 — 明确取消 / 禁止功能

除非用户之后明确更改需求，否则不要实现以下功能。

```text
No custom card display template system.
No 10 saved templates.
No custom element size editor.
No mobile-side card group switching.
No page indicator dots.
No confirmation dialog after tapping 10.
No TTS fallback.
No image editing.
No audio editing.
No QR-code-first connection flow.
No visible grid/border UI matching the hand sketch.
No random colorful theme.
No cloud sharing in first version.
No public vocabulary marketplace.
No spaced repetition algorithm beyond familiarity sorting.
```

---

## 3. 最终 Mobile 验收清单

Mobile app 满足以下条件才算合格：

- 可运行在 iOS 18+ 与 Android。
- 可使用 mock library 无 server 运行。
- 可连接 local server、login、sync。
- 支持 30-day session lock。
- 通过 server errors 支持最多 3 active devices。
- 可下载并导入 library。
- 显示紧凑高级的 First/Second flashcard pages。
- 处理 m/f/mf gender backgrounds。
- 以正确持久化时机 toggle hidden/revealed elements。
- 支持 long-press noun form speech bubble。
- 支持 1-10 familiarity、upward transition、queue sorting、preloading。
- 支持 previous-card recovery gesture。
- 支持 mastered、deleted、removed、search、edit screens。
- 保持 content 与 user state 分离。
- 不实现 cancelled features。

---

# 7. 页面级 UI 蓝图：Codex 不要自由设计

本章用于限制 Codex 的 UI 发挥。所有页面都要使用 M07 的设计系统。

## 7.1 登录页

```text
背景：Deep Navy 全屏
中间：登录卡片，宽度约屏幕 86%，最大 420dp
卡片背景：Warm Ivory 或半透明浅色
上方：App 名称 French Vocabulary
副标题：Local server learning account
输入：Username, Password
主按钮：Login，深海军蓝底 + 金色文字/边缘
次按钮：Register，只在 server 允许手机注册时显示
底部小字：Local Web Server required
```

不要使用花哨插画。不要做大型 logo 动画。

## 7.2 首页 / 分组列表页

```text
SafeArea 顶部
状态条：Server connected/offline/sync pending
标题：French Vocabulary
右上角：搜索图标、设置图标
列表：分组卡片
```

分组卡片：

```text
左上：分组名
左下：120 cards
右侧：37.5%
进度条：可选，极细 3–4dp，金色进度，底色浅灰
```

如果没有词库：

```text
显示空状态：No library downloaded
按钮：Connect to local server
```

## 7.3 学习页整体

```text
整个页面不要出现大标题栏。
卡片自身就是主体。
底部熟悉度按钮固定。
返回按钮 A2 在卡片顶部左侧。
编辑入口在右上角更多菜单中，不要抢 A1 音频位置。
```

顶部行布局：

```text
[A2 back] [A centered french_word] [A1 audio]
```

A 文本居中，A2 与 A1 尺寸对称。A1 缺失音频时灰色禁用。

## 7.4 First Page 视觉高度建议

在普通 iPhone 竖屏中：

```text
顶部行：48–56dp
翻译区：52–72dp
概念区：80–120dp
图片区：剩余空间，至少 160dp
底部评分区：104–118dp
```

如果屏幕较小，主内容区允许轻微纵向滚动，但底部评分区固定。

## 7.5 Second Page 视觉高度建议

```text
顶部行：48–56dp
翻译区：48–64dp
例句块：按内容自适应
空例句区域不占位
底部评分区固定
```

例句块必须紧凑：原句和音频按钮同一行，翻译在下面。

## 7.6 编辑页面

编辑页面不是学习卡片，不需要 First/Second Page。它是表单。

每个字段一行或一个小块：

```text
字段 label
TextField / multiline TextField
右侧恢复默认 icon
```

字段组：

```text
Basic
Translations
Concept
Examples
Noun Forms
```

每个字段恢复默认按钮必须独立。不要只做全局恢复。

## 7.7 已掌握 / 已删除 / 组内移除恢复页面

列表 item：

```text
french_word
zh/en 摘要
familiarity
来源分组
操作：Restore / Open / Edit
```

已掌握页面可以点入完整学习卡片 UI，并重新评分。

## 7.8 搜索页面

搜索框固定顶部，结果列表下面。

结果 item 不要太大：

```text
french_word
matched snippet
familiarity badge
status badge: mastered/deleted/removed
```

点击进入卡片详情或完整卡片 UI。

---

# 8. 手机端期望 API 合约摘要

> 详细 API 由 Web/Server 文档定义。手机端实现时必须按这些概念设计 repository/service。

## 8.1 Auth

```text
POST /api/mobile/auth/login
request: username, password, device_id, device_name, platform
response: user_id, session_token, expires_at
```

```text
POST /api/mobile/auth/logout
request: session_token, device_id
```

## 8.2 Library

```text
GET /api/mobile/library/manifest
response: library_id, library_version, group_count, card_count, bundle_url
```

```text
GET /api/mobile/library/bundle
response: zip or content payload
```

## 8.3 Sync

```text
POST /api/mobile/sync/push
body: changed records grouped by table/type
```

```text
GET /api/mobile/sync/pull?since=timestamp
response: server-side records newer than timestamp
```

## 8.4 Error handling

手机端必须处理：

```text
401 session expired -> logout and lock local content
403 device limit exceeded -> show device limit message
404 library not built -> show no library message
409 sync conflict -> apply latest updated_at rule
500 server error -> keep local data and retry later
```

---

# 9. Codex 并行开发交接规则

当用户开多个 Codex 窗口时，每个窗口必须：

```text
1. 先说明自己负责哪个模块。
2. 不改其他模块的业务逻辑。
3. 如果需要其他模块接口，先定义 interface/mock。
4. 不擅自改变数据表字段名。
5. 不擅自改变 UI token。
6. 不擅自增加未确认功能。
7. 完成后给出文件列表和测试方法。
```

示例指令：

```text
请只实现 M10 Flashcard 主学习 UI。使用 mock repository，不要写 server 同步，不要改数据库 schema。
```

---

# 10. 最终 UI 验收清单

交付前逐条检查：

```text
[ ] 整体是深海军蓝奢侈感，不是普通 Material 蓝
[ ] 元素之间不松散
[ ] 没有明显黑框/表格线
[ ] 阳性淡蓝、阴性淡粉、mf 蓝粉渐变
[ ] First Page 与用户手画布局一致
[ ] Second Page 与用户手画布局一致
[ ] 底部 1–10 固定，两行 5 个
[ ] 点 10 不弹窗
[ ] 没有页面指示器
[ ] 没有模板系统
[ ] 音频缺失按钮灰色禁用
[ ] 长按 A 区只打开词形弹窗
[ ] 图片区域上下滑不触发返回上一张
[ ] 隐藏/图片位置只在评分后保存
[ ] 编辑页每个字段都有恢复默认按钮
[ ] 已掌握卡可进入完整卡片并重新评分
[ ] 30 天 session 过期后锁住本地内容但不删除数据
```
