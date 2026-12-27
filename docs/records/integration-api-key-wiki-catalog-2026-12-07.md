# 第三方 API Key 公开 Wiki 目录试点验收

2026-12-07，在 `dev@6c97c43a` 上实现首个机器只读接口 `GET /api/v1/Integration/WikiCatalog`，以合成应用验证作用域、凭据生命周期和应用级限额。[试点契约](../features/open-platform.md#第三方-api-key-试点)

## 自动化

- SQLite 定向回归 22 项通过，覆盖 OpenIddict 权威状态、公开读取、密钥生命周期、并发额度、转发信任、机器身份和开启正文记录时的审计排除。
- PostgreSQL 17.10 ARM64 集成用例通过，覆盖 Main 迁移重入、轮换重叠、授权失效和共享 PostgreSQL 的按应用并发计数。
- 解决方案严格构建、Console 构建、类型检查、权限扫描与 Console 测试 143 项通过。现有 Hangfire 权限提示和 Console 分包体积提示继续保留。

## 隔离 Gateway

- 临时 SQLite 的 `doctor / apply / verify` 均通过。PC Console `1920×1080` 启用合成应用授权、签发密钥并关闭一次性展示。签发和轮换响应均带 `no-store`。
- 机器目录实测返回公开文档元数据，合成私有和跨租户文档不可见。请求缺少密钥返回 `401`，轮换重叠期两把密钥均可用，旧密钥撤销后立即返回 `401`，有效密钥达到额度时返回 `429` 与 `Retry-After`。停用授权后余下密钥返回 `403`。
- 移动 Console `390×844 @ DPR 3` 完成签发、关闭一次性展示和撤销。机器凭据访问 Console 策略返回 `401`，明文入口探测被拒绝。扫描隔离宿主日志、SQLite 数据库和 WAL，未发现本次移动签发密钥明文。
- 五个隔离 Web 服务、临时证书和数据库均已清理，PostgreSQL 临时库、容器和监听已回收。正式配置默认关闭。
