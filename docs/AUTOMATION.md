# docs/AUTOMATION.md

用途：说明自动化脚本和检查入口。

## 根目录 ECC 菜单

| 命令 | 作用 | 何时运行 |
|---|---|---|
| `ECC_MENU.bat setup` | Windows 首次设置：安装/更新 ECC、连接项目、解析当前机器、检查状态 | 第一次用 ECC、换电脑、环境损坏后 |
| `ECC_MENU.bat daily` | Windows 日常预检：解析当前机器并检查项目/ECC 状态 | 开始开发前、交付前、出问题时 |
| `ECC_MENU.bat check` | Windows 只检查项目结构 + ECC 状态 | 需要单独检查时 |
| `ECC_MENU.sh setup/daily/check` | macOS/Linux 对应入口，需要 PowerShell 7+ | 非 Windows 环境 |

## 脚本层入口

| 命令 | 作用 |
|---|---|
| `python scripts/check_template.py` | 模板结构检查 |
| `python scripts/check_app_clean.py APP` | APP 干净检查 |
| `make agent-check` | macOS/Linux/Git Bash 项目检查 |
| `make app-clean-check` | macOS/Linux/Git Bash APP 干净检查 |
| `pwsh ./scripts/check_project_and_ecc.ps1 -ProjectRoot .` | 脚本层 ECC 检查入口；通常优先用 `ECC_MENU` |

## APP 内命令

| 命令 | 作用 |
|---|---|
| `APP/local_web_admin_server/install_local_web_env_robust.bat` | 安装/检查 Web/Admin 依赖 |
| `APP/local_web_admin_server/start_local_web_admin.bat` | W01 完成后应存在；启动 server/admin |
| `flutter analyze/test/build` | M00 后在 `APP/mobile_app` 内运行 |

## 原则

- 脚本只检查或安装依赖，不自动删除用户数据。
- 失败必须输出 failed step 和 log 路径。
- 不把真实密钥写入脚本或日志。
- APP 交付前必须跑干净检查。
