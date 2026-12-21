---
name: pi-worker-pipeline
description: "Pi 打工流水线全流程：从安装 Pi、配置免费模型通道（Magpie 网关/OpenCode Zen/Kilo/OpenRouter）、到调用 Pi 干粗活（资讯抓取/小说生成/声音合成/文案初稿/链接初筛/代码粗活），强模型只做分诊、审核、交付，省付费词元。遇到安装配置 Pi 或上述粗活任务先读此技能，默认自动分流不询问。"
---

# Pi 打工流水线（Pi Worker Pipeline）

一句话原理：**强模型当老板娘，免费模型当打工人。**
日常任务里大部分是粗活——抓取、筛选、起草、合成、整理——免费模型
完全够用；强模型只保留分诊、审核、判断和交付。实测可把付费词元
消耗降到原来的零头。

```
用户任务
   |
   v
强模型分诊：敏感？账号/付款？需要判断？
   |-- 是 --> 强模型自己做（付款/凭据先问用户）
   |-- 否，粗活 --> 交给 Pi（免费档）执行
                        |
                        v
                   强模型独立验证（跑测试/查文件/核链接）
                        |
                        v
                   交付 + 报告注明实际路由
```

本文从零开始：装 Pi → 接免费模型 → 配置 → 冒烟验证 → 日常调用 →
流水线 → 兜底 → 排障。照着做一遍就能教别人。

---

## 零、前置条件

| 需要 | 说明 | 检查命令 |
|---|---|---|
| Node.js ≥ 22.19 | Pi 官方要求；版本低先升级（nvm/fnm/官网 LTS） | `node --version` |
| npm | 随 Node 自带 | `npm --version` |
| 一个免费模型通道 | Magpie 网关 / OpenCode Zen 免费档 / Kilo / OpenRouter 免费池，任选其一（第二节） | — |
| 终端 | macOS/Linux 直接用；Windows 用 PowerShell 或 WSL2（推荐 WSL2，命令与本文一致） | — |

不需要绑卡、不需要付费订阅。免费通道的额度与模型名单会轮换，
本文所有模型 ID 都是占位符，以你机器上实际列出的为准。

---

## 一、安装 Pi

Pi 是开源终端编码 agent（earendil-works/pi，命令 `pi`，
工具面 read/write/edit/bash + 联网抓取）。

### 方式 A：npm 全局安装（推荐，跨平台一致）

```bash
npm install -g --ignore-scripts @earendil-works/pi-coding-agent
pi --version
```

### 方式 B：官方安装脚本（macOS/Linux，依赖版本锁定）

```bash
curl -fsSL https://pi.dev/install.sh -o /tmp/pi-install.sh
less /tmp/pi-install.sh        # 先看一遍再执行，别盲目 pipe
sh /tmp/pi-install.sh
pi --version
```

### 方式 C：无 sudo 的用户目录安装（服务器/共享机）

```bash
npm install -g --prefix ~/.local --ignore-scripts @earendil-works/pi-coding-agent
export PATH="$HOME/.local/bin:$PATH"     # 写进 ~/.bashrc 或 ~/.zshrc 持久化
pi --version
```

### 验证安装

```bash
which pi            # 应输出 pi 的路径
pi --version        # 应输出版本号，如 1.10.0
pi --help | head    # 看到 Usage 即正常
```

常见坑：
- `pi: command not found`：npm 全局 bin 目录不在 PATH。
  `npm config get prefix` 看前缀，把 `<prefix>/bin` 加进 PATH 后重开终端。
- Node 版本报错：升到 22.19+ 再装，不要用 `--force` 硬装。
- 旧教程里的包名 `@mariozechner/pi-coding-agent` 已改名，
  用 `@earendil-works/pi-coding-agent`。

### 更新

```bash
pi update                       # 更新 Pi 本体（脚本安装方式）
npm update -g @earendil-works/pi-coding-agent   # npm 安装方式
```

---

## 二、接入免费模型通道（任选其一，可叠加）

Pi 本身不带模型，必须接一个 provider。下面四条路从推荐到备选。
**只喂非敏感内容**：免费模型可能留存/训练数据，密钥、账号、
私人资料永不进提示词（见第十一节）。

