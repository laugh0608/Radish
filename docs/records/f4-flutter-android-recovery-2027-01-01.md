---
maintenance: frozen
---

# Android 第七批双站联验 · 2027-01-01

[客户端连接](../frontend/client-server-connection-plan.md#android-seventh) · [手机通知面板](../features/notification-center-deepening.md#flutter-notification-layout) · [第六批对照](f4-flutter-android-notification-return-2026-12-22.md)

## 环境与候选

基线为 `dev@3bf6df8f`。使用临时 API 35 arm64 Play Store AVD，16 KB 页。手机 1280 × 2856、480 dpi，平板横屏 2560 × 1600、320 dpi。通过 ADB、UIAutomator、截图、设备日志、宿主记录及 SQLite 交叉核对。保留现有设备和第五批原件。

两站仅监听 `127.0.0.1`。各自使用独立 SQLite、上传、日志、数据保护目录和 OIDC 密钥。以 local 阶段开启开发种子，依次执行 DbMigrate 的 doctor、apply、verify 和 doctor。两台设备均用 `adb reverse` 转发两个 Gateway 端口。站点使用同一临时 CA 签发的 localhost HTTPS 证书，OpenSSL 严格检查通过。两站的原生发现、OIDC 端点、签发方及 JWKS 与各自实例配置、签名公钥一致。

| 站点 | Gateway | API / Auth | 实例 ID |
| --- | --- | --- | --- |
| A | `https://localhost:18500` | 18510 / 18520 | `dd8ae0a0-61aa-49fa-8b64-fe7623a6735d` |
| B | `https://localhost:19500` | 19510 / 19520 | `8f768447-2c97-474b-8de5-5cfa2ca3f8b2` |

所有包均为 `com.radish.client`、`26.8.2+1`，本机 Android Debug 签名的 Release。构建地址为 A，`RADISH_ENVIRONMENT=development`、`RADISH_ALLOW_LOCAL_DEVELOPMENT_CERTIFICATES=false`。专用入口仅在临时工程给 Dart 默认安全上下文加载本轮 CA 公共证书。默认入口不包含该证书。逐包安装后由两台设备从 `pm path` 回读摘要。

| APK | SHA-256 |
| --- | --- |
| [第五批原包](f4-flutter-native-android-dual-instance-2026-12-17.md) | `038b34d7ce2e2aa861b8af96021ccd3913620414ea036e1f21c8051194844d04` |
| 修复前默认入口 | `8773fa972e0d64b3881b4a7571e0b61ac5f64b9ba4022bed3d39dee557d89850` |
| 修复前专用入口 | `43bf2d9fc658dbd7c853c8e80a1a7ea6b6f0b7cbb29cc9d5425423e6c2b97e74` |
| 修复后默认入口 | `522ec33d66e40114fdeabc77399d5291859544764141e24ad157c8ba25d7da61` |
| 修复后专用入口 | `75a74b302b27edb435bddc543f748317a6c0ffeaa8ae9dbc7a66e00c867b1d0e` |

原包通过[三 ABI 核验](../../clients/radish.flutter/tool/check-android-candidate.mjs)。本轮新包仅核验 arm64，已检查非调试 Manifest、签名、16 KB ZIP 对齐、OIDC 与通知入口、CA 差异和引擎与原包一致。仅向隔离工程提供从 Google Maven 取回的 Android Lint 31.11.1 两个缺件 `intellij-core`、`kotlin-compiler`，核对上游摘要、长度及 ZIP 完整性。Gradle 离线执行 `:app:testDebugUnitTest :app:assembleRelease`，JVM 10 项通过，Release Lint 通过，未改依赖或锁文件。

## 默认入口与发现流修复

两台 Chrome 信任临时设备用户凭据区的 CA，均显示两站连接安全。第五批原包和两份默认入口在 A 登录前均提示无法验证当前服务器。手动验证 B 时，原包提示无法验证证书，新版均提示无法建立安全连接。请求没有进入浏览器授权，接收账号的授权码兑换次数未增加。**默认入口仍未通过双站登录验收**，需要两套 Flutter 和 Chrome 共同信任的 HTTPS 站点。

修复前默认包的公开发现流持续加载，两台设备均记录未处理的 `HandshakeException`。在[共享 API 客户端](../../clients/radish.flutter/lib/core/network/radish_api_client.dart)捕获 `TlsException`，先复核实例和会话归属，再交给页面现有失败处理。保留原证书校验，不显示底层诊断，不自动重发。修复后默认包在两台设备均显示“社区发现暂不可用”、安全连接提示和重试按钮。重试仍受阻时能再次结束加载，新进程未见未处理的握手异常。

[回归用例](../../clients/radish.flutter/test/native_instance_discovery_test.dart)以替身传输复现原异常，验证初次失败、重试成功、续页证书异常保留原游标与快照、客户端关闭。修复后 `flutter analyze --no-pub` 无问题，`flutter test --no-pub` 全部 627 项通过。

## 修复后专用包的双站对照

两个站点通过授权码与 PKCE 登录种子账号。接收者 `20002` 通过 `Post/Publish` 发布源帖，只在临时库内复制出同一内部编号 `900000000000000001`、不同公开 ID 的帖子。账号 `20001` 在两站分别通过 `Comment/Create` 发两条评论，确认 Outbox 投递后经 `Comment/Delete` 删除较早一条。两站的 `GetInbox` 均保留删除分组，目标为 `None`、原因是 `Notification.Target.Deleted`。另经 `Post/Like` 点赞 A 站目标帖，产生无评论定位的帖子通知。

| 核对项 | A | B |
| --- | --- | --- |
| 帖子公开 ID | `pst_2b910761cf404feea84511f49e1ad6c5` | `pst_66fa5be6ab8b43d2aeb2ca8a76ae19c5` |
| 有效评论 ID | `2138848455857012736` | `2138848515252551680` |
| 可跳转的评论组 | `2138848521866969088` | `2138848521405595648` |
| 已删评论组 | `2138848521715974144` | `2138848521195880448` |

### A 站面板与来源返回

两端从发现页查看 4 组未读。正常字号下手机、横屏平板的“查看帖子”和“查看评论”均完整，手机系统字体调到 1.6 倍后，两项提示仍可见，时间换行。点击已删评论只读行，面板保留且未写入。手机放大字号打开有效评论，平板打开点赞目标。两端都返回发现页，刷新后交换目标重开。评论详情包含正确的本站公开 ID、评论 ID 和正文，点赞目标只定位帖子。A 的未读从 4 组降到 2 组，B 保持 3 组。已读目标重开未重复写入。

### 退出 A 后验证已保存的 B

手机和平板分别保存 B 的地址和 UUID，保持 A 为当前站点。仅停 B Gateway，A 站 Gateway 日志行数在故障对照期间未变化。两端观测一致。

| 条件 | 重新验证 B 的结果 |
| --- | --- |
| 停服，保留 B 反向转发 | 提示无法建立安全连接，并提示检查服务、网络、域名和证书 |
| 停服，撤下 B 反向转发 | 提示无法连接服务器，请检查网络和地址 |
| 原端口、证书、UUID 和转发恢复 | 验证通过，显示切换按钮。确认后游客只能看见 B 的测试帖 |

两次失败均保留 A 为当前站和已保存的 B 身份，未提供直接切换。第六批专用包在第一种情形中提示无法验证证书，结果按包分开记录。

### B 站与已登录冷启动

两端经 Chrome 登录 B，均看到本站 3 组未读。点已删目标时留在面板。平板先打开有效评论，未读降至 2 组。手机刷新后从已读组重开，两个详情均含 B 的公开 ID、目标评论 ID 和正文，Back 回到发现。平板手动标记已删除评论的分组后仅剩 1 组未读。A 始终保留 2 组未读。

再次仅停 B Gateway。两端手动刷新发现均提示安全连接失败，保留 B 站快照和重试入口。强制停止两台临时设备上的应用并重启，核实进程号均已改变。恢复页仍显示 B 地址。保留转发时提示安全连接失败，撤下转发后重试提示无法连接服务器。A Gateway 在此窗口内无新增日志。恢复原 B 服务与转发，点“重试连接”，均显示 B 身份和原登录会话，未读仍为 1 组。接收者在 B 已兑换的授权码数量保持 3，没有重新登录。

### 切回 A 与写入核对

两台设备退出 B，核对两个地址和实例 ID，确认切回 A。游客列表只展示 A 的测试内容。两端重新登录 A 后均显示 2 组未读，点赞和有效评论已读，已删评论仍未读。全程使用同一份修复后专用包，结束时回读摘要与安装时一致。

| 站点 | 初始 → 最终未读组 | 最终版本 / 组 / 事件 | 详情 / 评论定位 | 单组已读 / 旧接口 |
| --- | --- | --- | --- | --- |
| A | 4 → 2 | 6 / 2 / 2 | 4 / 2 | 2 / 0 |
| B | 3 → 1 | 5 / 1 / 1 | 2 / 2 | 2 / 0 |

版本、组与事件取自 `NotificationInboxState` 并对照逐组未读数。次数按 API 记录中的 `Post/GetById`、`Comment/GetNavigation`、`MarkInboxGroupsAsRead` 与 `MarkAsRead` 分别统计。

## 边界与清理

两端最终退出为游客。移除四条反向转发，停止两台临时 AVD、ADB 和六个宿主。复核 5037、5554–5557 与两站端口均无监听。清理本轮约 7.5 GiB 的独立目录，含临时密钥、测试库、构建工程、APK、工具构件、日志与截图。原有两台 AVD 保留，第五批原包摘要未变。未改宿主机信任或产品信任配置。未验真机、正式签名、外部分发、其他平台或生产站点。
