---
maintenance: frozen
---

# Web 与 Console 登录换码超时联验 · 2027-01-01

两个客户端在[共享换码流程](../guide/authentication-service.md#oidc-exchange-timeout)中遇到断流后，都能结束等待。六组 Chromium 实测均可重新授权、返回原页面并访问受保护接口。

## 复现条件

使用 `dev@49bd3533` 和本轮修复后的前端构建分别验证。隔离运行本机 HTTPS Gateway、Auth、API 和临时 SQLite，使用开发测试账号。普通 Web 同源会话保持关闭。桌面视口为 1920 × 1080、DPR 1，移动触控视口为 390 × 844、DPR 3。

在 Gateway 与 Auth 之间仅控制 `POST /connect/token` 的回包。请求交给真实 Auth 处理，首次换码分别暂停响应头、发出成功正文前 4 字节后暂停、模拟 HTTP 400 并暂停错误正文。后续授权正常放行。这样能覆盖服务端已经消费授权码、浏览器却没有拿到完整结果的情形。

修复前，成功正文断流后，桌面 Web 等待 17.104 秒、移动 Console 等待 17.112 秒，回调页仍在等待，均无重新登录按钮。

## 修复后

下表记录从发起换码到 Playwright 观察到按钮可见的时间，包含界面渲染和轮询。共享请求的 15 秒边界由[自动化测试](../../frontend/radish.http/tests/oidcFlow.test.ts)单独核对。

| 客户端 | 视口与语言 | 暂停位置 | 按钮可见 | 重登返回路径 |
| --- | --- | --- | ---: | --- |
| Web | 桌面中文 | 响应头 | 15.351 秒 | `/notifications` |
| Web | 移动英文 | 成功正文 | 15.341 秒 | `/notifications` |
| Web | 移动中文 | 错误正文 | 15.352 秒 | `/notifications` |
| Console | 桌面英文 | 响应头 | 15.360 秒 | `/console/profile` |
| Console | 移动中文 | 成功正文 | 15.361 秒 | `/console/profile` |
| Console | 桌面中文 | 错误正文 | 15.360 秒 | `/console/profile` |

- 超时后浏览器报告 `net::ERR_ABORTED`，地址栏已移除授权参数，本次换码记录已清理，未写入访问令牌或刷新令牌。合法来源仍在，页面显示对应语言的提示和重新登录按钮。
- 点击重新登录，Console 再次确认授权。两端均生成新 `state`、新 PKCE verifier 和新授权码，每个授权码只提交一次。登录成功后消费来源，`GetUserByHttpContext` 均返回 200。
- 自动化测试另覆盖 React Strict Mode 重复挂载、传输忽略取消后旧结果迟到、正常完成后撤销计时。

## 身份回归

`npm run check:identity-impact` 命中官方协议消费者与令牌解析。按[身份回归手册](../guide/identity-claim-regression-playbook.md)完成 Web、Console 后依次验证以下两条路径。

- [AuthFlow.http](../../tests/Radish.Api.Tests/HttpTest/Radish.Api.AuthFlow.http) 的旧授权示例缺少 PKCE，Auth 返回 400（`ID2054`）。补齐 S256 和对应 verifier 后，经 B 节 HTTPS Gateway 换码成功。`userinfo` 身份与登录用户一致，刷新后两种令牌均轮换，新访问令牌访问受保护接口返回 200。
- Scalar 在授权弹窗确认后使用 S256 换码，通过页面发送带 Bearer 的 `GetUserByHttpContext` 请求，返回 200 且业务成功。

`npm run validate:identity` 通过 64 项。`npm run validate:baseline` 通过，前端四个工作区共通过 896 项，后端通过 5,313 项。未配置 PostgreSQL 测试连接，跳过 58 项。未启用 Redis / Valkey 隔离测试，跳过 102 项。未改宿主配置、种子或部署，未另跑 `validate:baseline:host`。

本轮保留 Auth 的安全传输要求和限流设置。结论限于本机 Chromium 桌面与移动视口，未验证 Auth 直连、移动真机或生产环境。