### 方案 A：Magpie 网关（推荐，额度叠加、自动轮换）

> 完整一步一步版（安装/插件/登录/选模型/保活/排障/风险）见同包 `MAGPIE.md`，其附录有配置字段/插件配置/模型路由/额度/鉴权/日志详解，教别人时直接发那份；小白照做全流程见 `REPLICATE.md`。

Magpie（yetone/magpie，MIT）把多个免费模型/订阅聚合成本地
OpenAI 兼容网关，监听 `127.0.0.1:3425`。Pi 只指向本地网关，
模型在网关里轮换、额度叠加，一个挂了自动切下一个。

**1. 安装 Magpie**

```bash
curl -fsSL https://usemagpie.ai/install.sh -o /tmp/magpie-install.sh
less /tmp/magpie-install.sh     # 先审查再执行
sh /tmp/magpie-install.sh
magpie --help
```

备选：`go install github.com/yetone/magpie@latest`，或 Docker 镜像
`ghcr.io/yetone/magpie`，或从 https://usemagpie.ai 下载桌面版。

**2. 启动并添加免费 provider**

```bash
magpie            # 打开应用（桌面版）；无桌面环境用 magpie tui 或 magpie web
magpie providers  # 看已添加的 provider
magpie presets    # 看支持的厂商预设
```

在 Magpie 界面 Providers → Add provider 里添加你有的免费通道
（免费档账号登录或免费 key 均可，按界面提示走）。添加后网关
自动对外提供模型目录。

**3. 验证网关活着**

```bash
curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://127.0.0.1:3425/v1/models
# 200 或 401 都算活（401 是要 key，说明服务在跑）；000 是没启动
curl -s http://127.0.0.1:3425/v1/models | head -c 500
# 看返回的模型 id 列表，记下你要用的免费模型 id
```

网关只监听本机回环，默认 key 填任意字符串（如 `magpie`）即可；
如果你的 Magpie 设置了访问 key，就用那个（占位符
`YOUR_MAGPIE_KEY`，不要把真 key 写进分享的配置文件）。

### 方案 B：OpenCode Zen 免费档（适合代码粗活）

OpenCode 是另一个终端 agent，自带 Zen 免费模型。注意：
**Zen 免费档只能在 OpenCode 客户端内用，不能当通用 API
provider 塞给 Pi**（直连返回 429）。正确姿势是整任务委托
给 OpenCode，与 Pi 并列当打工人。

```bash
npm install -g opencode-ai
opencode --version
opencode auth login              # 设备码登录，免费账号即可，不绑卡
opencode models | grep -i free   # 看当前免费模型（目录轮换，别记死名单）
timeout 120 opencode run -m opencode/<免费模型ID> "只回 PONG" </dev/null
```

### 方案 C：Kilo / OpenRouter 免费池（直连 provider）

注册拿免费 key，在 Pi 的 models.json 里加 provider（第三节模板）。
OpenRouter 免费档约 50 次/天，Pi 工具循环很耗额度，只作备选；
Kilo 免费池额度相对宽。key 只放环境变量，不要写进分享文件。

### 方案 D：本地模型（Ollama 等，零额度焦虑）

有显卡的机器可跑本地模型，baseUrl 指向
`http://localhost:11434/v1`（Ollama），配置方法同第三节。
速度和质量看硬件，适合隐私敏感的粗活。

---

## 三、配置 Pi

