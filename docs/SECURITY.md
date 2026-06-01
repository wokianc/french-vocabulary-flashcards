# docs/SECURITY.md

## W18 backup and restore safety notes

- Backup/restore is a high-risk local data operation and remains under the localhost-only admin boundary until an admin login layer exists.
- Restore requires the exact confirmation phrase `RESTORE LOCAL DATA`; the frontend disables the restore action until a ZIP file is selected and the phrase matches the backend status contract.
- Restore ZIP validation rejects path traversal, absolute paths, Windows drive paths, encrypted entries, unknown top-level roots, nested `server.sqlite`/manifest paths, invalid ZIP files, and invalid SQLite databases before modifying the current data directory.
- Restore writes through a staging directory and rollback directory inside `backups/`; if applying restored data fails, current data is moved back before the API returns an error.
- Backup archives exclude the `backups/` directory itself, preventing recursive backup growth and accidental restore of old backup archives.
- `server.sqlite` is copied with SQLite's backup API and restored only after `PRAGMA integrity_check` succeeds.

用途：保存安全、权限、密钥、隐私和高风险操作规则。

## 根规则

- 不提交真实密钥、token、cookie、私钥、客户数据。
- 密码必须 salted hash，不能明文存储、明文展示、明文写日志。
- Session token 不写普通日志；错误提示不泄露敏感信息。
- 本地 server 第一版只面向 local/LAN；不做公网暴露。
- CORS 默认最小化；host/port 配置要有警告说明。
- Excel/media 路径、ZIP 解压、文件名必须防 path traversal。
- SQL 使用参数化；HTML 输出防 XSS；命令调用防注入。
- 依赖新增/升级需考虑安全和许可证。

## Auth/session 安全点

| 项 | 规则 |
|---|---|
| Password | salted hash；reset 时不显示旧密码 |
| Login | 失败提示不泄露账户存在性 |
| Device limit | 每账号最多 3 active devices |
| Session | 成功连接刷新 30 天；logout/force logout 立即失效 |
| Mobile registration | 受 `allow_mobile_registration` 控制 |
| Logs | 不记录密码、token、完整敏感 payload |

## W04 implementation notes

- Password storage: `backend/app/security/passwords.py` uses per-password random salt and PBKDF2-SHA256; plaintext passwords are never returned by API responses.
- Session storage: mobile receives an opaque bearer token, while SQLite stores only `session_token_hash`.
- Auth failures: bad username/password and invalid/expired sessions return generic messages that do not reveal account existence.
- Device policy: login deactivates expired devices, rejects a new fourth active device, lets an existing active device refresh/re-login without consuming another slot, and performs device/session creation inside one SQLite write transaction to prevent concurrent fourth-device races.
- Registration policy: `allow_mobile_registration` is persisted as a boolean server setting and enforced before user creation.

## W20 implementation notes

- `backend/app/security/network_boundary.py` is the shared local-network boundary layer.
- Non-local/LAN clients may use mobile/discovery APIs, but admin UI/docs/static assets and admin operations are blocked with `403` until admin login is implemented.
- Localhost-only admin surfaces include `/`, `/assets/*`, `/docs`, `/openapi.json`, `/api/admin/*`, `/api/backups/*`, `/api/import*`, `/api/validation/*`, `/api/library/build`, `/api/server/dashboard`, and `/api/server/logs`.
- CORS is restricted to local/private origins. `FRENCH_VOCAB_CORS_ORIGINS` may list explicit origins, but wildcard or public origins are rejected and reported in `/api/server/info`.
- Security headers are applied by middleware: CSP, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, and a restrictive `Permissions-Policy`.
- `/api/health` and `/api/server/info` expose `security_boundary` so the admin UI can show local/LAN, localhost-only admin access, bearer-session mobile access, disabled public internet, and CORS status.

## W21 local-only reserve notes

- `backend/app/services/future_capabilities.py` is the current source of truth for cloud/sharing reserve status.
- First version capabilities are explicit: local admin and mobile API are enabled; cloud uploads, sharing, marketplace, public profiles, internet storage, and payments/subscriptions are disabled.
- W21 tests assert forbidden public/cloud route segments are absent from the FastAPI route table and return the generic JSON 404 if requested.
- Local storage paths resolve through `LocalStoragePaths` and reject traversal or absolute paths outside the runtime data directory.

## 本地网络边界

- 默认可以让同 Wi-Fi 手机访问，但 UI 必须显示 LAN URL 和风险提示。
- 不默认开启公网 tunnel、UPnP、端口映射或云同步。
- 若未来云端化，必须新建 ADR、安全设计和用户确认。

## 高风险操作需确认

- 删除/覆盖数据库、导入覆盖策略改变、备份恢复。
- 改变 `card_key` 生成/校验规则。
- 放宽 CORS、公开监听公网、关闭密码/session。
- 迁移用户状态、清除 pending sync。
