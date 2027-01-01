# macOS 双实例运行联验 · 2026-12-12

**本地自部署主流程通过。** 同一份 `26.8.2+1` Release 在两套真实隔离实例之间完成 A → B → A。两站都有账户 `20002` 和帖子 `861212000001`。系统浏览器登录、原生评论、退出、最近阅读、通知和故障恢复均按本站生效。实际运行只覆盖 Apple Silicon 上的 macOS 27.0.1。官方服务未开放，发布签名、公证、安装器、macOS 13 实机与 Intel 实机均未验收。[第五批标准](../frontend/client-server-connection-plan.md#dual-instance) · [候选与端口基线](./f4-flutter-native-macos-dual-instance-preparation-2026-12-12.md)

## 候选与隔离

- 使用上述准备记录中的 development 配置，本机 ad-hoc 签名。解包副本可运行，但 LaunchServices 未将临时目录中的副本列为回调处理程序。预检结束后，系统回调使用构建目录下内容相同的 Release。两处应用均通过[候选检查](../../clients/radish.flutter/tool/check-macos-candidate.mjs)，SHA-256 为 `5b8a90d92baa274f71a6208605294d3cca4e3141488957d9852f78aa296310a5`。A 首轮退出后发现同摘要的临时路径进程仍在，先结束该进程，核实无任何 Radish 进程，再开始冷恢复计证。此后只使用构建目录下的 Release。全程未重新编译、改签或切换构建参数。结束后核对应用和封存 ZIP 摘要未变。
- 在本轮独立临时根下为 A、B 各复制四个 .NET 10 宿主的编译输出和受版本控制的配置。禁止继承本地覆盖。两套 `Radish.slnx` 根、SQLite、上传、日志、Data Protection 和签名、加密证书独立。Redis 关闭。每站使用自己的 `RADISH_PUBLIC_URL`、issuer 和 API 验签证书。首次 `apply` 默认跳过开发账户，确认用户表为空后只在临时 DbMigrate 进程设置 `RadishDeployment__Stage=test` 和 `Seed__DeveloperDefaultsEnabled=true`，重跑 `apply`、`doctor` 均成功。主库、Log、Message、Chat、OpenIddict、Hangfire 均在本站临时目录。
- A 使用 Gateway / API / Auth 端口 `5000 / 5100 / 5200`，B 使用 `5500 / 5510 / 5520`。只绑定 localhost。通过既有受信证书访问两个 HTTPS Gateway。两站发现响应均为协议 1，UUID 与准备记录相同，issuer 分别是 `https://localhost:5000/` 和 `https://localhost:5500/`。两站的签名和加密证书指纹各不相同。
- Chrome 独立进程未接管系统外部链接。无凭据探测命中已有普通窗口后立即关闭探测页，未在该窗口访问登录端点。经单独授权，在 Chrome 内建立三份未登录 Google 的专用资料。A、B、返回 A 各用一份。每次先用浏览器禁用端口的无凭据链接确认系统实际打开的资料，再核对登录页端口和回调来源，仅单次允许打开 Radish。没有更改默认浏览器或系统证书信任。

## 原生应用实测

| 场景 | 观察与对账 |
| --- | --- |
| A 登录及参与 | 官方入口显示暂未开放。确认当前服务器为 A，经 Chrome 登录 TestUser，热回调后账号菜单仅提供主页与登出。把 A 的评论通知标为已读，从发现进入同编号帖子，提交 `QA-A-native-26.8.2` 并回读。 |
| A 冷启动 | 退出至进程数为零。只核对 v2 钥匙串项是否存在，未读取其内容。会话存在，尝试已消费。重启后从最近阅读进入 A 正文，A 通知仍为已读。登出后系统浏览器完成本站退出，回到游客。 |
| 输入与切换 | HTTP 地址被拒。HTTPS 指向纯 HTTP 的 5520 端口时提示无法验证证书。正确的 B 地址通过验证，确认保存后当前仍为 A。再核对 B 的 UUID 并确认切换，内容变更为 B，未展示 A 的最近阅读。两个 v2 项均为空。 |
| B 冷回调 | B 的浏览器登录表单打开后关闭应用。确认无进程、无会话，只有对应的待授权项。一次表单输入错误未取得授权。校正测试输入后，仅由来自 5500 的浏览器回调启动 Release。核实新进程路径、B 换码事件及钥匙串变为会话存在、尝试消失。 |
| B 同号数据 | 首次登录未出现 A 的最近阅读。B 通知标题与正文对应 B，评论通知仍未读。同一帖子显示 B 正文和 B 的原始评论。提交 `QA-B-native-26.8.2` 成功。 |
| 启用站点不可用 | 完整退出后只停 B Gateway，A 仍健康。冷启动与再次重试都显示 B 地址、连接失败、重试和重选。期间 A 的 Gateway、API、Auth 三份进程日志行数均未增加。恢复同 UUID 的 B Gateway，点击重试后恢复 B 登录、最近阅读及 B 评论。 |
| 切换保护 | 退出 B 后填入游客发帖标题，关闭编辑框并切到发现。切回 A 时提示草稿。取消后重新编辑，原内容仍在。再次打开确认框后停 A Gateway，明确放弃并切换时复验失败，当前仍是 B，草稿仍能追加输入。恢复 A 后再次确认放弃，回到 A 游客状态，新建帖子的标题为空。 |
| 返回 A | 使用全新的 Chrome 资料再次登录。等待授权期间投递一次带 B issuer 和无关 state 的合成错误回调，未出现新会话，两站换码计数均未增加，A 待授权项仍存在。随后原授权成功。最近阅读打开 A 正文，看到 A 的原生评论且没有 B 的标记，A 评论通知仍已读。最终正常登出。 |

### 数据准备与结果

用测试账户 `20002` 分别通过 `Post/Publish` 发一帖。另在各临时库内按本站已发布帖构造一条固定数字 ID、不同标题与正文的夹具，不修改 API 创建的原帖。账户 `20001` 通过 `Comment/Create` 留下带站点标记的初始评论。两库中相同的是数字 ID，其各自生成的公开字符串 ID 不同。等待通知生成后再用原生应用核对。

| 最终结果 | A | B |
| --- | --- | --- |
| 帖子总数 / 同编号帖的评论数 | 2 / 2 | 2 / 2 |
| 原生账户 `20002` 写入 | 仅 1 条 A 标记 | 仅 1 条 B 标记 |
| 该账户通知 | 1 已读、1 未读 | 2 未读 |
| 未提交测试评论写入数 | 0 | 0 |

偏好中存在两个不同的最近阅读键，各仅含对应站点的标题。最终启用记录是 A，已保存的候选仍是 B。退出时两个 v2 钥匙串项均不存在。

## 证据边界与后续

1. **详情页的未发评论会丢失。** 两站均能复现。登录后进入同编号帖，输入根评论并确认编辑框有内容，点击左上返回。没有丢弃确认，重进后追加字符只剩新输入。与游客发帖切站保护分开处理。[详情页](../../clients/radish.flutter/lib/features/forum/presentation/forum_detail_page.dart)使用默认返回。[评论输入框](../../clients/radish.flutter/lib/features/forum/presentation/forum_detail_comment_section.dart)在组件内部持有文本控制器，离开后随组件释放。后续先确认未提交内容的离开规则，再改交互。
2. **标准元数据路径需要单独评估。** 两个 Gateway 的 `/.well-known/openid-configuration` 均返回 502。[当前路由](../../src/Radish.Gateway/appsettings.json)把未匹配请求交给前端，本轮未启动前端并将该目标隔离到不可用地址。通过本机 Auth 的无凭据请求按本站 Gateway 的转发上下文核对，issuer、授权、换码、退出地址与 S256、响应 iss 能力均正确。原生客户端使用 `/connect/radish-instance` 和固定同源路径。不能据此宣称 Gateway 已提供通用 OIDC 元数据，也不能推断有前端的部署必然返回 502。
3. **验证方式分开记录。** 独立 HTTP 会话按 A → B → A 真实执行授权码与 PKCE、唯一 state 和 iss 校验、换码、刷新、资料与通知读取、退出和会话 Cookie 清理。未在原生应用中强制令牌过期。合成错误回调没有复用真实授权码。未决写入、401 刷新竞态、迟到响应、同域换号和精确的错误回调组合由[运行时切换测试](../../clients/radish.flutter/test/runtime_server_cases.dart)及[认证测试](../../clients/radish.flutter/test/instance_auth_test.dart)覆盖，未在本机网络中人为制造这些时序。只验证 macOS 系统浏览器的登录回流，未做 Web PC / mobile 页面布局验收。
4. **定向回归。** 在 `Clients/radish.flutter` 执行 `flutter test --no-pub`，包含 `native_instance_discovery_test.dart`、`instance_auth_test.dart`、`instance_follow_ups_test.dart`、`platform_services_test.dart`，共 75 项通过。

## 清理

六个宿主正常退出，回环端口无监听。已退出 Radish，恢复原有三项回调注册顺序和默认 Debug 路径。应用偏好已与测试前文件逐字节比对一致。未访问或迁移 v1 凭据，未改开发库、生产配置或信任设置。

经确认在 Chrome 中按名称逐份删除本轮的三个临时资料，复核列表中三者均已消失，原资料窗口仍在。独立 Chrome 测试进程已结束。两站 SQLite、测试上传、临时签名和加密密钥、进程输出与解包副本所在的专用目录已删除并复查。
