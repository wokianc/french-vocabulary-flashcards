# docs/PRODUCT_EXPERIENCE.md

用途：保存本项目长期产品体验原则。

## Mobile 体验原则

1. 学习页必须紧凑，不浪费屏幕高度。
2. 用户评分动作必须快：按钮固定底部，两行 1-10。
3. 缺图片/音频/例句不能让布局崩；缺音频显示 disabled。
4. 手势不能互相误触；学习过程不应让用户担心状态丢失。
5. 离线学习要可信：明确 pending sync、server offline、session expired。
6. UI 重点是内容，不是装饰。

## Web/Admin 体验原则

1. 管理台是高效工具：信息密度适中，表格清楚。
2. 导入流程必须定位错误，而不是只说失败。
3. 长任务必须有阶段、进度、日志、取消/重试。
4. Build 按钮只在 critical errors 为 0 时可用。
5. Dashboard 永远显示 server status、LAN URL、library version。
6. 用户/设备管理不能显示明文密码。

## 体验检查

| 检查项 | 问题 |
|---|---|
| 入口 | 用户能找到 import/build/study/settings/recovery 吗？ |
| 首次使用 | 空库/未登录/未连接时下一步明确吗？ |
| 处理中 | 导入、构建、下载、同步是否有状态？ |
| 失败 | 是否说明文件/sheet/row/field/下一步？ |
| 数据 | 用户学习状态是否不会被 library 更新覆盖？ |
| 速度 | 高频学习操作是否无弹窗阻碍？ |
| 可恢复 | 删除、组内移除、文本覆盖是否可恢复？ |
