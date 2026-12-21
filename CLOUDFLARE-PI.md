# Cloudflare 域名隧道给 Pi 用：逐步操作清单（skill 引导版）

> **可选文档**：默认用 opentunnel 即可（见 TUNNEL.md 3D），不需要域名/Cloudflare。只有想要固定子域名时才按本文做。

> 用途：把本机 Pi 网页（及 Magpie / OpenCode）通过 Cloudflare 固定子域名暴露给手机远程访问。
> 全文占位符：`example.com` = 你的域名，`<...>` = 你的值。密码、key、隧道 token 永不写进聊天、仓库、截图。
>
> **skill 引导规则**：agent 一次只推进一个阶段；每阶段做完先跑「验证」，
> 验证通过才进下一阶段；验证失败走该阶段的「不过怎么办」，不要跳步。
> 标 ⛔ 的是停顿点：必须等用户确认/操作后才能继续。
> 涉及登录账号、改 NS、设密码的步骤由用户本人在浏览器操作，agent 只给指令和验证方法，不索要密码。

---

## 阶段 0：前置确认

- [ ] 有一个域名（没有先去注册商买一个便宜的，或用已有域名；子域名不花钱）
- [ ] 有 Cloudflare 账号（免费档够用）
- [ ] Pi 网页本机能打开，知道它的端口 `<PI_WEB_PORT>`
- [ ] 想清楚暴露哪几个：`pi.`（必）/ `magpie.` / `opencode.`（可选）

验证（本机执行）：

```bash
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:<PI_WEB_PORT>/
# 期望：200 / 302 / 401 任一（活着）。000 = Pi 网页没启动，先修本机，不要继续
ss -tlnp | grep <PI_WEB_PORT>   # 确认监听端口和进程对得上
```

不过怎么办：Pi 网页没起就先按 SKILL.md 把 Pi 本机跑通；端口记错就以 `ss` 输出为准。

⛔ 停顿点：确认域名、要暴露的子域名清单，再继续。

## 阶段 1：域名接入 Cloudflare

用户在浏览器操作：

1. 登录 Cloudflare 控制台 → **Add a site** → 输入 `example.com` → 选 **Free** 计划。
2. Cloudflare 扫描现有 DNS 记录，核对一遍（已有网站/邮箱记录别误删，尤其 MX/TXT）。
3. 页面给出两个 Cloudflare NS 地址，形如 `<xxx>.ns.cloudflare.com`，记下来。

验证：控制台里该域名状态为 **Pending**（等 NS 切换），且能看到分配的两个 NS。

不过怎么办：提示域名已在别的 CF 账号 → 用那个账号登录，或先从旧账号移除；扫描出的记录看不懂就截图问 agent（截图别带密码）。

## 阶段 2：改 NS 并等生效

用户在域名注册商后台操作：

1. 找到该域名的 **Nameservers / DNS 服务器** 设置。
2. 改成阶段 1 拿到的两个 Cloudflare NS，保存。不要只加一个，两个都换。
3. 等生效：通常几分钟到几小时，新注册域名可能更久（激活中）。

验证（本机或任意机器执行，每 10–15 分钟查一次）：

```bash
dig +short NS example.com @1.1.1.1
# 期望：返回的两个 NS 都是 *.ns.cloudflare.com，与阶段 1 分配的一致
dig +short NS example.com @8.8.8.8   # 换一个公共 DNS 交叉确认
```

通过标准：两个公共 DNS 都返回 Cloudflare NS，且 CF 控制台域名状态变 **Active**（会收到邮件）。

不过怎么办：超过 24 小时还不是 CF 的 NS → 回注册商确认改的是不是这个域名、有没有保存成功、域名是否被锁定（transfer lock 不影响 NS，clientHold 会）；控制台一直 Pending 但 dig 已是 CF NS → 在 CF 控制台点 **Check nameservers** 手动触发复查。

⛔ 停顿点：NS 未生效前不要做后面的子域名绑定，绑了也不解析。

