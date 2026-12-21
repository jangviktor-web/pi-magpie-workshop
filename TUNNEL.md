# 开隧道 + 保活全流程：手机远程访问 Pi / Magpie / OpenCode

> 目标：服务跑在家里/云电脑上，手机在外面也能打开；机器重启、进程掉线、隧道断开后自动恢复，不用人工盯。
> 本文全部是占位符：`example.com` 换成你自己的域名，`<...>` 换成你的值。密码、密钥、隧道 token 永不写进仓库、聊天和截图。
> **默认方案：opentunnel 随机隧道**，装好就能用，不需要域名、不需要 Cloudflare 账号。
> **可选方案：Cloudflare 固定域名**（`CLOUDFLARE-PI.md`），只有想要固定子域名/Access 登录墙时才做；没有域名就跳过，不影响 Pi 使用。

## 先选方案：问答式引导（agent 照此逐题问用户，不要跳题）

> 给引导者（人或 agent）：按顺序问下面 5 题，每题等用户回答再下一题。
> 用户答不上来就用括号里的默认。选完方案后，只走对应那条清单，
> 其他方案的步骤不要塞给用户。每步做完让用户回「好了」或贴验证输出，
> 验证不过停在该步排障，不要往下走。涉及登录/改 DNS/设密码的步骤
> 由用户本人操作，引导者只给指令和验证方法。

**Q1. 你要在外面访问什么？**（可多选）
- A. Pi 网页（手机上指挥 Pi 干活）→ 风险最高，鉴权必须先做（第 2 节）
- B. Magpie 网页/API（看额度、给脚本调用）
- C. OpenCode 网页
- D. 还没装好服务 → 先回 SKILL.md/MAGPIE.md 把本机跑通，隧道最后再开

**Q2. 你有自己的域名吗？愿意为了固定地址折腾域名吗？**
- A. 没有 / 不想折腾 → **opentunnel 默认方案**（清单甲），问答到此结束，直接开工
- B. 有域名，想要 `pi.你的域名` 这种固定地址 → 继续 Q3
- C. 没有域名但想要固定地址 → 先说明要注册域名并托管到 Cloudflare
  （可选模块 CLOUDFLARE-PI.md），用户确认愿意再继续 Q3；
  不愿意就回 A 走 opentunnel

**Q3. 你的机器出站网络能连 Cloudflare 隧道端口吗？**（不知道就选 C）
- A. 能 / 以前 Named Tunnel 跑通过 → **Cloudflare Named Tunnel**（清单乙）
- B. 不能 / 以前出现过 530 → **Worker 反代**（清单丙）：后端用 opentunnel，
  固定域名由 Worker 反代过去
- C. 不知道 → 先按清单乙试，出现 530 再切清单丙（域名绑定不用重做）

**Q4. 只给你自己用，手机能常开 VPN 吗？**
- A. 能，且只给自己 → 可选 **Tailscale**（清单丁），不暴露公网最安全；
  但分享链接给别人不方便，确认接受再选
- B. 不能 / 要分享 → 回到 Q2 的选择

**Q5. 你有自己的 VPS 吗？**
- A. 有且想完全自控 → **VPS + frp/反代**（清单戊）
- B. 没有 → 忽略本题，按前面选择走

### 清单甲：opentunnel（默认，免域名）

1. 本机服务探活通、密码已设（第 0、2 节）→ 用户回验证状态码
2. 按 opentunnel 官方说明安装客户端 → 验证：客户端能输出版本号/帮助
3. 指向本机端口启动隧道 → 拿到随机地址，写进本机文件（chmod 600）
4. 手机关 Wi-Fi 用移动数据打开地址 → 应看到登录页，输密码能进
5. 把地址收藏到手机；告知用户：地址重启可能变，变了重跑第 3 步拿新地址
6. 需要长期稳定 → 装保活（第 5、6 节），验收清单第 9 节逐项过

### 清单乙：Cloudflare Named Tunnel（可选，固定域名）

