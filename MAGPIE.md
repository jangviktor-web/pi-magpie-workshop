# Magpie 全流程：安装 → 插件 → 登录 → 接 Pi → 保活 → 排障

照着一步一步做即可。Magpie 是本地网关，Pi 是打工人，
免费模型额度在 Magpie 里聚合，Pi 只连本地网关。

## 0. Magpie 是什么

Magpie（yetone/magpie，MIT 开源）把你已有的模型订阅/免费账号
聚合成本地一个 OpenAI 兼容网关，默认监听 `127.0.0.1:3425`。
任何能填 baseUrl 的 agent（Pi、Claude Code、Codex、OpenCode…）
都指向这个网关，模型在网关里统一管理：多个免费通道叠加额度、
一个限流自动轮换下一个、用量一处看清。

架构：

```
免费账号/订阅 ──插件──▶ Magpie 网关 127.0.0.1:3425/v1 ──▶ Pi 干粗活
                              │                              │
                              └── 用量/额度/轮换              └── 强模型只审核
```

## 1. 安装 Magpie

任选一种，装完验证：

```bash
# 方式一：官方脚本（先下载审查，再执行，不要无脑 curl|sh）
curl -fsSL https://usemagpie.ai/install.sh -o /tmp/magpie-install.sh
less /tmp/magpie-install.sh
sh /tmp/magpie-install.sh

# 方式二：桌面版下载（macOS/Windows/Linux）
# 打开 https://usemagpie.ai 按系统下载；Linux 桌面版需 GTK3+WebKitGTK 4.1，
# 无桌面环境装 terminal 版（magpie-cli-<os>-<arch>）

# 方式三：Go / Docker / Nix
go install github.com/yetone/magpie@latest
# docker 镜像 ghcr.io/yetone/magpie
# nix profile install github:yetone/magpie-releases

magpie --help        # 能输出帮助 = 装好
```

已安装的 Magpie 会自动更新。卸载：
`curl -fsSL https://usemagpie.ai/install.sh | sh -s -- --uninstall`
（会先把各 agent 配置还原）。

## 2. 启动与探活

```bash
magpie               # 桌面版打开应用
magpie web           # 无桌面：Web UI（浏览器打开提示的本地地址）
magpie tui           # 无桌面：终端 UI
```

探活（网关 API 口 3425；Web UI 可能是另一个口，以启动输出为准）：

```bash
curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://127.0.0.1:3425/v1/models
# 200 = 活；401 = 活但要 key（正常）；000 = 没启动
```

注意：网关口和 Web UI 口不要设成同一个，会自环打不开页面。
网关默认只听本机回环，不要改成 0.0.0.0 对外暴露；
确需远程访问时务必设强 key 并走隧道/反代，不要裸奔公网。

## 3. 插件：免费额度从哪来

Magpie 本体不送额度，额度来自你登录的免费账号，通过插件接入。
插件分三类，按需装，不要全装：

### 3.1 官方/社区 provider 插件（核心，必装其一）

以 WorkBuddy 为例（免费档有免费模型，适合 Pi 打工）：

| 插件 | 用途 |
|---|---|
| `@magpie-community/opencode-workbuddy-auth` | 接 WorkBuddy（国内版 workbuddy + 国际版 workbuddy-ai 两个 provider），登录后模型进网关目录 |
| WorkBuddy Plus（sabercomo/magpie-workbuddy-plus，非官方） | 任务自动化、多账号额度看板、定时；先装上面的官方插件再装它 |
| 其他 provider 插件 | 在 Magpie 的 Plugins → Discover 里搜你有的免费账号对应插件 |

安装（二选一）：

```bash
# 命令行
magpie plugin add @magpie-community/opencode-workbuddy-auth
magpie plugin add github:sabercomo/magpie-workbuddy-plus   # 可选

# 或界面：Plugins → Discover → 搜索 → Install，装完确认开关为开
```

插件以你的用户权限运行（跑在 Bun 上，首次需要时自动下载 Bun）。
**只装你信任来源的插件**，装前看一眼仓库：作者、最近更新、issue。
第三方插件出问题先在 Plugins 页关掉它再排查。

### 3.2 网关中间件插件（可选）

改写请求/模型名映射/统一系统提示等，在
Plugins → Discover → Gateway middleware 里找，
`magpie plugin add @magpie-community/middleware-model-map` 这类。
新手不需要，跑通主线再说。

### 3.3 页面插件（可选）

用量分析看板等侧边栏页面，如 `magpie plugin add magpie-insights`。
只看数据、不影响调用，按喜好装。