## 阶段 3：选路线（Tunnel 还是 Worker 反代）

先试路线 A，失败再走路线 B。判断方法：

```bash
# 本机装好 cloudflared 后（阶段 4A 第 1 步），先跑一条临时隧道测出站
cloudflared tunnel --url http://127.0.0.1:<PI_WEB_PORT>
# 能拿到 *.trycloudflare.com 地址且手机能打开 = 出站通，走路线 A
# 日志反复报连不上边缘 / 手机打开 530 = 出站被挡，走路线 B
```

| | 路线 A：Named Tunnel | 路线 B：Worker 反代 |
|---|---|---|
| 原理 | cloudflared 直连 CF，子域名走隧道 | 随机隧道当后端，Worker 把固定域名反代过去 |
| 优点 | 一步到位、WebSocket 原生、不用维护后端地址 | 出站被挡也能用固定域名 |
| 缺点 | 出站 7844 被挡就用不了 | 后端随机地址变了要更新 Worker 变量 |
| 适合 | 大多数家庭宽带/云电脑 | 公司网/受限网络/隧道连不上时 |

## 阶段 4A：Named Tunnel 绑定子域名

本机执行（登录授权由用户在浏览器完成）：

```bash
# 1. 安装 cloudflared（按系统选官方方式），验证
cloudflared --version

# 2. 登录 Cloudflare（输出授权链接，用户浏览器打开选域名确认）
cloudflared tunnel login
# 验证：~/.cloudflared/cert.pem 已生成

# 3. 创建隧道
cloudflared tunnel create home-services
# 验证：输出隧道 UUID；~/.cloudflared/<UUID>.json 存在，chmod 600 它

# 4. 子域名绑到隧道（每个要暴露的服务一条）
cloudflared tunnel route dns home-services pi.example.com
cloudflared tunnel route dns home-services magpie.example.com
cloudflared tunnel route dns home-services opencode.example.com
# 验证：每条输出 Added CNAME；CF 控制台 DNS 页能看到对应 CNAME 记录
```

写 `~/.cloudflared/config.yml`（模板 `examples/cloudflared-config.yml.example`），
ingress 里每个子域名指向对应本机端口，最后一行 404 兜底不能漏。

```bash
# 5. 前台试运行
cloudflared tunnel run home-services
# 验证：日志出现 Registered tunnel connection（至少一条）
```

验证（另开终端）：

```bash
dig +short pi.example.com @1.1.1.1        # 期望返回 CF 的地址（CNAME 链）
curl -s -o /dev/null -w '%{http_code}\n' https://pi.example.com/
# 期望：200/302/401。530 = 隧道没连上；502 = ingress 端口写错或本机服务挂了
```

不过怎么办：530 → 回阶段 3 走路线 B；502 → 对照 `ss -tlnp` 核 ingress 端口；route dns 报记录已存在 → 去 CF DNS 页删掉同名旧记录再重试。

## 阶段 4B：Worker 反代绑定子域名（路线 B）

1. 先起后端随机隧道（Quick Tunnel 或 opentunnel，见 TUNNEL.md 3A/3D），
   拿到后端地址 `https://<随机地址>`。
   验证：手机移动数据打开后端地址，能看到 Pi 登录页。
2. CF 控制台 → **Workers & Pages → Create → Worker**，名字如 `pi-proxy`，部署默认代码后 **Edit code**，
   全选替换为 `examples/cloudflare-worker-proxy.js.example` 的内容，Deploy。
3. Worker → **Settings → Variables and Secrets** 添加：
   - `BACKEND_URL` = 后端地址（Secret 类型）
   - 可选 `BASIC_AUTH_USER` / `BASIC_AUTH_PASS` = 边缘鉴权（Secret 类型）
   验证：变量列表里能看到名字（值不可见是正常的）。
4. Worker → **Settings → Domains & Routes → Add → Custom domain**，填 `pi.example.com`。
   magpie/opencode 各建一个 Worker 重复 2–4（或一个 Worker 按 Host 分流，进阶）。
   验证：自定义域名状态 Active；CF DNS 页出现对应记录。

