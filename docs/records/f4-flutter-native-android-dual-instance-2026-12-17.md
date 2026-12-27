# Android 第五批 · 双实例验收 · 2026-12-17

[客户端连接规划](../frontend/client-server-connection-plan.md#android-dual-instance) · [移动端交接](../guide/flutter-mobile-handoff.md)

## 候选与测试范围

本轮核对 `dev@b64eac2f` 的 Android 运行时切换。第二批 `699c5fed` 增加候选验证与保存，第三批 `f54a8e95` 隔离实例认证，第四批 `b64eac2f` 接通切换、通知与草稿保护。既有 P6 双 AVD 结论仅覆盖当时的 UI。

**结论**　原包在两台 AVD 上均未通过本机证书校验，双实例验收保持未通过。经单独授权，加载本轮 CA 的专用包在手机和平板上均完成 A → B → A，发现帖子评论通知无法跳转。两份 APK 的结果分别记录。

构建使用 Flutter 3.44.0、Dart 3.12.0、Android Studio JBR 和 Gradle 8.14。构建参数为 `RADISH_ENVIRONMENT=development`、`RADISH_GATEWAY_BASE_URL=https://localhost:18500`、`RADISH_ALLOW_LOCAL_DEVELOPMENT_CERTIFICATES=false`。保留历史本机签名方式，未配置正式签名。构建提示 Kotlin 插件兼容性、SDK XML 版本和 Gradle 弃用警告。

连接相关的四个 Flutter 测试文件共 114 项通过，Android JVM 10 项通过。DbMigrate、Gateway、Api、Auth 使用 .NET 10.0.300 和 `--no-restore` 构建，均为零警告、零错误。

### 未改动入口的本机候选

在既有 Gradle 配置上执行 `:app:testDebugUnitTest :app:assembleRelease`，完成 Release Lint、R8、打包与签名。离线缓存缺少 Release 引擎，普通下载持续低速。按锁定的 Flutter 引擎 `4c525dac` 和 Android Lint `31.11.1` 从官方源分段取回三个引擎包与两个 Lint 组件。按上游长度和摘要逐个核对，ZIP 完整性通过。本轮临时 Gradle 仓库只匹配这五个精确版本，未改项目依赖或锁文件。

| 项目 | 候选实测 |
| --- | --- |
| 标识 | `com.radish.client`，Radish，`26.8.2+1`，minSdk 24、targetSdk 36、compileSdk 36 |
| APK | `artifacts/native-connection/Radish-26.8.2-android-local-038b34d7ce2e.apk`，83,884,863 字节，仅本机忽略目录留存 |
| SHA-256 | `038b34d7ce2e2aa861b8af96021ccd3913620414ea036e1f21c8051194844d04` |
| 签名 | Android Debug，APK v2 单签名，证书 SHA-256 为 `5ae439a542a520b5baea7f4d969e9757f4c22b5714eaa7ec6255ae68a7474471`。不具备正式分发资格 |
| Manifest | 不可调试，禁止备份，网络权限存在，MainActivity 使用 singleTop，`radish://oidc` 交给原生入口，Flutter 默认深链分发关闭 |
| 安装 | 两台 AVD 上均从 `pm path` 定位安装后的 APK 并回读 SHA-256，与上面一致 |

[只读核验脚本](../../clients/radish.flutter/tool/check-android-candidate.mjs)还检查 16 KB ZIP 对齐、三种 ABI 的引擎及 AOT 入口标记。传入 Debug 包、错误摘要、错误端口或截断端口均被拒绝。AOT 字符串仅作辅助，不能证明设备实际请求的目标。复核时设好 JBR 的 `JAVA_HOME`，在仓库根目录执行下列命令。

```bash
ANDROID_BUILD_TOOLS="$ANDROID_HOME/build-tools/37.0.0" node Clients/radish.flutter/tool/check-android-candidate.mjs \
  artifacts/native-connection/Radish-26.8.2-android-local-038b34d7ce2e.apk \
  https://localhost:18500 038b34d7ce2e2aa861b8af96021ccd3913620414ea036e1f21c8051194844d04
```

**原包验收受阻。** 两台设备均展示 A 地址。确认在 A 登录时客户端提示无法验证当前服务器，未打开授权页面。主动提交 B 地址时均提示无法验证证书。两站的测试用户换码计数保持不变。Android 用户凭据区中的本轮 CA 没有使原包通过发现。该结果只针对这套本机证书和设备，不能外推至已具备系统信任链的站点。

## 隔离环境

本机预检可用空间 338 GiB。使用已有 API 35 arm64 16 KB 系统镜像，新建两份独立 AVD。手机 1280 × 2856、480 dpi，平板竖屏 1600 × 2560、320 dpi。两者均通过 `adb reverse` 连接两个 HTTPS Gateway。原有两台手机 AVD 没有参与。5000 端口保留给原进程。

| 站点 | Gateway 与 issuer | API / Auth 回环端口 | 实例 UUID |
| --- | --- | --- | --- |
| A | `https://localhost:18500/` | 18510 / 18520 | `a9d5183d-a1c9-41db-9393-65ba2747acfa` |
| B | `https://localhost:19500/` | 19510 / 19520 | `71350e59-8b9d-49d8-87df-341a881a78bd` |

两站分别复制构建与受版本控制的配置，不使用本地覆盖。各自独立的解决方案根、SQLite、上传、日志、Data Protection、签名与加密证书，关闭 Redis。首次 `doctor` 确认新库未创建，仅对临时库以 test 阶段开启开发种子执行 `apply`、`verify` 和再次 `doctor`。两个站点全部通过。沙盒内第一组宿主未能监听，逐个核对进程及工作目录后停止，宿主机复跑只监听表中六个回环端口。

临时 CA 仅用于测试进程与两台临时 AVD 的用户凭据区。首次严格校验指出叶证书缺少颁发者密钥标识。补齐 AKI 和 SKI 后重新签发，重启两站 Gateway，OpenSSL 严格验证证书链及 localhost 主机名通过。两台 Chrome 均显示两站连接安全，实例发现的 UUID、issuer 与上表一致。标准 OIDC 元数据和 JWKS 分站读取成功。浏览器与 Flutter 的信任结果分开判定。

两站各使用临时种子账户 `20002` 通过授权码和 PKCE 登录并发布源帖。A 站准备时空标签与普通账户新建标签分别被拒，确认均未落库后改用已有标签。仅在本站临时库复制源帖构造同编号帖 `900000000000000001`，两个公开字符串 ID 独立。标题分别为 `P5-A ONLY` 与 `P5-B ONLY`，正文和初始评论都有本站标记。账户 `20001` 经 API 评论后，两站分别确认 `20002` 有一条未读帖子评论通知。

## 验收专用包

确认原包受阻后，从同一提交导出临时工程，单独增加 Dart 入口。该入口通过 `SecurityContext.defaultContext.setTrustedCertificatesBytes` 加载本轮 CA 的公开证书，再调用原入口。保留证书链和主机名校验，浏览器未跳过警告。未改仓库内的产品代码、Android 信任配置或 Mac 系统信任。

专用包同为 Release、同版本及签名证书，SHA-256 为 `feeb3c0e74ce7c5a96595f3bc20c337b8cf42e4e63c21cf313a2cfe4902b8a99`。三种 ABI 仅在专用包中检出本轮 CA 标记。两台 AVD 均回读安装摘要，切换期间未重新打包或安装。

### 手机和平板实测

| 操作 | 两端观测与服务端核对 |
| --- | --- |
| A 站登录与写入 | 确认地址和 UUID 后进入 Chrome，通过 `radish-client` 授权回到原生应用。两端看到 A 的评论通知，平板显式标记已读。A 库变为已读，B 库保持未读。从发现页进入 A 的同编号帖，每台提交一条评论 |
| A → B | 两端退出 A，检查 Chrome 站点数据均为 0 B。游客先验证和保存 B，再确认切换。首页只显示 B 的测试内容，重新登录后没有 A 的继续阅读入口。B 通知仍未读。两端各向 B 的同编号帖提交一条评论 |
| B 故障与重建 | 两端强制停止应用，仅停止 B 的 Gateway，再次启动应用，进程号均变化。恢复页保留 B，提供重试与重选。平板重选页的 B 须重新验证，返回后仍停在恢复页。故障窗口内 A 的 Gateway、Api、Auth 日志行数分别保持 677、364、835 |
| B 恢复 | 用原端口、证书和 UUID 恢复 B，点重试直接恢复 B 的登录状态，换码计数不变。继续阅读指向 B 的公开 ID，显示 3 / 3 条根评论。退出 B 后两端浏览器站点数据均为 0 B |
| B → A | 两端均在 B 输入未发布的发帖草稿。切回构建站点时列出两个地址、UUID 和放弃草稿提示。取消后重开发帖仍有原文，确认放弃后以游客进入 A，发帖框为空。两库均未出现草稿帖 |
| 再次登录 A | 切回后两台模拟器进程退出。以原临时数据盘冷启动并恢复转发，重新核对 APK 摘要，两端均为 A 站游客。独立登录后通知已读，继续阅读指向 A 的公开 ID，显示 3 / 3 条根评论。最后两端均退出为游客 |

**写入核对。** 两库各有两帖。目标帖均含一条初始评论和两条设备评论。A 只有 `P5-A-Phone`、`P5-A-Tablet` 两条设备评论，B 只有对应的 B 标记，各出现一次。设备流程结束时，账户 `20002` 在 A、B 兑换的授权码分别从准备后的 3、1 增至 7、3。Auth 分别完成 4、2 次退出。两站使用同一主机名的不同端口。本轮按顺序退出，并核对每次登录表单与地址，未验证并行浏览器会话。

**故障提示。** 保留反向转发而 B 无监听时，客户端提示证书无法验证。在手机撤下 B 的转发后重试，提示连接失败，再恢复转发。[发现客户端](../../clients/radish.flutter/lib/core/network/native_instance_discovery.dart)将所有 `TlsException` 归入证书错误。两次都没有切回 A。该现象只说明本次转发路径下提示存在歧义，不能据此认定证书失效。

### 帖子评论通知仅可阅读和标记已读

两台设备在两站看到的 `PostCommented` 通知均显示只读。点击 A 站通知未进入详情。上述评论从发现页进入，未覆盖通知回流。设备退出后，另用临时账户在每站各登录一次，对比相同收件人的两份 HTTP 响应。此时两站换码计数为 8、4，已读状态不变。

| 核对项 | A | B |
| --- | --- | --- |
| `GetNotificationList` | `voNotification.voExtData` 为空 | 同左 |
| `GetInbox` | `voTarget.voKind=ForumPost`，公开 ID 尾段 `fef98834`，含评论 ID | 同类型，公开 ID 尾段 `77dec837`，含独立评论 ID |

[Flutter 通知仓库](../../clients/radish.flutter/lib/features/notifications/data/notification_repository.dart)只从旧列表的 `voExtData` 读取 `app=forum`、帖子 ID 与可选评论 ID。[服务端](../../src/Radish.Service/NotificationService.cs)旧映射直接取历史 `ExtData`，新收件箱才解析结构化目标。[通知专题](../features/notification-center-deepening.md#flutter-forum-target)规定新生产者停止写导航 JSON。建议 Flutter 采用已解析的收件箱目标，兼容范围待确认。不可从业务编号猜目标或跨站拼链接。

## 清理和剩余验收

移除两台临时 AVD 上的四条转发，停止两台模拟器、本轮 ADB 和六个宿主。复核 5037、5554–5557 和表中六个服务端口均无监听。删除本轮专用目录和其中的 AVD、临时库、密钥、浏览器数据、截图、构建副本及专用包，确认目录不存在。保留原包和常规构建缓存。未操作已有 AVD、开发库或生产环境。

原包须在 Flutter 与浏览器均信任的两套 HTTPS 入口上复验。另需使用真实评论通知核对详情定位、返回与不可用目标。授权过程中进程被回收、硬件级 Keystore、真机、正式签名、官方服务和对外分发均未在本轮验收。