### 3.4 ima 与 freepi 插件（复用已有登录态）

Magpie 也能装 **ima**（腾讯 ima 免费模型）与 **freepi** 社区插件：
它们不重新走注册，而是**复用你浏览器里已有的登录态**（把已登录的
cookie / token 字段填进插件配置），登录后模型同样进网关目录。

```bash
magpie plugin add ima          # 示例名，实际 spec 以插件页 Discover 为准
magpie plugin add freepi
# 或 Plugins → Discover → 搜索 ima / freepi → Install
```

ima 排障坑（实测踩过）：

- **cookie 字段不全会报「模型失效」/ 1411 类错误**——缺一个字段就整条通道废掉，
  且报错不像鉴权失败，容易误判成模型下线。
- 需要补全的字段名（**只填字段名对应的值，本文不写任何真实值**）：
  `PLATFORM`、`CLIENT-TYPE`、`WEB-VERSION`、`IMA-GUID`、`IMA-UID`、
  `IMA-TOKEN`、`IMA-REFRESH-TOKEN`、`UID-TYPE`、`TOKEN-TYPE`。
  从浏览器同一登录态里整组复制，别只抄 `IMA-TOKEN` 一个。
- **插件 QR 登录页可能只监听内网地址**（`127.0.0.1` / `192.168.x.x`），
  远程机器上打不开二维码页面属正常；此时不要折腾端口映射，
  **改用已有登录态注入**（照上一条把字段填全）更快。
- 登录态字段属于凭据：只进本机 Magpie 配置目录（权限 600），
  不进仓库、不发聊天、不贴截图。

## 4. 登录免费账号

1. 先在浏览器注册/登录对应服务免费账号（不绑卡的优先；
   要绑卡才能用的通道直接跳过，别为了免费额度绑卡）。
2. 在 Magpie 里登录（二选一）：
   - 界面：Providers → 找到 workbuddy / workbuddy-ai → Sign in，
     按提示在浏览器完成 OAuth 授权后回到 Magpie；
   - 命令行：`magpie plugin login <插件名>`，走它自己的登录流程。
3. 登录后在 Providers 页确认账号显示正常、能看到额度/模型列表。
4. 用 API key 型 provider 的：Providers → Add provider → 选预设 →
   粘贴 key（`magpie provider add <预设名> <key>` 也可以）。
   key 只存在本机 Magpie 配置里，不要写进要分享的文件。

登录态过期时模型会突然 401/消失，回来重新 Sign in 即可，
不用重装插件。

## 5. 选模型

```bash
curl -s http://127.0.0.1:3425/v1/models \
  -H "Authorization: Bearer YOUR_MAGPIE_KEY" | head -c 2000
# 记下免费模型 id，形如 workbuddy-ai/<模型名>，带 -free 后缀的是免费档
```

选型原则：

- Pi 打工优先免费档模型（id 带 `-free` 或额度页标注免费的），
  不烧账号积分；强模型留给审核环节的付费通道。
- 目录会轮换，不要把模型名单写死在脚本里；失效就重新拉目录换一个。
- 在 Magpie 的 Agents 页可以给每个 agent 指定默认模型；
  Pi 侧也可以在 models.json/settings.json 里定（见 SKILL.md 第三节）。

> **⚠️ 模型命名空间会变**：插件模型 id 会随插件升级、目录刷新而变化
> （前缀、模型名、`-free` 后缀都可能换）。**改路由组/改配置前先跑一次
> `magpie models`（或重新拉 `/v1/models`）核对当前 id**，
> 不要把旧 id 写死进 models.json、路由组或脚本——写死了会表现为
> 「模型突然消失 / 找不到模型」，而不是明确的报错。

### 5.1 默认走路由组（如 `group/never-stuck`）

Pi 默认不要绑死单个模型，而是指向**路由组**（形如 `group/never-stuck`）：
组内按**实测速度排序**做优先级，前一个限流/超时/报错自动故障转移到下一个。
好处是某个免费通道 429 或掉线时 Pi 侧无感知，定时任务不会半夜全灭。

2026-12-26 网关短提示 PONG 实测（同机、同 prompt、只问 PONG）：

| 通道 | 耗时 | 备注 |
|---|---|---|
| Numes | 2.0s | 最快 |
| freepi | 2.5s | |
| WorkBuddy | 2.6s | |
| InferDex Glimmer | 3.3s | |
| InferDex Eco | 4.0s | |
| ima DeepSeek | 4.8s | |
| 100milionseek | 5.0s | |
| ima Hy4 | 5.6s | |
| ima GLM | 58s 空返回 | 慢且无内容，别放前面 |
| Zen / OpenRouter | 429 | 排最后兜底 |