1. 前置确认：域名已托管 Cloudflare，`dig +short NS 你的域名` 有结果
   → 没结果停在这里等生效，不要往下
2. 本机服务探活通、密码已设（第 0、2 节）
3. 装 cloudflared → `cloudflared --version` 验证
4. `cloudflared tunnel login`（用户本人在浏览器授权选域名）
5. `cloudflared tunnel create <名字>` → 记 UUID，凭据文件 chmod 600
6. 每个服务一条 `cloudflared tunnel route dns <名字> <子域名>`
7. 写 `~/.cloudflared/config.yml`（模板 examples/），ingress 一服务一条，
   兜底 404 必须有
8. 前台 `cloudflared tunnel run <名字>` → 手机移动数据逐个子域名验证：
   未登录被挡、登录能进、API 无 key 401 带 key 200
9. 出现 530 → 切清单丙；全通 → 装系统服务+保活（第 5、6 节）→ 验收第 9 节
10. 可选加固：Cloudflare Access 登录墙（CLOUDFLARE-PI.md 对应阶段）

### 清单丙：Worker 反代（可选，Named Tunnel 连不上时）

1. 先按清单甲把 opentunnel 后端跑通，手机能打开随机地址
2. Cloudflare 控制台新建 Worker，粘贴 examples 模板代码
3. Worker 变量设 `BACKEND_URL=<随机地址>`；要 Basic Auth 再加两个 Secret
4. Worker 绑定自定义域名（每服务一个子域名）
5. 手机移动数据打开固定域名验证登录；登录提交 403 先查 Origin 改写
6. 告知用户：后端随机地址变了要更新 `BACKEND_URL`，
   保活脚本要能检测并提醒（第 5 节）→ 装保活 → 验收第 9 节

### 清单丁：Tailscale（只给自己）

1. 机器和手机都装 Tailscale，登录同一账号
2. 手机开 VPN 后用机器的 Tailscale IP/域名+端口访问服务
3. 服务仍要设密码（VPN 不是鉴权替代品）；验证同清单甲第 4 步
4. 保活同第 5、6 节（隧道层换成 Tailscale 进程探活）

### 清单戊：VPS + frp/反代（有 VPS 才选）

1. VPS 上装 frps 或反代（Caddy/Nginx），域名解析到 VPS
2. 本机装 frpc，把 Pi/Magpie/OpenCode 端口分别映射，token 设强随机
3. VPS 侧开 HTTPS（反代自动证书），服务自身密码照设
4. 手机移动数据验证 → 保活（frpc 进程探活+开机自启）→ 验收第 9 节

选完方案后，后文第 1 节方案对比供查阅，第 3 节是各方案的详细命令版，
与上面清单对应使用；第 5–10 节保活/验收/安全对所有方案通用。

## 0. 为什么开隧道

Pi 网页、Magpie 网关、OpenCode 网页默认只监听本机（`127.0.0.1`）。手机不在同一局域网时打不开。开隧道 = 让本机主动向外建立一条加密连接，把公网地址的请求转发回本机端口，不需要在路由器开端口、也不需要公网 IP。

三个服务是三个不同的面，分开暴露、分开鉴权，不要混在一个端口里：

| 服务 | 本机地址（示例） | 公网子域名（示例） | 谁能用 | 风险等级 |
|---|---|---|---|---|
| Pi 网页 | `http://127.0.0.1:<PI_WEB_PORT>` | `pi.example.com` | 只有你 | **最高**：能跑命令，等于远程 shell |
| Magpie 网关 API | `http://127.0.0.1:3425` | `magpie.example.com` | 你的客户端/脚本 | 高：拿到 key 就能烧你的免费额度 |
| Magpie 网页 | `http://127.0.0.1:3426` | 同上或单独子域名 | 只有你 | 高：能改 provider 配置 |
| OpenCode 网页 | `http://127.0.0.1:<OPENCODE_PORT>` | `opencode.example.com` | 只有你 | **最高**：同样能跑命令 |

先确认每个服务实际监听的端口，不要猜：

