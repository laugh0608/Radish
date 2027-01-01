# certs

该目录用于存放仓库内置的本地开发证书文件。

## 目录说明

- `dev-auth-cert.pfx` 供本地 Auth 签名和加密，本地 Compose 的 API 也用它验签。有效期、轮换和登录复验见[本地 Auth 开发证书](../docs/guide/authentication.md#local-auth-certificate)。
- `dev-gateway-cert.pfx`：本地 Docker / Compose 联调时 Gateway 对外 `https://localhost:5000` 的开发证书。

## 使用建议

- 仓库内置证书及其私钥和口令均视为公开，仅限隔离的本地开发或本地容器联调。测试与生产部署必须使用独立证书。
- 当前仓库内置开发证书密码统一为 `RadishDevCert123!`，仅供本地联调使用。
- 浏览器访问 `https://localhost:5000` 时若提示证书不受信任，请核对 Gateway 的 HTTPS 证书。Auth 签名和加密证书无需加入系统信任。
- 若证书更新，请同步检查 `appsettings.Local.json` 或相关环境变量配置。
- 测试部署与生产部署所需证书不再写回本目录，而是由容器在挂载目录中按需自动生成并持久化。
