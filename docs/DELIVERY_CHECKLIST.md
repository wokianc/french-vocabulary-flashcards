# docs/DELIVERY_CHECKLIST.md

用途：交付、打包、发给别人前检查。

## 开发协作包交付

- [ ] 根目录文档齐全：`AGENTS.md`、`PROJECT_BRIEF.md`、`docs/MODULE_INDEX.md`、两个 spec。
- [ ] `python scripts/check_template.py` 或 `python scripts/check_template.py` 已运行。
- [ ] 不包含 `.codex-ecc-link.json` 以外的个人机器绝对路径；真实密钥不得出现。
- [ ] `APP/` 内只含软件相关文件。

## 软件 APP 交付

- [ ] 默认只交付 `APP/`，除非用户明确要整个模板。
- [ ] `python scripts/check_app_clean.py APP` 已运行。
- [ ] Web backend tests 通过。
- [ ] Web frontend lint/typecheck/test/build 通过。
- [ ] Flutter analyze/test/build 通过。
- [ ] 无真实 `.env` / 密钥 / token / 私钥。
- [ ] 无 AI 文档 / TASK / 长日志 / 临时脚本。
- [ ] 版本说明清楚。
- [ ] 已知风险和未验证项已说明。

## 交付报告模板

见 `docs/delivery/_DELIVERY_REPORT_TEMPLATE.md`。