```bash
ss -tlnp | grep -E 'pi|magpie|opencode'   # 或直接看全部监听端口
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:<PORT>/
# 200 = 活；401/302 = 活且要登录（正常）；000 = 没启动，先修本机再开隧道
```

**铁律**：本机没通之前不要开隧道。隧道只转发，不修服务。本地 000 时公网必然 502，只会误判成隧道问题。

## 1. 方案对比（先选，再动手）

| 方案 | 地址 | 需要什么 | 优点 | 缺点 | 适合 |
|---|---|---|---|---|---|
| Cloudflare Quick Tunnel | 随机 `*.trycloudflare.com`，每次重启变 | 只装 `cloudflared` | 零配置、5 分钟验证 | 地址不固定、不能收藏；官方定位是测试用 | 先验证链路、临时分享 |
| Cloudflare Named Tunnel（可选） | 固定子域名 | Cloudflare 账号 + 一个托管在 CF 的域名 | 固定地址、免费、可加 Access 登录墙 | 本机出站要能连 CF 隧道端口（7844）；被挡就连不上（530） | 想要固定域名时再选 |
| Worker 反代到隧道后端 | 固定子域名 | CF 账号 + 域名 + 一条已有隧道地址 | Named Tunnel 连不上时的替代；域名固定 | 多一跳；后端随机地址变了要更新 Worker 变量；要处理 Host/Origin 头 | Named Tunnel 被挡时 |
| **opentunnel 等反向隧道工具（默认）** | 随机地址（部分可固定） | 装对应客户端 | 简单、免域名免账号、常能穿透 CF 连不上的网络 | 地址随机、服务商可用性自负 | **默认首选，先用这个** |
| Tailscale / Headscale | 私有 IP/域名 | 每台设备装客户端 | 不暴露公网，最安全 | 手机要常开 VPN；分享给别人不方便 | 只给自己用、能接受 VPN |
| 自有 VPS + frp/反代 | 固定域名 | 一台 VPS | 完全自控 | 要钱要维护 | 已有 VPS 的人 |

推荐组合：**先 opentunnel 默认跑通**，够用就停在这里；想要固定域名再可选加 Cloudflare（Named Tunnel，连不上换 Worker 反代），opentunnel 留作后端/备用。只给自己用且手机能常开 VPN 的，优先 Tailscale。

## 2. 鉴权先行（开隧道之前做完）

隧道一开，地址就是公网可达的。子域名再难猜也不是鉴权。顺序不能反：

1. **每个服务先设好自己的密码/key**，未登录访问必须被挡（401 或跳登录页）。本地先验证：无痕窗口打开 `http://127.0.0.1:<PORT>/` 应被要求登录。
2. **用你自己定的固定密码**，不要随机 token——随机串你记不住，下次又要回来问。注意各服务密码规则不同（如有的要求 ≥16 位），不满足的那个用加长变体，提前想好，不要事后改来改去。
3. 密码只存两处：密码管理器，或本机 `chmod 600` 的文件。不进 git、不进聊天、不进截图。
4. **再加一层边缘鉴权**（可选，尤其 Pi/OpenCode）：Cloudflare Access（Zero Trust 免费档）给子域名加邮箱验证码/SSO 登录墙，陌生人连登录页都看不到。Worker 反代方案可在 Worker 里加 Basic Auth（见 `examples/cloudflare-worker-proxy.js.example`，凭据放 Worker Secret，不写代码里）。
5. Magpie API 子域名如果只给自己脚本用，考虑只暴露网页、不暴露 API；必须暴露时 key 要够长，且不要把带 key 的地址发给任何人。

## 3. 一步一步开隧道

### 3A. Quick Tunnel（先验证，5 分钟）

```bash
# 安装 cloudflared（按你的系统选官方方式，装完验证）
cloudflared --version

# 把本机端口映射成随机公网地址（前台运行，Ctrl+C 断开）
cloudflared tunnel --url http://127.0.0.1:<PI_WEB_PORT>
# 输出里找 https://<随机词>.trycloudflare.com
```