验证：

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://pi.example.com/
# 期望：200/302/401（开了 Basic Auth 时无凭据应 401）
```

不过怎么办：522/523 → BACKEND_URL 写错或后端隧道已断，先单独打开后端地址确认；
登录提交 403 → 确认 Worker 代码含 Origin 改写（模板已含），且 Pi 的可信域名配置加了 `pi.example.com`（如服务有此项）；
后端地址变了 → 只更新 `BACKEND_URL` Secret，不用改代码。

## 阶段 5：鉴权密码（暴露前必须完成）

顺序不能反：先有鉴权，再让地址被任何人知道。

1. **Pi 网页自身密码**：用户自己定一个固定好记的密码（不要随机串），在 Pi 网页设置里设好。
   注意各服务密码规则不同（如 Magpie 可能要求 ≥16 位），不满足的用加长变体。
   验证：无痕窗口打开 `https://pi.example.com/` → 被要求登录；输错密码进不去；输对能进。
2. **Cloudflare Access 登录墙**（强烈推荐，Pi 能跑命令等于远程 shell）：
   CF 控制台 → **Zero Trust → Access → Applications → Add → Self-hosted**，
   域名填 `pi.example.com`，策略只允许你的邮箱（One-time PIN 验证码即可，免费档够用）。
   magpie/opencode 同样各加一个，或用 `*.example.com` 一条覆盖。
   验证：无痕窗口打开子域名 → 先跳 CF Access 验证页，邮箱验证码通过后才看到 Pi 登录页。
3. **Magpie API key**：如暴露 `magpie.example.com` API，key 要够长；
   验证：`curl -i https://magpie.example.com/v1/models` 无 key 应 401，带 key 应 200。
4. 密码/key 只存密码管理器或本机 chmod 600 文件。

⛔ 停顿点：鉴权验证不过，不要把地址发给任何人，也不要进阶段 6 收藏使用。

## 阶段 6：外网全量验证

手机关 Wi-Fi、用移动数据，逐项打勾：

- [ ] `https://pi.example.com` 打开 → Access 验证 → Pi 登录 → 发一条消息有回复
- [ ] `https://magpie.example.com`（如暴露）打开正常；API 无 key 401 / 带 key 200
- [ ] `https://opencode.example.com`（如暴露）打开并登录成功
- [ ] 实时功能正常（流式输出不断、页面不反复重连）——断流多半是 WebSocket 没透传
- [ ] 三个子域名收藏到手机浏览器/主屏幕

本机交叉验证：

```bash
for d in pi magpie opencode; do
  echo -n "$d: "; curl -s -o /dev/null -w '%{http_code}\n' https://$d.example.com/
done
```

不过怎么办：按 TUNNEL.md 第 8 节排障表按层定位（本机→隧道→DNS→登录），不要全层乱重启。

## 阶段 7：保活与开机自启

按 TUNNEL.md 第 5–6 节做：`scripts/ensure-services.sh` 改配置区 →
systemd timer 每 3 分钟探活自修 → 开机自启 → 静默自修、连续失败才告警。

验证（逐项实测，不要只看配置）：

- [ ] 杀掉 Pi 网页进程 → 3 分钟内自动拉起，`pi.example.com` 恢复
- [ ] 杀掉 cloudflared 进程 → 自动拉起，固定域名不变
- [ ] 整机重启 → 不人工干预，子域名自己恢复
- [ ] 保活日志持续更新（`tail ~/logs/ensure-services.log`）

## 回滚

- 临时关闭暴露：停 cloudflared 进程，或 CF 控制台把 Worker 自定义域名解绑——子域名立刻打不开，本机服务不受影响。
- 彻底撤销：删隧道 `cloudflared tunnel delete home-services`、删 DNS 记录、删 Access 应用、轮换 Pi 密码与 Magpie key（地址曾经公开过就当已泄露处理）。
