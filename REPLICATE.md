# 小白复刻清单：照我们这套一步步搭

> 这是实际在跑的一套配置的脱敏复刻版：**Magpie（免费模型网关）→ Pi（打工 agent）+ OpenCode（备用打工）→ opentunnel 隧道（手机访问）→ 3 分钟保活（静默自修）**。
> 全程 0 元、不绑卡。密钥/账号/域名全部用占位符，填你自己的。每步有 ✅ 验证，不过不要往下走。

## 0. 全景图（先看懂再动手）

```
免费账号额度 (WorkBuddy 等)
        │ 插件登录
        ▼
Magpie 网关  127.0.0.1:3425 (API) / 3426 (网页管理)
        │ OpenAI 兼容接口 /v1
        ├──► Pi        ~/.pi/agent/        默认模型 workbuddy-ai/hy4flash-free
        │      └── PiWeb 127.0.0.1:30141  (手机网页版 Pi)
        └──► OpenCode  ~/.config/opencode/  serve 127.0.0.1:49374
        │
opentunnel 给 3426 / 30141 / 49374 各开一条隧道 → 手机能打开
        │
保活: ensure 脚本 + systemd timer 每 3 分钟探活自修 + 开机自启
```

端口记牢：**3425=Magpie API，3426=Magpie 网页，30141=PiWeb，49374=OpenCode 网页**。全部只绑 127.0.0.1，不直接暴露公网。

## 1. 前置

- Linux 机器（云电脑/VPS/家里电脑都行），能联网
- Node.js ≥ 20：`node -v` ✅ 有版本号
- 一个免费账号（WorkBuddy 等 Magpie 支持的平台），**不绑卡**

## 2. 装 Pi

```bash
npm install -g --prefix ~/.local @earendil-works/pi-coding-agent   # 或官方安装脚本
export PATH="$HOME/.local/bin:$PATH"   # 写进 ~/.bashrc
pi --version
```
✅ 验证：打出版本号（我们实测 1.10.0）。

## 3. 装 Magpie 并启动

按 `MAGPIE.md` 装好后启动网页版网关：

```bash
magpie-binary web --addr 127.0.0.1:3426 --no-open &
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:3426/   # 期望 200 或 401
curl -s http://127.0.0.1:3425/v1/models | head -c 200            # 期望 JSON 模型列表
```
✅ 验证：3426 有响应、3425 能列模型。注意网页和 API 是两个端口，别混。

## 4. 装插件 + 登录免费账号

在 Magpie 网页（3426）插件市场装这三类（细节见 `MAGPIE.md`）：

| 插件 | 干什么 |
|---|---|
| 官方 workbuddy | 接 WorkBuddy 免费模型（主力） |
| workbuddy-ai | 另一路 WorkBuddy 模型（hy4flash-free 在这） |
| WorkBuddy Plus（非官方） | 用量看板，可选，装前审来源 |

然后点登录，用你自己的免费账号 OAuth 授权。**只登录、不绑卡、不充值。**
✅ 验证：3425 的 `/v1/models` 里出现带 `-free` 的模型，如 `workbuddy-ai/hy4flash-free`。

> ⚠️ 如实提醒：免费模型可能留存对话数据，只跑非敏感任务；用免费额度有账号风险，别用主号梭哈。

## 5. 配置 Pi 接 Magpie（核心一步）

写 `~/.pi/agent/models.json`（模板见 `examples/models.json.example`）：

```json
{
  "providers": {
    "magpie": {
      "name": "magpie",
      "baseUrl": "http://127.0.0.1:3425/v1",
      "api": "openai-completions",
      "apiKey": "magpie",
      "compat": { "sendSessionAffinityHeaders": true },
      "models": [
        { "id": "workbuddy-ai/hy4flash-free", "name": "hy4flash-free",
          "reasoning": false, "input": ["text"],
          "contextWindow": 200000, "maxTokens": 8192,
          "cost": { "input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0 } }
      ]
    }
  }
}
```

字段说明：`baseUrl` 指向本机 Magpie；`apiKey` 本机网关随便填个占位串即可（真鉴权在 Magpie 登录态里）；`models[].id` 必须和 `/v1/models` 里的一字不差，目录会轮换，别写死一堆。

写 `~/.pi/agent/settings.json`：

```json
{ "defaultProvider": "magpie", "defaultModel": "workbuddy-ai/hy4flash-free" }
```