手机用移动数据（关 Wi-Fi，排除局域网假通）打开该地址：应看到登录页，输密码能进 = 链路通。验证完就可以做固定域名了；Quick Tunnel 地址重启即变，不要收藏、不要写进任何配置当长期地址。

### 3B. Named Tunnel（可选：固定域名）

前置：域名已托管到 Cloudflare（NS 指向 CF 且生效）。新注册域名可能要等激活/DNS 生效，期间加站或改 NS 卡住多半是等生效，先用 `dig +short NS example.com` 确认。

```bash
# 1. 登录（浏览器授权，选你的域名）
cloudflared tunnel login

# 2. 创建隧道（名字随便起，如 home-services）
cloudflared tunnel create home-services
# 记下输出的隧道 UUID；凭据文件在 ~/.cloudflared/<UUID>.json，chmod 600，永不分享

# 3. 给每个子域名绑 DNS 到这条隧道
cloudflared tunnel route dns home-services pi.example.com
cloudflared tunnel route dns home-services magpie.example.com
cloudflared tunnel route dns home-services opencode.example.com
```

写配置文件 `~/.cloudflared/config.yml`（模板见 `examples/cloudflared-config.yml.example`）：

```yaml
tunnel: <TUNNEL_UUID>
credentials-file: /home/<USER>/.cloudflared/<TUNNEL_UUID>.json
ingress:
  - hostname: pi.example.com
    service: http://127.0.0.1:<PI_WEB_PORT>
  - hostname: magpie.example.com
    service: http://127.0.0.1:3426
  - hostname: opencode.example.com
    service: http://127.0.0.1:<OPENCODE_PORT>
  - service: http_status:404   # 兜底必须有，漏了会报错
```

```bash
# 4. 前台试运行，确认三个子域名都通
cloudflared tunnel run home-services

# 5. 通了再装成系统服务（开机自启，见第 6 节）
sudo cloudflared service install    # 或用 systemd user unit，见 examples/systemd/
```

注意：网关类服务不要把公网地址反代回它自己的端口（自环）。API 和网页是两个端口时，给它们各一条 ingress，不要指望一条路由兼顾。

### 3C. Worker 反代（可选：Named Tunnel 连不上时）

症状：隧道进程在跑，但公网 530、日志里连不上 CF 边缘（出站 7844 被挡）。这时用一条能通的随机隧道（3A 或 opentunnel）当后端，Worker 把固定域名反代过去：

1. 先起后端隧道，拿到后端地址 `https://<随机地址>`，确认手机能打开。
2. Cloudflare 控制台 → Workers → 新建 Worker，粘贴 `examples/cloudflare-worker-proxy.js.example` 的代码。
3. Worker 设置里加变量/Secret：`BACKEND_URL=https://<随机地址>`，可选 `BASIC_AUTH_USER` / `BASIC_AUTH_PASS`（Secret 类型）。
4. Worker → Settings → Domains & Routes → 绑定自定义域名 `pi.example.com`（每个服务一个 Worker 或一个 Worker 按 Host 分流）。
5. 验证：手机移动数据打开固定域名 → 登录 → 能用。

坑：后端随机地址每次重启会变，变了要同步更新 `BACKEND_URL`——所以保活脚本要能检测后端地址变化并提醒/自动更新（见第 5 节）。另外有些服务校验 Origin/Host，登录 POST 被拒时要在 Worker 里把 `Origin` 头改写成后端地址（模板已处理）。

### 3D. opentunnel（默认方案，先做这个）

大多数用户只需要这一步：不需要买域名、不需要注册 Cloudflare。跑通后把随机地址收藏到手机即可；地址变了重新拿新地址。想要固定域名再回头做 3B/3C（可选）。

按工具官方说明安装运行，指向本机端口，拿到随机地址后：① 手机验证能打开；② 把地址写进本机一个文件（如 `~/tunnel-backup-url.txt`，chmod 600）方便保活脚本读取；③ 主力域名没经过一次重启验证之前，不要撤备用。