**注意**：以上是 **2026-12-26 实测**，通道速度与免费额度都会变，
**不是永久排名**。照同样方法自己测一遍再定顺序：

```bash
for m in YOUR_MODEL_ID_1 YOUR_MODEL_ID_2; do
  s=$(date +%s.%N)
  out=$(timeout 90 curl -s http://127.0.0.1:3425/v1/chat/completions \
    -H "Authorization: Bearer YOUR_MAGPIE_KEY" -H 'Content-Type: application/json' \
    -d "{\"model\":\"$m\",\"messages\":[{\"role\":\"user\",\"content\":\"只回 PONG\"}],\"max_tokens\":8}")
  e=$(date +%s.%N)
  echo "$m $(echo "$e - $s" | bc)s $(echo "$out" | head -c 80)"
done
```

耗时明显偏长或返回空的通道直接踢出前排，429 的留作最后兜底（sink）。

## 6. 接入 Pi

Pi 配置 `~/.pi/agent/models.json` 加 provider（完整模板见
examples/models.json.example）：

```json
{
  "providers": {
    "magpie": {
      "name": "Magpie (local gateway)",
      "baseUrl": "http://127.0.0.1:3425/v1",
      "api": "openai-completions",
      "apiKey": "$MAGPIE_API_KEY",
      "models": [{ "id": "workbuddy-ai/YOUR_FREE_MODEL_ID",
                   "name": "Free model via Magpie" }]
    }
  }
}
```

```bash
export MAGPIE_API_KEY=YOUR_MAGPIE_KEY   # 网关没设 key 时填任意字符串
pi --list-models magpie                # 应看到上面的模型
timeout 120 pi -p --no-session --provider magpie \
  --model workbuddy-ai/YOUR_FREE_MODEL_ID "只回 PONG" </dev/null
# 回 PONG = 全链路通（账号→插件→网关→Pi）
```

### 6.1 Pi 共享技能目录

Pi 的 skills 目录**可以指向主 agent 的技能目录**，不用复制两份：
两边读同一批 SKILL.md，改一次两边都生效。

```bash
# 示例：软链接到主 agent 的技能目录
ln -sfn /path/to/main-agent/skills ~/.pi/agent/skills
# 或直接在 Pi 的配置里把 skills 路径指过去（按你版本字段名）
```

纪律：

- **凭据不进技能目录**。技能的 key / cookie / token 放本机配置文件
  （如 `~/.pi/agent/auth.json`、`~/.config/magpie/logins.json`），
  文件权限 `chmod 600`。
- 技能目录只放 SKILL.md、脚本、模板占位符（`YOUR_API_KEY` 这类）；
  **绝不进仓库、不进 git、不打包分享**。
- 共享前确认目标目录里没有混进 `.env`、`*.log` 之类含密钥的残留文件。

## 7. 保活（长期跑定时任务必做）

Magpie 挂了 Pi 就全线停工，做三层：

1. **开机自启**：桌面版开「登录时启动」；无桌面用 systemd user 服务
   或进程管理器拉起 `magpie web`（按你的环境选，命令以 --help 为准）。
2. **定时探活脚本**（零词元，cron 每 3–5 分钟）：
   ```bash
   code=$(curl -s -m 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:3425/v1/models)
   # 200/401 正常；000 则重启 Magpie 并记日志，重启后复测一次
   ```
   用 flock 防并发重入；健康时静默，只在修复失败时告警。
3. **额度巡逻**：每周看一次 Providers 页额度与登录态，
   快过期/快用完提前处理，别等定时任务半夜全灭。

## 8. 排障速查

| 现象 | 先查 |
|---|---|
| 探活 000 | Magpie 没启动/崩了，看启动日志，重启 |
| 探活 401 | 正常，要 key；Pi 侧查 MAGPIE_API_KEY 环境变量 |
| 模型列表为空 | 插件没装/没启用，或账号没登录，回到第 3、4 步 |
| 模型突然消失/401 | 登录态过期，Providers 页重新 Sign in |
| 429 限流 | 免费档额度到顶，等重置或在网关里加第二个通道轮换 |
| Web UI 打不开 | 网关口与 Web 口冲突，改成两个不同端口再重启 |
| Pi 超时挂死 | 调用加 `timeout` 且 stdin `</dev/null`；先探活网关再怪 Pi |
| 插件更新后异常 | Plugins 页先关该插件验证，再看插件仓库 issue |
| 外部调 `/v1/models` 被拒（401/403） | **网页登录 key 与网关 API key 是两把不同的 key**；先分清用的是哪把，必要时 `magpie gateway-key` 查看/轮换（见 A6） |
| ima 报模型失效 / 1411 类错误 | cookie 字段不全，补全 3.4 列的字段名对应的值 |