✅ 验证三连：
```bash
pi -p --no-session "只回复 PONG" </dev/null     # 期望 PONG
pi -p --no-session "用 bash 执行 echo PI_OK，只回复结果" </dev/null
```
两个都通 = Pi 打工链路成立。挂死多半是 stdin 没关，记得 `</dev/null`。

**可选兜底 provider**（我们实际还挂了两个，没有也能跑）：本地路由 `http://127.0.0.1:8787/v1`（OpenRouter 免费池）、Kilo 代理 `http://127.0.0.1:18317/v1`。结构同上，换 name/baseUrl/models 即可。

## 6. 装 OpenCode（备用打工，可选但推荐）

```bash
npm install -g --prefix ~/.local opencode-ai
opencode --version    # 我们实测 v2.6.4
```

`~/.config/opencode/opencode.jsonc` 里加同样的 Magpie provider（`baseURL: http://127.0.0.1:3425/v1`，`apiKey: "magpie"`），默认模型选一个 `-free` 档。
✅ 验证：`opencode run "只回复 PONG"` 有回复。

分工经验：**Pi 跑资讯/小说/合成/整理，OpenCode 跑代码粗活**，主力 agent 只审核交付。

## 7. 手机网页版（可选）

- PiWeb：`npm i -g @rexvane/piweb`，端口 30141，**必须设访问密码/token** 再暴露
- OpenCode 网页：`opencode serve --port 49374`，同样设密码
✅ 验证：本机 `curl -o /dev/null -w '%{http_code}' http://127.0.0.1:30141/` 有响应（307/200 都行）。

## 8. 开隧道（先选，再引导）

**先选方案，只做一个：**

- **A. opentunnel（默认推荐，免域名）**：装好后给每个端口加路由：
  ```bash
  opentunnel route add 3426 --name <随机名1>
  opentunnel route add 30141 --name <随机名2>
  opentunnel route add 49374 --name <随机名3>
  opentunnel serve &
  opentunnel status     # 期望 Service: connected
  ```
  拿到三个公网地址，手机打开验证。地址别公开分享——尤其 PiWeb，能执行命令。
- **B. Cloudflare 域名（可选，有域名/要固定地址才做）**：按 `CLOUDFLARE-PI.md` 逐步走，子域名如 `pi.example.com` 反代到隧道。注意：有些环境出站封 Cloudflare Tunnel 端口（7844），那就用 Worker 反代到 opentunnel 地址，效果一样。

✅ 验证：手机流量（关 WiFi）打开三个地址，都能进登录页。

## 9. 保活（静默自修，零词元）

抄 `scripts/ensure-services.sh` 改端口，逻辑就四件事：

1. `flock` 防重入（两个保活同时跑会打架）
2. 逐个探活：3426 → 30141 → 49374，`curl` 返回 000 就重启对应服务
3. 隧道只在能确认断了才重启；探不准就别乱杀（杀了重拨更慢）
4. 连续失败才告警，正常静默，日志定期截断防膨胀

systemd 两件套（模板在 `examples/systemd/`）：

```bash
# timer: 每 3 分钟跑一次 ensure
# boot service: 开机自动拉起，失败重试几轮
systemctl --user enable --now ensure-services.timer
systemctl --user list-timers | grep ensure
```
✅ 验证：手动杀掉 Magpie 进程，等 ≤3 分钟，它自己回来；重启机器后三个端口自动恢复。

## 10. 验收清单（全过才算搭好）

- [ ] `pi -p "只回复 PONG" </dev/null` 秒回
- [ ] Pi 能抓一条真实资讯并摘要（联网+工具调用通）
- [ ] Pi 能写 400 字小说、能跑 TTS 合成出 mp3
- [ ] 手机能打开 Magpie/PiWeb/OpenCode 三个页面（设了密码）
- [ ] 杀进程后 3 分钟内自愈；重启后自动恢复
- [ ] 任务报告标注实际路由（Pi/OpenCode/主力），能核对真省了词元

## 11. 日常调用（搭好之后）

```bash
pi -p --no-session "<任务>" </dev/null        # 标准形
# 资讯/羊毛/求职抓取、小说生成、声音合成、翻译、批量整理 → 默认 Pi
# 代码粗活 → OpenCode；账号/密钥/付款/审计结论 → 主力 agent 本人
# 兜底顺序: Pi → OpenCode → 其他免费池 → 主力
```

排障速查：000=服务没起；401=要鉴权（正常）；404=模型 id 写错/目录轮换；429=免费额度限流，换模型或等窗口；挂死=忘 `</dev/null`。
