---
maintenance: living
---

# 农场首个经营循环

首批由正式 Web 的 Workbench 进入 `/farm`。用户在自己的地块完成领种、播种、收获和再次播种。配方固定，库存按租户与玩家隔离。牧场暂缓，待社区复访场景与产物用途同时明确再评审。好友协作和 Console 调参均未排期。[农场 / 牧场提案](../planning/community-platform-next-proposals.md#farm)

## 首批规则

| 操作 | 条件与结果 |
| --- | --- |
| 领取种子 | 地块为空且种子库存为零时领取一颗。首轮与断种后的恢复使用同一规则 |
| 播种 | 空地消耗一颗萝卜种。以服务端 UTC 时间起算，五分钟成熟 |
| 收获 | 到达成熟时间后手动收获。两根萝卜入仓，返还一颗种子，地块恢复为空 |

页面展示种子与萝卜库存、当前地块状态和距离成熟的倒计时。浏览器重开后从服务端读取地块和库存，倒计时以服务端时间为基准。收获所得种子可立即用于下一轮。萝卜保存在玩法内库存，暂不消耗。[牧场暂缓与复评条件](../planning/community-platform-next-proposals.md#farm)

## 事务与接口

- Main 有序迁移 `20261207_030_farm_first_loop` 建立地块、库存和流水。地块在第一次成功动作时创建。读取空状态不写入，播种时冻结配方版本、产出、种子返还数和 `ReadyAtUtc`。[迁移入口](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.DbMigrate/FarmSchemaMigration.cs)
- 同一玩家的动作按地块行串行处理，并校验提交时的状态版本。库存更新和动作凭证同事务提交。相同操作标识与请求参数重试时返回原动作凭证及当前农场状态。
- `GET /api/v1/Farm/GetMine` 读取本人状态。`Farm/ClaimSeed`、`Farm/Plant`、`Farm/Harvest` 为同一版本的 POST 动作，接收 UUID `operationId` 和字符串 `expectedRevision`。玩家及租户从会话获取，前端经 `@radish/http` 调用。状态版本过期或地块不满足动作条件时返回 `409`。成熟由服务端比较 UTC 时间判定。
- 农场入口使用正式 Web 登录回流。页面使用共享导航及语义主题变量，并覆盖 PC 与 mobile。

## 验收

SQLite 与 PostgreSQL 验证新建、重复领种、提前收获、并发收获、事务回滚、跨租户及再播种。隔离 Web 从 Workbench 进入并沿实际五分钟窗口完成首轮。移动浏览器复核登录后状态、刷新和继续播种。
