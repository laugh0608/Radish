---
maintenance: living
status: partial
statusNote: 已交付项归原专题，牧场与受信插件等待具体场景
---

# 社区功能与平台治理六项提案

初始盘点为 2026-11-21 的 `dev@7232ef65`。本页保留提案去向与复评条件。每项独立评审，顺位见[当前进行中](current.md)，归属见[能力地图](topics.md)。

## 六项提案与首批范围

| 原提案 | 主责与剩余判断 |
| --- | --- |
| [隔夜恢复](#session) | 普通 Web 会话，保留原始反馈与候选实测的差别 |
| [软删除查询](#soft-delete) | 论坛覆盖索引与通知摘要分列，分页总数等待性能依据 |
| [社区徽章](#badges) | 三项贡献规则，补发与自定义另评 |
| [第三方 API Key](#api-keys) | 公开 Wiki 目录，其他端点逐项审查 |
| [农场与牧场](#farm) | 首个经营循环，牧场需满足两项条件 |
| [受信插件](#plugins) | 明确用例、契约与回退方式后再评审 |

<a id="session"></a>

## Token 过期与隔夜恢复

已完成配置核对及正式镜像 7 分钟和 27 分钟的关页重开对照。修复边界与验收矩阵见[隔夜会话排查与验收方案](../features/auth-session-overnight-recovery-plan.md)。[隔离复现记录](../records/auth-session-overnight-default-lifetime-2026-11-21.md)

普通 Web 重开后清除 `/desktop` 新凭据的问题已在 PC 与移动视口完成修复复验。同一资料内两个入口交替刷新，八次受保护读取均匹配各自原账号。正式开关保持关闭。[两入口浏览器复验](../records/auth-session-open-page-upgrade-2026-11-28.md#两入口交替刷新的浏览器复验) · [修复验收矩阵](../features/auth-session-overnight-recovery-plan.md#修复验收)

原始掉线实例与入口不可追溯。隔离结果限定于所测候选，启用正式配置另验。

<a id="soft-delete"></a>

## 软删除 `IsDeleted` 查询效率

2026-12-01 已完成帖子分页与通知收件箱的双库基线。论坛公共区计数覆盖索引通过 Main 有序迁移落地，SQLite 与隔离 PostgreSQL 均验证了迁移、回滚与分页顺序。通知未读摘要的单语句聚合与 SQL 文本复用于 12 月 7 日通过双库正确性和性能验收。[双库基线](../records/soft-delete-query-baseline-2026-12-01.md) · [论坛迁移](../records/forum-count-index-probe-2026-12-01.md#迁移验证) · [通知摘要](../records/notification-inbox-summary-review-2026-12-01.md#summary-sql-reuse-validation)

只有收件箱分页端到端耗时证明总数查询是瓶颈时再立项。复核双库查询计划和索引使用，同时覆盖租户、管理端含删除数据、恢复、唯一约束、页序、迁移锁与回退。

优先看正常分布下的热点 P95 和扫描行数降幅，同时核对写入、删除 / 恢复、索引体积和迁移锁等待。各读路径按双库基线确定验收口径和改动范围。历史归档或硬删除牵涉引用、恢复和留存标准，独立评审。[PostgreSQL 16 部分索引](https://www.postgresql.org/docs/16/indexes-partial.html) · [PostgreSQL 16 建索引](https://www.postgresql.org/docs/16/sql-createindex.html) · [SQLite 部分索引](https://www.sqlite.org/partialindex.html) · [Radish 数据库迁移口径](../guide/database-schema-change-governance.md)

<a id="badges"></a>

## 社区徽章

已交付的规则和验收由[社区贡献徽章专题](../features/community-badges.md)维护。按贡献授予的社区徽章与商城付费装饰分开维护，保留首个公开主题、公开回答被采纳和公开 Wiki 贡献获批三条规则。

首发规则分别以自身启用时间为起点，新授予默认仅本人可见。历史补发待评审预览、批次去重和审计。可重复活动徽章、规则自定义及信任等级联动另行评审。

<a id="api-keys"></a>

## 第三方 API Key 鉴权与 Console 策略

首批已用合成应用完成公开 Wiki 目录试点。扩大到更多端点或接入真实集成方前，按实际使用场景复核用途和生产配置。正式开关默认关闭，详见[试点契约](../features/open-platform.md#第三方-api-key-试点)。

机器身份只在目录策略使用，用户委托沿 OAuth 授权。真实集成前确认使用方、生产入口、额度、凭据轮换和紧急撤销流程。新增资源或端点按独立专题评审。[试点验收](../records/integration-api-key-wiki-catalog-2026-12-07.md) · [设计参考：OWASP REST 安全实践](https://cheatsheetseries.owasp.org/cheatsheets/REST_Security_Cheat_Sheet.html#api-keys)

<a id="farm"></a>

## 农场 / 牧场

[农场专题](../features/farm-first-loop.md)维护领种、播种、成熟、收获和再次播种的规则与[双库及浏览器验收](../records/farm-first-loop-2026-12-07.md)。以下为牧场复评依据。

**服务端约束。** Main 已维护农场地块、玩法库存和动作流水。开始生产时冻结配方版本和 `ReadyAtUtc`，服务端按 UTC 判断成熟。扣除、发放和凭证同事务提交，重复操作按稳定操作键回读。牧场评审时确认栏位、产消记录及清理规则。

**2026-12-12 评审决定暂缓牧场。** 评审设想为一个栏位，首次免费领一只母鸡。一次喂养用掉农场一轮收获的两根萝卜，缺料时回去补种。八小时后手动领取一枚鸡蛋，最多存十枚，领取后才能再喂。这些数值仅供复评，未成为游戏规则。

这条路径给萝卜增加了消耗方式，但鸡蛋入仓后没有用途，定时回来领取也缺少与社区阅读、参与或回应的联系。保留现有农场和库存，继续独立于萝卜币、经验、商城和宠物成长。能同时说明**用户回到社区会参与什么**、**领取后的产物有什么用途**时再评审。无需为此启动生产采集。牧场和插件均不阻塞客户端连接或 F4 收口。

仅在首批获选实施后，用 SQLite 和 PostgreSQL 验证并发重试只扣一次饲料、同批产物只入仓一次。在 PC 和移动浏览器从 Workbench 验证喂养、刷新恢复与领取。通过后结束本批，记录玩法是否可用，实际复访效果待有使用依据再判断。好友互助、排名、活动和商城联动另评。

<a id="plugins"></a>

## 插件系统

**现状和首版切入点。** [现有程序集扫描](https://github.com/laugh0608/Radish/blob/dev/Radish.Common/CoreTool/RuntimeExtension.cs)服务于项目程序集识别，没有插件兼容契约、部署生命周期或独立信任边界。建议以一个可部署、可停用的受信扩展试点验证规则，例如为 Console 增加一项只读运营摘要导出。只有明确使用方、具体扩展点、内建能力无法满足的需求及停用回退方式后，才评审首个受信插件的接口。没有合适场景时保留提案。社区徽章和农场可以独立交付。

| 切片 | 设计与验收 |
| --- | --- |
| 扩展契约 | 由宿主定义一个版本化扩展点、输入输出 DTO、错误语义、权限和资源上限。Manifest 登记插件 ID、版本、宿主兼容范围、摘要、依赖、配置 schema 和扩展点。Console 可见插件来源、有效状态和失败原因。版本不兼容、身份重复或配置错误须有明确结果。 |
| 部署与生命周期 | 首版插件随已审核的部署产物提供，实例管理员在预先允许的清单中配置启停，重启重读配置。区分期望状态和实际生效状态，安装包、配置和升级历史可追溯。初始化出错时内建功能可运行，单插件失败可隔离到该扩展点；在受信进程内测试异常隔离与回滚，不对进程崩溃给出隔离承诺。 |
| 进程外第三方扩展 | 若要运行非信任作者的代码，独立评审操作系统或容器隔离、受限身份、网络、文件系统、资源限额、签名验证和快速停用。扩展通过窄 RPC 或已授权公开 API 访问业务能力；评审调用超时、密钥撤销、租户隔离和故障降级后再对外开放。 |

同进程装载视同授予宿主代码权限，程序集隔离只解决依赖冲突。首版不向浏览器直发插件脚本，不让插件自行写宿主表或执行任意 migration。若扩展需要业务写入，通过明确授权的宿主 Service 接口提供，插件数据的版本、备份和停用后保留分别确认。评审决定首个扩展点、受信发行者、启停语义和多实例一致性要求。[.NET 插件与信任边界](https://learn.microsoft.com/en-us/dotnet/core/tutorials/creating-app-with-plugin-support)
