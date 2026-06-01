# docs/PERFORMANCE.md

用途：保存项目性能目标和优化方法。

## Mobile 目标

- 卡片切换 60fps，动画 260-360ms。
- 预加载后两张卡片图片；不预加载下一张音频。
- 小状态变化不重建整个页面。
- 大词库下 group/progress/search 不明显卡顿。
- 本地 SQLite 查询需索引：user_id、card_key、group_id、updated_at。

## Web/Admin 目标

- Excel 解析和 media scan 有进度、可取消、不卡 UI。
- 大 validation report 支持分页/虚拟滚动/过滤。
- Build library 不阻塞前端；日志可诊断。
- ZIP 解压和 media hashing 控制内存。
- Sync API 对增量数据分页或 since query。

## 性能记录

| ID | 场景 | 基线 | 优化后 | 验证方法 | 状态 |
|---|---|---|---|---|---|
| PERF-001 | mobile card transition | 未实现 | 未实现 | iPhone simulator manual + Flutter performance | draft |
| PERF-002 | validation report 1000+ rows | 未实现 | 未实现 | frontend test/manual | draft |
| PERF-003 | library import 1000+ cards + media | 未实现 | 未实现 | backend fixture benchmark | draft |