Pi 配置目录：`~/.pi/agent/`（Windows：`%USERPROFILE%\.pi\agent\`，
可用环境变量 `PI_CODING_AGENT_DIR` 改位置）。

| 文件 | 作用 |
|---|---|
| `models.json` | 自定义 provider 与模型（本文重点） |
| `settings.json` | 默认 provider/模型等全局设置 |
| `auth.json` | `/login` 登录的凭据（不要分享、不要手改） |
| `AGENTS.md` | 给 Pi 的长期指令（可选） |

### 1. 写 models.json（以 Magpie 为例）

先备份再改，改坏能回滚：

```bash
mkdir -p ~/.pi/agent
cp ~/.pi/agent/models.json ~/.pi/agent/models.json.bak 2>/dev/null || true
```

`~/.pi/agent/models.json` 内容（把占位符换成你自己的；
包里 `examples/models.json.example` 是同一份模板）：

```json
{
  "providers": {
    "magpie": {
      "name": "Magpie (local gateway)",
      "baseUrl": "http://127.0.0.1:3425/v1",
      "api": "openai-completions",
      "apiKey": "$MAGPIE_API_KEY",
      "models": [
        {
          "id": "YOUR_FREE_MODEL_ID",
          "name": "Free model via Magpie",
          "reasoning": false,
          "input": ["text"],
          "contextWindow": 200000,
          "maxTokens": 8192,
          "cost": { "input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0 }
        }
      ]
    }
  }
}
```

字段说明：

- `baseUrl`：网关地址。Magpie 默认 `http://127.0.0.1:3425/v1`。
- `api`：协议类型，OpenAI 兼容网关填 `openai-completions`。
- `apiKey`：写 `"$MAGPIE_API_KEY"` 表示从环境变量读（带 `$` 前缀
  才会展开，不带就是字面字符串）。本地网关可填任意值：
  `export MAGPIE_API_KEY=magpie`。直连云端 provider 时
  这里放对应环境变量名，真 key 只进环境变量/密钥管理，不进文件分享。
- `models[].id`：必须与网关 `/v1/models` 返回的 id 完全一致，
  写错就 404。免费模型 id 会轮换，失效时重新查目录更新。
- `contextWindow` / `maxTokens`：按模型实际值填，填大了会报错，
  不确定就填保守值（如 128000 / 8192）。
- `cost` 全 0：免费档标记，方便 Pi 统计时区分。

多 provider 就在 `providers` 里并列加（如再加 `kilo`、
`openrouter`），每个 provider 独立 baseUrl/apiKey/models。

### 2. 写 settings.json（默认模型）

`~/.pi/agent/settings.json`（模板见 `examples/settings.json.example`）：

```json
{
  "defaultProvider": "magpie",
  "defaultModel": "YOUR_FREE_MODEL_ID"
}
```

这样裸跑 `pi -p "任务"` 就自动走免费档，不用每次指定模型。

### 3. 环境变量持久化

```bash
echo 'export MAGPIE_API_KEY=magpie' >> ~/.bashrc   # zsh 用 ~/.zshrc
source ~/.bashrc
```

直连云端免费池时同理：`export OPENROUTER_API_KEY=YOUR_KEY`
（真 key 不要写进任何要分享的文件、截图、仓库）。

### 4. 验证配置

```bash
pi --list-models            # 应能看到 magpie/YOUR_FREE_MODEL_ID
pi --list-models magpie     # 只看该 provider
python3 -m json.tool ~/.pi/agent/models.json > /dev/null && echo JSON_OK
```

模型不出现在列表里，九成是 apiKey 环境变量没设（当前终端
没 source）或 JSON 语法错。改完 models.json 不用重启，
Pi 下次调用自动重读。

---

## 四、冒烟测试（装完必跑，三步）

```bash
# 1. 网关探活（方案 A）
curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://127.0.0.1:3425/v1/models

# 2. 纯文本冒烟（不带工具，最快）
timeout 60 pi -p --no-session --no-tools "只回 PONG" </dev/null

# 3. 带工具冒烟（验证 bash/文件工具链）
timeout 120 pi -p --no-session "运行 echo PI_OK 并把输出原样告诉我" </dev/null
```

三步都过（200/401 → PONG → PI_OK）才算通道通。
包里 `scripts/smoke-test.sh` 把这三步串成了一个脚本。

**关键坑：Pi 非交互调用必须关闭 stdin（`</dev/null`）并设
timeout，否则会挂死**——这是最常见的「Pi 卡住」原因。

---

## 五、日常调用（标准形）

```bash
# 通用任务（带工具：抓取、跑脚本、写文件）
timeout 300 pi -p --no-session "任务提示词：写明输入、输出格式、落盘路径" </dev/null

# 纯文本生成（小说/文案，加 --no-tools 省轮次更快）
timeout 120 pi -p --no-session --no-tools "写一篇400字短篇，含旁白+2角色对话" </dev/null

# 指定模型（临时换一个免费模型）
timeout 300 pi -p --no-session --provider magpie --model YOUR_FREE_MODEL_ID "任务" </dev/null

# 代码粗活走 OpenCode
timeout 600 opencode run -m opencode/<免费模型ID> "任务提示词" </dev/null
```

常用参数：

| 参数 | 作用 |
|---|---|
| `-p` / `--print` | 非交互模式，跑完退出（打工模式必备） |
| `--no-session` | 不保存会话，干净利落 |
| `--no-tools` | 禁用工具，纯文本生成更快更省额度 |
| `--provider` / `--model` | 临时指定 provider/模型（model 可写 `provider/id`） |
| `--thinking off\|low\|medium\|high` | 思考深度，粗活设 low/off 省额度 |
| `--append-system-prompt "…"` | 追加系统指令（如固定输出格式） |

提示词要点：给明确的输入来源、输出格式、落盘路径、
字数/条数上限。免费弱模型怕模糊指令，规格越死结果越稳。
长提示词写进文件再让 Pi 读，或用 heredoc 传参，避免引号地狱。

---

## 六、任务路由表

原则：能用 Pi 就用 Pi，默认不问用户，直接分流。

| 任务 | 默认路由 | 强模型保留 |
|---|---|---|
| 资讯抓取/整理（论坛/热榜/求职扫描） | Pi 抓取/筛选/去重/起草 | 核对去重、窗口、链接真实性后交付 |
| 小说/故事/口播稿生成 | Pi 写 | 润色审核；长篇先出设定表再分段交 Pi |
| 声音合成（TTS 脚本执行） | Pi 执行合成脚本 | 查输出文件时长/大小后交付 |
| 文案初稿（选题/推广/发布文案） | Pi 起草 | 事实核实、红线审查、发布 |
| 链接初筛（GitHub/X 摘要、卖点提炼） | Pi/OpenCode 初筛 | 审计结论、是否安装、数字复核 |
| 代码粗活（初稿/测试/文档/翻译） | OpenCode 优先，Pi 备选 | 审计、复测、推送 |
| 资料批量整理（切分/标注/归类/去重） | Pi/OpenCode | 抽检 |
| 健康检查/巡逻（公开页） | 本地零词元脚本优先 | 异常排查修复 |
| 注册/登录/付款/验证码/授权 | ❌ 不交 Pi | 强模型或用户本人；付款先问 |
| 密钥相关（API key/订阅链接） | ❌ 不交 Pi | 强模型 |
| 审计结论/是否安装推送 | ❌ Pi 只可起草 | 强模型独立判断 |

---

## 七、流水线示例

### 示例 1：资讯速报（定时任务）

1. Pi 抓取目标论坛/站点 → 筛选 → 与 seen.jsonl 去重 → 起草报告
2. 强模型核对：去重文件、时间窗口、链接能打开、无编造数字
3. 交付，报告末尾标注路由
4. Pi 抓取被登录墙/反爬挡住时，强模型只做最小抓取，
   原始材料交回 Pi 整理，不要全程代做

定时任务里直接把「先委托 Pi 抓取起草，强模型只审核交付」
写进任务指令，涉登录/密钥的巡检保持强模型或本地脚本。

### 示例 2：小说 → 多音色有声书

1. Pi 写稿（旁白+角色对话格式，实测 9 秒/400 字）
2. 强模型审核文本（或用户确认）
3. Pi 执行合成脚本（如 Novel2voice 的 auto_cast.py：
   自动分角色、每人独立音色、characters.json 跨章不漂移）
4. 强模型查音频文件存在/时长/大小后交付

### 示例 3：链接初筛

用户丢一个 GitHub/X 链接 → Pi 抓 README/帖子做摘要、提炼卖点、
列风险点 → 强模型复核关键数字（stars/价格/许可证）→ 给结论。

---

## 八、兜底顺序（固定）

1. Pi（主免费通道）→ 2. OpenCode 免费档 → 3. Pi 备选 provider
（Kilo/OpenRouter）→ 4. 强模型本体。

每级失败先记录失败原因再降级，不静默换路；
失败原因写进报告（如「Pi 抓取被登录墙挡，强模型最小抓取后交 Pi 整理」）。

---

## 九、日志验证（声称省词元前必查）

- 探活：网关端口返回 200/401 均算活；Pi 冒烟回 PONG。
- 查实际用量：网关用量日志 / Pi session 记录，确认任务真跑在
  免费路由上。**没有日志证据不得声称「已用 Pi 省词元」。**
- 结果独立验证：代码跑测试、文件查落盘、音频查时长、
  资讯查去重与链接。agent 自报成功不算数。
- 报告必带路由标注行，格式：
  `路由：Pi（免费档）起草，强模型审核交付`；走兜底写明哪一级、为什么。

---

## 十、排障速查

| 症状 | 先查 | 处理 |
|---|---|---|
| `pi: command not found` | `npm config get prefix`、PATH | 把 `<prefix>/bin` 或 `~/.local/bin` 加进 PATH，重开终端 |
| Pi 调用挂死无输出 | 有没有 `</dev/null` | 非交互调用必加 `</dev/null` + `timeout` |
| 冒烟超时 | 网关探活 curl | 000=网关没启动，先启动 Magpie；401=活但要 key，查环境变量 |
| 模型不在 `--list-models` | apiKey 环境变量、JSON 语法 | `python3 -m json.tool` 验 JSON；当前终端 source 一下 profile |
| 404 model not found | models.json 的 id 与网关目录 | 重新 curl `/v1/models` 对 id，免费模型会轮换下线 |
| 429 限流 | 免费额度 | 等额度恢复或切备选 provider/OpenCode；批量任务先小样 |
| 输出跑偏/编造数字 | 提示词规格、任务粒度 | 规格写死（格式/上限/落盘路径）；数字强模型抽查原件 |
| 工具循环烧额度 | 任务是否太长链 | 超约 10 轮工具调用拆小，或强模型主导 |
| Zen 模型直连 429 | 是不是把 Zen 当 provider 塞给 Pi | Zen 只能整任务委托 OpenCode 客户端 |
| 改配置不生效 | 改的是不是 `~/.pi/agent/` 下文件 | Pi 自动重读 models.json；确认没改错目录/备份文件 |

---

## 十一、注意事项

- **非敏感原则**：免费模型可能留存/训练数据。密钥、账号、
  私人资料、未公开代码永不进 Pi/OpenCode 提示词。
- **弱模型边界**：工具循环超过约 10 轮的长链任务易跑偏/烧额度，
  拆小或强模型主导；判断型结论永远强模型做。
- **stdin 必须关闭**：所有 Pi/OpenCode 非交互调用加 `</dev/null`
  并设 timeout，否则挂死。
- **额度意识**：免费池有日/时限额，批量任务先小样验证再放量；
  OpenRouter 50/天不作常规兜底。
- **数字复核**：Pi 报告的 stars、价格、分数等数字，强模型抽查
  原始来源再交付，防幻觉。
- **配置分享安全**：分享 models.json 前把 apiKey 换成
  `$ENV_VAR` 占位；auth.json 永不分享。
- **定时任务**：资讯类 cron 直接把「先委托 Pi」写进任务指令，
  强模型只审核交付；涉登录/密钥的巡检保持强模型或本地脚本。


## 附：手机远程访问（可选）

- 隧道先选后做：按 `TUNNEL.md` 开头问答式引导逐题问用户（域名？固定地址？VPN？VPS？），默认 opentunnel 免域名，Cloudflare/Tailscale/VPS 为可选，选完只走对应清单逐步引导。
- 可选固定域名：Cloudflare 绑定见 `CLOUDFLARE-PI.md`，不需要固定域名就跳过。
- 保活：3 分钟零词元探活 + 开机自启，见 `TUNNEL.md` 与 `scripts/ensure-services.sh`。
