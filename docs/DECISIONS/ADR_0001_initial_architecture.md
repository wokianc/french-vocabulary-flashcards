# ADR_0001_initial_architecture

- 状态：accepted
- 日期：2026-05-12

## Context

项目需要同时支持电脑端词库管理和手机端高频学习。第一版以本地服务器为中心，避免过早引入云端复杂度。

## Decision

采用：

```text
APP/local_web_admin_server = FastAPI + SQLite + React/Vite/TypeScript
APP/mobile_app = Flutter app
```

手机端通过局域网连接本地 server，下载 library bundle，并同步 user state。

## Consequences

- Web/Admin 和 Mobile 可并行开发，但必须先对齐 API contract。
- 本地 server 要处理 LAN 可达性、安全边界、Windows 安装脚本。
- Flutter 保证 iPhone 优先和 Android 兼容。
- 未来云端/分享保留架构余地，但第一版不实现。
