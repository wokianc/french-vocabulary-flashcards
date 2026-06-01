# docs/PRODUCT_RESEARCH.md

用途：保存产品/UX/竞品/官方规范调研结论。不要堆链接，要转成验收标准。

## 当前调研状态

本项目当前依据用户提供的详细 specs 初始化，尚未进行外部竞品/官方文档调研。Codex 后续在以下场景需要调研并记录：

- Flutter/iOS/Android 权限或最新 API 变化。
- FastAPI/React/Vite/SQLite 推荐实践变化。
- Web drag-and-drop/table/accessibility 复杂交互。
- Windows installer/winget/chocolatey 兼容问题。
- 安全边界、CORS、LAN discovery、mDNS 实现细节。

## Research Register

| Research ID | 日期 | 功能/场景 | 参考来源类型 | 采用结论 | 转成验收标准 | 相关 spec |
|---|---|---|---|---|---|---|
| R-001 | 2026-05-12 | 初始产品规格 | 用户提供 specs | local-only 双端架构；Flutter + FastAPI/React/SQLite | 本模板所有项目文档 | W00-W22/M00-M24 |

## 调研规则

- 优先官方文档、安全标准、成熟开源项目。
- 不复制品牌、素材、闭源代码、专有文案。
- 搜索不可用时必须说明，不得假装已搜索。
- 结论必须写成验收标准或工程约束。
