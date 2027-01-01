# AnyTLS 管理脚本 (Alpine Linux)

在 Alpine Linux 上部署和管理 [anytls-go](https://github.com/anytls/anytls-go) 服务端的交互式脚本，使用 OpenRC 管理服务。

## 功能

- 安装 / 重装、更新版本、卸载
- 修改端口和密码
- 启动、停止、重启、查看日志
- 生成 `anytls://` 分享链接
- 开机自启，进程异常退出后自动拉起

## 要求

- Alpine Linux（OpenRC），root 用户
- 架构：x86_64 或 aarch64
- 能访问 GitHub

## 使用

将 `anytls.sh` 上传到服务器后执行：

```sh
bash <(wget -qO- https://raw.githubusercontent.com/iiop123/anytls_demo/refs/heads/main/anytls.sh)
```

## 菜单

| 编号 | 功能 |
|---|---|
| 1 | 安装 / 重装 |
| 2 | 更新版本 |
| 3 | 修改端口和密码 |
| 4 | 查看连接信息 |
| 5 | 启动 |
| 6 | 停止 |
| 7 | 重启 |
| 8 | 查看日志（最后 30 行） |
| 9 | 卸载 |
| 0 | 退出 |

默认端口为 `8443`。首次安装时密码随机生成，重装时默认沿用原端口和密码。密码只能包含字母、数字和 `.` `_` `-`。

## 客户端链接

```
anytls://密码@服务器IP:端口/?insecure=1#Anytls-Server
```

- 链接末尾的 `#Anytls-Server` 是节点备注名，导入客户端后用于识别节点，可按需修改。
- 请在防火墙或安全组中放行对应的 TCP 端口。
- NAT 机器需将链接中的端口换成映射后的外部端口。
- 公网 IP 通过 api.ipify.org 获取，失败时请手动替换链接中的“服务器IP”。

## 文件位置

| 路径 | 说明 |
|---|---|
| `/usr/local/bin/anytls-server` | 服务端程序 |
| `/etc/anytls/config` | 端口、密码、版本（仅 root 可读） |
| `/etc/init.d/anytls` | OpenRC 服务脚本 |
| `/var/log/anytls.log` | 日志 |

## 常见问题

- **获取版本号失败**：检查网络；GitHub API 有访问频率限制，可稍后再试。
- **启动失败**：用菜单 8 查看日志，并确认端口未被占用。

## 安全说明

- `insecure=1` 表示客户端不验证服务器证书，存在中间人攻击风险。
- 密码作为启动参数传给服务端，本机其他用户可能通过进程列表看到。
- 请遵守所在地区的法律法规和服务商条款。