## 4. 固定域名与验收

- 子域名一服务一个：`pi.` / `magpie.` / `opencode.` + 你的域名，手机收藏这三个。
- 验收必须从外网测：手机关 Wi-Fi 用移动数据，逐个打开：未登录被挡 ✓、输密码能进 ✓、API 面单独测（`curl -i https://magpie.example.com/v1/models` 无 key 应 401，带 key 应 200）✓。
- 本地 curl 通 ≠ 手机能通。本地、隧道、域名、登录是四层，报告状态时分开说哪层通、哪层没测。

## 5. 保活：3 分钟零词元脚本

原则：

- **保活用本地脚本 + 定时器，不用 agent 巡逻。** 每 3 分钟唤醒一次大模型检查，健康时也在烧词元（一天 480 次）。脚本检查是零词元的，agent 只在脚本修不好时才介入。
- **分层检测、分层重启**：先查本机进程端口，再查隧道进程，最后查公网地址。哪层坏重启哪层，不要一出问题全重启。
- **静默自修**：修好了只写日志，不发消息；连续修不好（默认 3 轮）才告警。日常恢复不打扰人。
- **保活本身也要被监督**：机器重置可能把定时器单元清掉而文件还在。开机自启脚本要能把定时器装回来；日志长时间没更新 = 保活已死，要当故障处理。
- **防重复运行**：脚本加 `flock` 锁，上一轮没跑完下一轮直接退出，避免两个实例打架。
- **环境差异**：定时器/开机服务里没有你交互 shell 的环境变量（代理、PATH 等）。启动命令写绝对路径，需要的环境变量写进 unit 或脚本头部。特别注意：在定时器环境里拨不通的隧道，不要因为探活失败就杀掉一条其实还连着的隧道——探活口径要和重启能力匹配。

脚本模板：`scripts/ensure-services.sh`。改头部配置区（服务名、端口、启动命令、公网地址）后：

```bash
chmod +x scripts/ensure-services.sh
bash scripts/ensure-services.sh        # 手动跑一遍，看日志输出
tail -f ~/logs/ensure-services.log     # 日志路径在脚本头部可改
```

脚本做的事：逐个探活本机端口（000 才重启对应服务）→ 探活隧道进程（不在才拉起）→ 探活公网地址（只记录、不轻易杀隧道）→ 写带时间戳日志 → 连续失败达阈值时执行告警命令（默认只写日志，告警渠道自己接，如发邮件/推送脚本，凭据走环境变量不写死）。

## 6. 开机自启 + 定时器（systemd user）

模板在 `examples/systemd/`：

| 文件 | 作用 |
|---|---|
| `ensure-services.service` | 跑一遍保活脚本（oneshot） |
| `ensure-services.timer` | 每 3 分钟触发一次，开机后 1 分钟首跑 |
| `services-boot.service` | 开机时拉起全部服务+隧道，带重试 |

安装（一步一步）：

```bash
mkdir -p ~/.config/systemd/user ~/logs
cp examples/systemd/*.service examples/systemd/*.timer ~/.config/systemd/user/
# 编辑三个文件，把 <USER>、路径、端口换成你的
systemctl --user daemon-reload
systemctl --user enable --now ensure-services.timer services-boot.service
loginctl enable-linger <USER>    # 不登录也运行 user 服务（服务器/云电脑必做）
systemctl --user list-timers | grep ensure    # 确认下次触发时间
```

没有 systemd 的环境（容器/部分云电脑）：用 cron 兜底，效果等价：

```cron
*/3 * * * * /bin/bash /home/<USER>/scripts/ensure-services.sh >> /home/<USER>/logs/ensure-services.log 2>&1
@reboot sleep 30 && /bin/bash /home/<USER>/scripts/ensure-services.sh
```

**重置恢复**：如果你的机器会定期重置系统盘（云电脑常见），把服务、脚本、unit 文件都放在持久目录（如 home），并写一个幂等的 `restore.sh`：重装 unit、daemon-reload、enable timer、拉起服务。开机自动跑 restore，或由外部监督（另一台机器/云端定时任务）检测日志过期后触发。需要人手动跑的恢复不算恢复。

