# 🛠️ Pi Magpie Workshop

> Let the free Pi model do the grunt work — news, novels, TTS, copy, rough code — while a strong model only reviews.

**免费模型 Pi 干粗活，强模型当老板娘只审核交付，省付费词元。**
从安装 Pi、配置 Magpie 免费网关、开隧道保活，到日常调用，小白照 `REPLICATE.md` 一步步复刻。

![Release](https://img.shields.io/github/v/release/jangviktor-web/pi-magpie-workshop) ![Stars](https://img.shields.io/github/stars/jangviktor-web/pi-magpie-workshop)

让免费模型 Pi 干粗活，强模型当老板娘只审核交付，省付费词元。
从安装 Pi、配置免费模型、到日常调用，全流程都在 SKILL.md。

## 包里有什么

| 文件 | 内容 |
|---|---|
| `SKILL.md` | 全流程：前置 → 装 Pi → 接免费通道（Magpie/OpenCode Zen/Kilo/OpenRouter/本地）→ 配置 models.json/settings.json → 冒烟验证 → 调用命令 → 路由表 → 流水线示例 → 兜底 → 日志验证 → 排障速查 |
| `examples/models.json.example` | Pi provider 配置模板（密钥全是 `$ENV_VAR` 占位） |
| `examples/settings.json.example` | Pi 默认模型配置模板 |
| `scripts/smoke-test.sh` | 三步冒烟：网关探活 → 纯文本 PONG → 带工具 PI_OK |
| `REPLICATE.md` | 小白复刻清单：照实际配置一步步搭（全景图→安装→配置→隧道→保活→验收） |
| `MAGPIE.md` | Magpie 安装→插件→登录→接 Pi→保活→排障，附录含配置字段/插件配置/模型路由/额度/鉴权/日志详解 |
| `TUNNEL.md` | 开隧道+保活：先问答选方案（opentunnel 默认/Cloudflare 可选/Tailscale/VPS），再按清单逐步引导 |
| `CLOUDFLARE-PI.md` | 可选：Cloudflare 域名绑定逐步清单（不需要固定域名可跳过） |

## 快速开始（5 分钟）

```bash
# 1. 装 Pi（Node.js >= 22.19）
npm install -g --ignore-scripts @earendil-works/pi-coding-agent
pi --version

# 2. 装 Magpie 网关并添加一个免费 provider（详见 SKILL.md 第二节）
curl -fsSL https://usemagpie.ai/install.sh -o /tmp/magpie-install.sh
less /tmp/magpie-install.sh && sh /tmp/magpie-install.sh
magpie   # 界面里 Providers -> Add provider，添加免费通道

# 3. 配置 Pi 指向本地网关
mkdir -p ~/.pi/agent
cp examples/models.json.example ~/.pi/agent/models.json
cp examples/settings.json.example ~/.pi/agent/settings.json
# 把两个文件里的 YOUR_FREE_MODEL_ID 换成网关 /v1/models 返回的真实免费模型 id
export MAGPIE_API_KEY=magpie

# 4. 冒烟验证
bash scripts/smoke-test.sh

# 5. 开干
timeout 300 pi -p --no-session "你的粗活任务：写明输入、输出格式、落盘路径" </dev/null
```

## 用法（给 agent 装技能）

把整个 `pi-worker-pipeline/` 放进你的 agent 技能目录
（如 Muse 的 `~/workspace/custom-skills/pi-worker-pipeline/`，
或 OpenClaw/Pi 的 skills 目录），之后资讯抓取、小说生成、
声音合成、文案初稿、链接初筛、代码粗活会自动分流给 Pi，
强模型只审核交付。

## 实测数据

- 资讯抓取：46 秒抓 Hacker News Top 30 筛 5 条，分数核实无编造
- 小说生成：9.4 秒写 403 字，旁白+对话格式可直喂 TTS
- 声音合成：Pi 独立跑多音色合成脚本，58 秒 11 段全成功

## 安全

免费模型可能留存/训练数据：只喂非敏感内容，密钥、账号、
私人资料永不进提示词。配置模板里密钥全是环境变量占位，
分享前不要把真 key 写进去；`~/.pi/agent/auth.json` 永不分享。

