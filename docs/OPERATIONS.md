# docs/OPERATIONS.md

用途：保存运行、部署、监控、排障信息。

## 本地运行目标

```text
APP/local_web_admin_server/
  install_local_web_env_robust.bat
  start_local_web_admin.bat
```

预期行为：

- installer 检查/安装 Git、Python、Node，创建 venv，安装 backend/frontend deps。
- start script 启动 FastAPI，打开 admin UI。
- server 默认可配置 host/port；本地/局域网访问需显示风险提示。
- mobile 与电脑同 Wi-Fi 时访问 mobile API。

## 环境变量 / 配置

| 名称 | 是否必需 | 示例 | 敏感 | 说明 |
|---|---|---|---|---|
| `FRENCH_VOCAB_SERVER_HOST` | no | `0.0.0.0` | no | LAN access 时使用 |
| `FRENCH_VOCAB_SERVER_PORT` | no | `8765` | no | admin/API port |
| `FRENCH_VOCAB_SERVER_DATA_DIR` | no | OS app-data directory | no | SQLite/media/backups |
| `FRENCH_VOCAB_SERVER_MDNS_ENABLED` | no | `1` | no | Enables same-LAN discovery |
| `FRENCH_VOCAB_CORS_ORIGINS` | no | local/private origins | no | Local/private origins only |

## 排障

| 问题 | 检查 | 解决 |
|---|---|---|
| 手机连不上 server | 同 Wi-Fi、host=0.0.0.0、防火墙、LAN IP、端口 | dashboard 显示 LAN URL；提示防火墙规则 |
| installer 失败 | `logs/install_env_*.log`、管理员权限、winget/choco、网络 | 输出 failed step + common causes |
| Excel 导入失败 | 固定列、gender、initial_familiarity、card_key 后缀 | Validation 页面定位到 row/column |
| 媒体缺失 | 文件名、ZIP 解压、资源路径 | warning 列表，允许继续 build |
| session 过期 | last successful connection >30 days | 重新登录，保留本地数据 |
| 设备超限 | active device count >=3 | admin force logout 或旧设备 logout/expire |