## 9. 风险提示（如实说）

- **数据留存**：免费模型通道可能留存/用你的提示词训练。
  只喂非敏感内容；密钥、账号、私人资料永不进 Pi 提示词。
- **账号风险**：用插件把订阅/免费账号接到第三方 agent，
  可能违反该服务的条款，有被限流/封号的可能。
  重要主号慎用，优先用可承受损失的免费账号；后果自担。
- **插件权限**：插件以你的用户权限运行，能读本机文件。
  只装可信来源，装前审查，定期清理不用的插件。
- **额度不保证**：免费档政策随时变（模型下线、额度缩水），
  流水线要留兜底通道（OpenCode/Kilo/OpenRouter/本地模型），
  不要把关键任务押在单一免费通道上。
- **网关暴露**：3425 是带你账号额度的入口，
  不要无 key 暴露到公网；远程访问设强 key + 隧道。

---

# 附录：Magpie 配置详解（字段 / 插件配置 / 路由 / 额度 / 鉴权 / 日志）

> 原则：**优先用界面改配置，文件只用来看和备份。** Magpie 在运行时会回写
> 配置文件（带 `.lock` 的文件正在被占用），手改前先退出 Magpie，
> 改完备份一份再启动验证。字段随版本变化，本文按实测结构写，
> 你版本里没有的字段不要硬加。

## A1. 配置目录在哪

