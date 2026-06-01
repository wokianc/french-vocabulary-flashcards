# USER_GUIDE.md

## 你该怎么用这个包

1. 解压。
2. 用 Codex 打开解压后的项目根目录。
3. 先运行：

```bat
python scripts/check_template.py
ECC_MENU.bat setup
ECC_MENU.bat daily
```

4. 把 `PROMPTS.md` 里的启动提示发给 Codex。
5. 后续可以多开 Codex 窗口，让每个窗口只做一个 Wxx/Mxx。

## 文件怎么读

| 文件 | 用途 |
|---|---|
| `AGENTS.md` | Codex 必须遵守的项目规则 |
| `PROJECT_BRIEF.md` | 项目核心事实 |
| `docs/MODULE_INDEX.md` | Wxx/Mxx 功能模块列表 |
| `docs/specs/local_web_admin_server_codex_spec_detailed_v2.md` | Web/Admin/Server 详细需求 |
| `docs/specs/mobile_app_codex_spec_detailed_v2.md` | 手机端详细需求 |
| `docs/worklog/TASKS_INDEX.md` | 当前接力任务 |

## 推荐并行开发

- 窗口 A：W00/W01 本地 Web/Admin 工程和脚本。
- 窗口 B：M00 Flutter 工程骨架。
- 窗口 C：W03 + M01/M02 数据模型对齐。
- 窗口 D：W05/M07 UI design system，防止后续界面跑偏。

## 重要提醒

- 不要让 Codex 只打开 `APP/`，否则它看不到项目规则。
- 不要让多个窗口同时乱改同一模块。
- 遇到互斥需求，让 Codex 先问你。
- 最终发软件给别人时，默认只发 `APP/`。
