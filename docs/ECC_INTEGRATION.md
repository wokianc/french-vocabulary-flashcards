# docs/ECC_INTEGRATION.md

用途：定义本项目与共享 Codex skills 库、ECC 兼容层的连接、检测、故障排查和使用边界。

> 重要：ECC 是增强层，不是模板本体的硬依赖。模板必须在没有 ECC 时仍能工作；但如果用户明确要求“连接 ECC”，Agent 必须运行连接检查并把结果写入 `docs/ECC_SKILLS_STATUS.md`。

---

## 1. 当前 ECC 入口

根目录入口：

- `ECC_MENU.bat`：Windows 一体化 ECC 菜单，覆盖安装/更新、项目连接、当前机器解析、项目/ECC 检查。
- `ECC_MENU.sh`：macOS/Linux 一体化 ECC 菜单，需要 PowerShell 7+。

注意：`ECC_MENU.bat` / `ECC_MENU.sh` 只管理共享 Codex skills / ECC 集成，不安装 Web/Admin 或 Flutter App 的运行环境。Web/Admin 本地环境使用 `APP/local_web_admin_server/install_local_web_env_robust.bat`；Mobile 使用 Flutter 工具链。

当前 `.sh` 版本复用同一套 `.ps1` ECC 脚本，因此 PowerShell 7+ 是该启动器的实现依赖，不是项目软件运行依赖。若未来要去掉 `pwsh`，需要把 `scripts/common.ps1`、`install_global_ecc_for_codex.ps1`、`link_project_to_ecc.ps1`、`resolve_ecc_for_current_machine.ps1`、`check_project_and_ecc.ps1` 等 ECC 管理逻辑移植为 Bash/Python。

常用命令：

```bat
ECC_MENU.bat setup
ECC_MENU.bat daily
ECC_MENU.bat check
```

```bash
./ECC_MENU.sh setup
./ECC_MENU.sh daily
./ECC_MENU.sh check
```

脚本层：

- `scripts/common.ps1`
- `scripts/install_global_ecc_for_codex.ps1`
- `scripts/update_global_ecc.ps1`（保留脚本层兼容；根目录默认不暴露 BAT）
- `scripts/check_ecc_update.ps1`（保留脚本层兼容；根目录默认不暴露 BAT）
- `scripts/link_project_to_ecc.ps1`
- `scripts/resolve_ecc_for_current_machine.ps1`
- `scripts/check_project_and_ecc.ps1`
- `scripts/ecc-skills-check.cmd`

状态文件：

- `docs/ECC_SKILLS_STATUS.md`
- `.codex-skills-link.json`（共享 Codex skills 库的机器路径注册表，位于项目根目录）
- `.codex-ecc-link.json`（运行连接脚本后生成，位于项目根目录）

---

## 2. 连接标准

只有同时满足下面条件，才算“项目已连接共享 Codex skills / ECC”：

1. 项目根目录存在 `.codex-skills-link.json`。
2. 按 `CODEX_MACHINE_ID`、hostname 或 MAC 地址能匹配当前机器条目。
3. 匹配条目的 `skills_root` 存在，且包含 `AGENTS.md`、`SKILL_REGISTRY.md` 和至少 1 个递归 `SKILL.md`。
4. `%USERPROFILE%\.codex\AGENTS.md` 存在，且包含 ECC 全局规则块。
5. 当前项目根目录存在 `.codex-ecc-link.json`。
6. `docs/ECC_SKILLS_STATUS.md` 中记录最近一次检测状态。
7. `ECC_MENU.bat daily` 或 `ECC_MENU.sh daily` 返回 0；返回 2 代表有警告，返回 1 代表失败。

如果其中任意一项不满足，不能声称“ECC 已完美连接”。只能说“ECC 集成文件已保留，但当前机器未验证通过”。

---

## 3. 推荐安装 / 连接顺序

在 Windows 上完整解压模板后：

1. 运行：`ECC_MENU.bat setup`
2. 之后日常运行：`ECC_MENU.bat daily`
3. 查看：`docs/ECC_SKILLS_STATUS.md`

若全局 ECC 已在其他项目里安装过，也可以运行 `ECC_MENU.bat link` 后再运行 `ECC_MENU.bat daily`。

在 macOS/Linux 上使用：

```bash
./ECC_MENU.sh setup
./ECC_MENU.sh daily
```

---

## 4. Agent 必须遵守

- 新窗口先读 `AGENTS.md`，再读 `docs/ECC_SKILLS_STATUS.md`。
- 使用 skills 前先读 `.codex-skills-link.json`，匹配本机后打开 `<skills_root>/AGENTS.md` 和 `<skills_root>/SKILL_REGISTRY.md`。
- 如果共享 Codex skills 数量大于 0：按任务类型主动使用相关 skill。
- 如果 skills 数量为 0 且用户要求使用 skills：停止并提示用户修复 `.codex-skills-link.json` 或设置 `CODEX_SKILLS_ROOT`。
- 如果 skills 数量为 0 但用户没有要求：继续用本模板完成任务，并把 skills 缺失记为非阻塞风险。
- 项目规则永远优先于通用 ECC skill。
- 不允许把全局 ECC 文档、skills、临时日志复制进 `APP/`。

---

## 5. 故障排查

常见问题：

| 现象 | 可能原因 | 处理 |
|---|---|---|
| skills 数量为 0 | `.codex-skills-link.json` 未匹配本机 / `skills_root` 路径错误 / 共享库缺失 | 修复 `.codex-skills-link.json` 或设置 `CODEX_SKILLS_ROOT` |
| `.codex-skills-link.json` 不存在 | 项目未绑定共享 Codex skills 库 | 添加本机 `id`、hostname、MAC 和 `skills_root` |
| `.codex-ecc-link.json` 不存在 | 没运行项目连接脚本 | 运行 `ECC_MENU.bat link` 或 `ECC_MENU.bat setup` |
| GitHub 检查失败 | 网络 / GitHub 被拦 / 代理问题 | 先用本地 skills；稍后更新 |
| npm install 失败 | Node/npm 不可用或网络失败 | 重新运行安装脚本，检查 Node |
| Codex 看不到 skill | 没打开项目根目录 / 全局 AGENTS 没更新 / 上下文预算不足 | 打开模板根目录，重跑连接检查 |
| APP 里出现 ECC 文件 | 误复制控制文件进软件实体 | 移出 APP，运行 `python scripts/check_app_clean.py APP` |

---

## 6. 安全边界

ECC 安装脚本会访问 GitHub、安装/检查 Git、Node/npm、Codex CLI，并同步 skill 文件到用户目录。运行管理员脚本前，用户应确认：

- 这是自己的开发机或授权环境。
- 不在生产机器或包含高敏 secrets 的环境里盲目运行。
- 能接受安装/更新 Git、Node/npm、Codex CLI 和全局 skills。
- 明白 ECC 是第三方/外部增强资源，项目仍需自行做安全、测试和代码审查。

---

## 7. 完成标准

一次合格的 ECC 连接任务必须留下：

- `.codex-skills-link.json`
- `.codex-ecc-link.json`
- 更新后的 `docs/ECC_SKILLS_STATUS.md`
- `ECC_MENU.bat daily` 或 `ECC_MENU.sh daily` 结果
- 若失败：明确失败原因、阻塞项、下一步用户只需运行的命令