| 系统 | 配置目录 |
|---|---|
| Linux | `~/.config/magpie/` |
| macOS | `~/Library/Application Support/magpie/`（以应用内「打开配置目录」为准） |
| Windows | `%APPDATA%\magpie\`（同上） |

目录里关键文件一览（其余是缓存/图标/锁文件，不用管）：

| 文件 | 作用 | 能不能手改 |
|---|---|---|
| `settings.json` | 全局设置：语言/主题/局域网开关/更新频率等 | 界面改；手改先退出 |
| `providers.json` | provider 列表 + 分组（groups）与路由 | 界面改；含 key，勿分享 |
| `plugins.json` | 已装插件清单与各自 options | 界面/命令改 |
| `plugins.yml` | 内置插件开关与配置（preset） | 可改，改前备份 |
| `logins.json` / `plugin-auth.json` | 账号登录态 | **不要手改、不要分享** |
| `caller-keys.json` | 调用方 key（给 Pi 等客户端的钥匙） | 界面管理 |
| `quotas.json` | 各账号额度快照（自动刷新） | 只读看 |
| `usage.jsonl` | 每次调用的用量记录（一行一条） | 只读分析 |
| `routing/YYYY-MM-DD.jsonl` | 每日路由记录（选了哪个通道/重试） | 只读排障 |
| `gateway.json` | 当前网关监听地址/进程/版本 | 只读探活 |
| `*.bak` / `auto-backups/` | 自动备份 | 回滚用 |

备份习惯：大改之前把整个配置目录复制一份带日期的副本；
改坏了退出 Magpie → 换回备份 → 再启动。登录态文件也在里面，
备份同样按密钥对待（chmod 600、不进 git、不发聊天）。

## A2. settings.json 字段说明

实测字段（只列与打工流水线相关的）：

| 字段 | 含义 | 建议 |
|---|---|---|
| `lang` / `theme` / `textSize` | 界面语言/主题/字号 | 随意 |
| `lan` | 是否允许局域网访问网关 | 默认关；只给本机 Pi 用就保持关 |
| `lanKey` / `lanKeyId` | 局域网/远程调用用的 key | 开 lan 或开隧道时必须设强 key，见 A6 |
| `tray` / `trayUsageEvery` | 托盘显示与用量刷新间隔 | 随意 |
| `updateEvery` | 检查更新频率 | 保持默认，插件/本体自动更新 |
| `pluginCheckins` | 各插件每日签到开关（如免费额度签到类） | 有免费签到的插件打开，省得手动领 |
| `sessionReads` | 是否允许读本机会话记录做统计 | 不需要统计就关，减少暴露面 |
| `otel` | OpenTelemetry 导出 | 新手不用，留空 |
| `useFor` | 声明用途（影响推荐） | 按实填 |

改法：界面 Settings 里改 → 自动落盘。手改 JSON 后必须重启 Magpie
才生效，且 JSON 语法错会导致启动回退到备份——改完先
`python3 -m json.tool settings.json > /dev/null` 验证语法。

## A3. providers.json：provider 与分组路由

结构：`providers` 数组 + `groups` 数组。每个 provider 常见字段：

| 字段 | 含义 |
|---|---|
| `id` | provider 标识，模型 id 的前缀就是它（如 `workbuddy-ai/<模型>`） |
| `name` | 显示名 |
| `preset` | 来自哪个预设（官方/社区模板） |
| `key` | API key 型 provider 的密钥（登录型 provider 这里为空，登录态在 logins 里） |
| `models` | 该 provider 暴露的模型列表 |
| `chat` / `responses` / `anthropic` / `gemini` | 各协议端点地址（预设自动填，别手改） |
| `catalog` | 模型目录拉取地址 |
| `website` / `keysUrl` | 官网与取 key 页面（界面跳转用） |
| `pickedFrom` | 这个 provider 是从哪加进来的（溯源） |

`groups` 是**模型路由组**：把多个 provider/账号的同类模型编成一组，
对外暴露一个组名，请求进来按组内规则选通道：

| 字段 | 含义 |
|---|---|
| `id` / `name` | 组标识与显示名 |
| `members` | 成员列表（provider/账号/模型） |
| `routing` | 路由策略（如轮换、优先免费、限流自动切下一个） |
| `sink` | 兜底成员（其他都不可用时落到这里） |

打工流水线推荐配置法（界面操作）：

1. 免费账号都登录好后，在 Providers 页确认每个账号模型可见。
2. 建一个组（如 `free-worker`），成员只放**免费档模型**，
   路由选轮换/自动切换，sink 放最稳的那个免费通道。
3. Pi 的 models.json 里模型 id 填组名或具体免费模型；
   填组名的好处：某个账号限流/登录过期，网关自动换成员，
   Pi 侧无感知，定时任务不会半夜全灭。
4. 强模型（付费/积分档）不要进这个组，避免粗活误烧积分；
   审核环节单独指定强模型。

验证路由是否生效：连发 3 次小请求，看 `routing/` 当日文件里
`provider` 字段是否在成员间切换、`tries` 是否 >1（发生过重试切换）。

## A4. 插件配置详解

`plugins.json` 结构：`plugins` 数组，每条：

| 字段 | 含义 |
|---|---|
| `spec` | 插件来源标识（npm 包名或 `github:作者/仓库`） |
| `options` | 该插件自己的配置项（每个插件不同，看插件说明） |
| `autoUpdate` | 是否自动更新该插件 |

`plugins.yml` 管内置插件：`preset: all` 表示内置插件全开，
下面可逐个关/改配置；`magpie plugin dump` 能看每个插件
最终生效配置和来源（默认值/文件/界面改的）。

常用命令（以 `magpie plugin --help` 为准）：

```bash
magpie plugin list                 # 已装插件与开关状态
magpie plugin add <spec>           # 安装（npm 名或 github:作者/仓库）
magpie plugin login <插件名>        # 插件自己的登录流程
magpie plugin dump                 # 看生效配置与来源
magpie plugin off <插件名>          # 临时关（排障第一步）
magpie plugin on <插件名>           # 重新开
```

插件配置纪律：

- 装前审查：作者、仓库活跃度、要什么权限；只装可信来源。
- `options` 里可能存账号相关配置，分享配置前先删 options。
- 插件更新后异常：先 `off` 验证是不是它的问题，再看仓库 issue，
  不要直接删配置目录。
- 签到类插件在 settings 的 `pluginCheckins` 里开自动签到，
  免费额度别浪费；但签到规则变了可能失效，每周瞄一眼额度页。

## A5. 额度怎么看、怎么管

- 界面 Providers 页：每个账号的剩余额度、重置时间、免费模型标注。
- `quotas.json`：额度快照，按 `provider/账号` 为键，
  `quota.balance` 是余额类，`quota.windows` 是时间窗口类
  （如 5 小时/每周限额），`at` 是快照时间——过期快照别当实时数。
- `usage.jsonl`：每次调用一行，关键字段 `t` 时间、`model`、
  `provider`、`in`/`out` 输入输出 token、`ms` 耗时、`status`、
  `credits` 扣了多少。想知道「今天 Pi 烧了多少免费额度」：
  ```bash
  # 按模型汇总今日调用次数（只读，不改任何文件）
  grep "$(date +%F)" ~/.config/magpie/usage.jsonl \
    | python3 -c "import json,sys,collections; c=collections.Counter(json.loads(l).get('model') for l in sys.stdin if l.strip()); print(c.most_common())"
  ```
- 额度管理原则：免费档优先、组路由轮换摊薄、sink 兜底；
  某个账号 429 不等于全线停工，先看组里其他成员；
  额度政策随时变，关键任务永远留第二条免费通道。

## A6. 鉴权：谁能调用你的网关

三层，从内到外：

1. **本机回环默认**：网关只听 `127.0.0.1:3425`，本机进程都能调。
   只给自己 Pi 用时这样就够，不开 lan、不开隧道。
2. **调用 key**：`caller-keys.json` 管理给客户端的 key；
   Pi 侧把 key 放环境变量（`MAGPIE_API_KEY`），不写进分享文件。
   探活返回 401 = key 鉴权在工作（正常），200 = 没设 key。
   **注意：网页登录 key 与网关 API key 是两把不同的 key。**
   外部调用 `/v1/models` 被拒时，先分清自己用的是哪把——
   网页登录用的那把不能当网关 API key 用；必要时用
   `magpie gateway-key` 查看/轮换网关 key。
   设了 key 后 Pi 报 401：先查环境变量有没有传进 Pi 进程
   （定时器/cron 环境没有你交互 shell 的变量，要写进 unit/脚本）。
3. **局域网/远程**：`settings.json` 的 `lan` 打开后局域网可达，
   必须同时设强 `lanKey`；走隧道远程访问时（见 TUNNEL.md），
   隧道地址 + key 两样都别外泄，key 泄露就去界面轮换，
   旧 key 立即作废。

轮换 key 流程：界面生成新 key → 更新 Pi 环境变量 →
跑 PONG 验证 → 删旧 key。顺序别反，先删旧的会让定时任务断粮。

## A7. 日志与排障定位

| 想查什么 | 看哪 |
|---|---|
| 网关活没活、听哪个口 | `gateway.json`（addr/pid/version）+ 探活命令 |
| 某次请求为什么慢/失败 | `usage.jsonl` 按时间找：`status`、`upstream_status`、`ttft_ms` 首字延迟、`ms` 总耗时 |
| 请求走了哪个账号/重试几次 | `routing/` 当日文件：`provider`、`tries`、`order`、`status` |
| 额度为什么突然没了 | `quotas.json` 快照 + Providers 页；再查 usage 里 credits 汇总 |
| 插件加载失败 | 界面 Plugins 页状态 + `magpie plugin dump` |
| 登录态过期 | Providers 页账号状态，重新 Sign in（不用重装） |

日志里可能有请求元数据（模型、时间、token 数），
分享排障截图前先打码账号名与 key；`usage.jsonl`/`routing/`
长期积累会变大，定期归档旧文件即可（先停 Magpie 再动）。

## A8. 备用入口：边缘函数反代（如 Gcore FastEdge）

主隧道被墙/临时不通时，可以用边缘函数（如 Gcore FastEdge）做**反向代理**
当备用入口，转发到主隧道地址。但它有明确边界：

| 能做 | 不能做 |
|---|---|
| 短请求：拉模型列表、探活、看页面首屏 | chat 长请求、流式响应（SSE）——**会触发边缘函数执行超时** |

所以它**只能是备用探活/应急入口，不能当主线路**。

两个必须知道的点：

1. **它转发到主隧道，主隧道死了它也死**——边缘函数不是独立服务器，
   只是换了个入口地址，别指望它能顶替隧道存活。
2. **不同域名浏览器 localStorage 不共享**——用备用域名打开时，
   聊天记录、界面设置看起来是空的/不一样的，属正常现象，
   不是数据丢了；换回原域名即可看到。

## A9. 配置验收清单

- [ ] 探活 3425 返回 200 或 401（000 = 没启动）
- [ ] `/v1/models` 能看到免费模型，id 前缀与 provider 一致
- [ ] 免费模型编了路由组，sink 兜底已设
- [ ] Pi PONG 全链路通，usage.jsonl 有这次记录
- [ ] lan 关闭（或已开+强 key），caller key 已轮换过一次练手
- [ ] 配置目录已备份一份，备份按密钥保管
- [ ] 插件清单过一遍：不用的关掉，来历不明的删掉