## 7. 静默自修与告警口径

- 健康：什么都不发。日志里每轮一行时间戳+结果即可。
- 自修成功：只写日志（哪层坏、怎么修的、耗时），不发消息。
- 自修失败连续 3 轮：发一条告警，带：哪一层、探活证据（状态码/日志尾巴）、已尝试的修复、需要人做什么。
- 同一层反复坏：改预防措施（缩短间隔、修开机自启、随机地址换固定域名），不要每次都靠重启糊弄。
- 备用线路在主力域名熬过一次真实重启之前不撤。

## 8. 排障速查（按层定位）

| 症状 | 先查哪层 | 常见原因与处理 |
|---|---|---|
| 本地 curl 000 | 本机进程 | 服务没起/端口记错。先在本机修好再看隧道 |
| 本地通、公网 502 | 隧道→本机 | ingress 端口写错、服务只监听 IPv6 或反之、隧道指向旧端口 |
| 公网 530 | 隧道连接 | cloudflared 连不上 CF 边缘：出站 7844 被挡、进程死了。换 Worker 反代或备用隧道 |
| 域名 NXDOMAIN | DNS | 新域名未激活、NS 没切到 CF、子域名记录没建。`dig +short <子域名>` 查 |
| 打开是 CF 登录墙但进不去 | Access | Access 策略邮箱不对/会话过期。先确认是不是自己设的墙 |
| 登录页能开、提交报错/403 | 服务校验 | Origin/Host 校验拦截跨域登录。Worker 里改写 Origin；或把服务的可信域名配置加上固定域名 |
| 页面能开、实时功能不动 | WebSocket | 反代没透传 Upgrade 头。Named Tunnel 原生支持；自写 Worker 要透传 |
| 每次重启地址就变 | 方案问题 | 还在用 Quick Tunnel/随机隧道。换 Named Tunnel 或 Worker 绑固定域名 |
| 重启后全没了 | 开机自启 | unit 没 enable、linger 没开、系统盘被重置。查 `systemctl --user status`，跑 restore |
| 保活日志停更 | 保活本身 | timer 被清/被禁用。重装 timer；日志过期应当作故障告警 |
| 手机打不开、电脑能开 | 外网验证 | 手机连着家里 Wi-Fi 走了局域网，或运营商 DNS 缓存。关 Wi-Fi 用移动数据测 |
| API 通、网页不通（或反之） | 路由 | 两个端口只绑了一条 ingress。分开绑，不要自环反代 |

## 9. 验收清单（做完逐项打勾）

- [ ] 本机三服务探活正常，未登录访问被挡
- [ ] 手机移动数据打开固定域名，登录成功，Pi/OpenCode 能发一条消息、Magpie 网页能开
- [ ] API 面单独验证：无 key 401、带 key 200
- [ ] 杀掉一个服务进程 → 3 分钟内保活自动拉起，公网恢复
- [ ] 杀掉隧道进程 → 自动拉起，固定域名不变
- [ ] 停掉保活 timer → 开机/restore 能把它装回来（或监督能发现日志过期）
- [ ] 整机重启一次 → 不人工干预，三个域名自己恢复
- [ ] 密码/key/token 不在仓库、聊天、截图里；凭据文件 chmod 600
- [ ] 备用隧道地址已记录，主力未熬过重启前不撤

## 10. 安全红线

- Pi/OpenCode 网页 = 远程 shell。地址+密码泄露等于机器被控：密码够长、开 Access 墙、不分享、不截图带地址发群。
- 隧道 token、Magpie key、Access 策略凭据同等对待：只存密码管理器或 chmod 600 文件。
- 不要为了省事关掉服务自身鉴权只靠域名难猜。难猜不是鉴权。
- 免费隧道/反代服务商能看到流量元数据；敏感内容别走不可信中继，优先 Named Tunnel 或 Tailscale。
