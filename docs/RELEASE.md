# docs/RELEASE.md

用途：保存打包、发布、回滚规则。

## 交付默认

- 开发协作：可交付整个项目模板目录。
- 软件交付：默认只交付 `APP/`。
- 第一版是 local-only，不做公网发布。

## 发布前检查

1. 相关 Wxx/Mxx spec 验收标准满足。
2. Web backend tests 通过。
3. Web frontend lint/typecheck/test/build 通过。
4. Flutter analyze/test/build 通过。
5. `python scripts/check_app_clean.py APP` 通过或警告已人工确认。
6. `.env`、密钥、客户数据未进入交付包。
7. 版本说明和变更记录已更新。
8. 回滚/备份方式明确。

## 生产/真实数据操作

删除、迁移、覆盖旧库、恢复备份、公开网络暴露必须得到用户明确授权。
