<p align="center"><img src="assets/icon.webp" width="160" alt="Pi Magpie Workshop 图标"></p>

<h1 align="center">Pi Magpie Workshop</h1>

<p align="center"><b>免费模型 Pi 干粗活，强模型当老板娘只审核交付，省付费词元。</b></p>
<p align="center"><i>Let the free Pi model do the grunt work — news, novels, TTS, copy, rough code — while a strong model only reviews.</i></p>

<p align="center">
  <img src="https://img.shields.io/github/v/release/jangviktor-web/pi-magpie-workshop" alt="Release">
  <img src="https://img.shields.io/github/stars/jangviktor-web/pi-magpie-workshop" alt="Stars">
  <img src="https://img.shields.io/badge/cost-free-brightgreen" alt="Free">
  <img src="https://img.shields.io/badge/no--card-required-blue" alt="No card">
</p>

这是一套可复刻的「免费模型打工流水线」：把资讯抓取、小说生成、声音合成（TTS）、文案初稿、链接初筛、代码粗活这类量大、对智能要求不高的活，交给 Pi agent 经 Magpie 免费网关调用免费模型去做；强模型（主 agent）只负责分诊、审核、定稿交付。从安装 Pi、配置 Magpie、开隧道保活，到日常调用与排障，小白照本仓库文档一步步就能搭出同款。

| ✅ 免费通道 | ✅ 小白可复刻 | ✅ 每步可验证 |
|---|---|---|
| 不绑卡、不充值 | 工作坊模板 + 操作手册 | 不过不往下走 |

## 为什么这样分工

粗活占调用量的大头，但对智能要求低；审核调用少，却决定交付质量。全用强模型是词元浪费，全用免费模型质量不可控。

本流水线的切分原则：**按任务密度和质量阈值路由，而不是按「能不能做」路由。**

- 生成交给免费模型：批量、低价值密度、可重试
- 质量闸门放在强模型审核这一步：核对事实、去重、格式、文件落盘后再交付
- 省词元是结果，不是牺牲质量

## 架构

![免费模型打工流水线流程图](assets/flowchart.svg)

组件说明：

| 组件 | 作用 | 说明 |
|---|---|---|
| Pi agent | 执行粗活的 agent | 有 bash/文件/联网工具，能独立跑完抓取、写作、脚本 |
| Magpie 网关 | 本地免费模型网关 | 聚合免费账号额度、模型轮换、用量日志，对外是 OpenAI 兼容接口 |
| 强模型 | 分诊与审核 | 只看结果、核对证据，不亲自干粗活 |
| 隧道（可选） | 手机远程访问 | 默认 opentunnel 免域名；有域名可绑 Cloudflare |
| 保活（可选） | 掉线自修 | 零词元本地脚本定时探活重启，不烧任何模型额度 |

## 快速开始（5 分钟）

前置：Node.js >= 22.19，一台能长期开机的电脑或云主机。

```bash
# 1. 装 Pi
npm install -g --ignore-scripts @earendil-works/pi-coding-agent
pi --version

# 2. 装 Magpie 网关（先审查安装脚本再执行，详见 MAGPIE.md）
curl -fsSL https://usemagpie.ai/install.sh -o /tmp/magpie-install.sh
less /tmp/magpie-install.sh && sh /tmp/magpie-install.sh
magpie   # 打开界面，添加一个免费 provider 并登录免费账号

# 3. 配置 Pi 指向本地网关
mkdir -p ~/.pi/agent
cp examples/models.json.example ~/.pi/agent/models.json
cp examples/settings.json.example ~/.pi/agent/settings.json
# 把模板里的 YOUR_FREE_MODEL_ID 换成网关 /v1/models 返回的真实免费模型 id
# 密钥用环境变量注入，不要把真 key 写进文件：
export MAGPIE_API_KEY="<你的网关键>"

# 4. 冒烟验证（三步：网关探活 → 纯文本 PONG → 带工具 PI_OK）
bash scripts/smoke-test.sh

# 5. 开干：派一个粗活给 Pi
timeout 300 pi -p --no-session "你的粗活任务：写明输入、输出格式、落盘路径" </dev/null
```

注意两个实测坑：

- Pi 调用必须关闭 stdin（`</dev/null`），否则会挂死
- `~/.local/bin` 要在 PATH 里，否则相关工具会误报「未安装」

## 安装配置全流程索引

不知道从哪开始，就按这个顺序读：

| 顺序 | 文档 | 内容 | 适合谁 |
|---|---|---|---|
| 1 | [REPLICATE.md](REPLICATE.md) | 小白复刻清单：全景图 → 装 Pi → 装 Magpie → 插件登录 → 配置字段逐项填 → 隧道 → 保活 → 验收 | 第一次搭，照着做 |
| 2 | [SKILL.md](SKILL.md) | 全流程技能文件：前置 → 接免费通道（Magpie/OpenCode Zen/Kilo/OpenRouter/本地）→ 配置 → 冒烟 → 调用 → 路由 → 兜底 → 日志验证 → 排障 | 给 agent 装技能、查细节 |
| 3 | [MAGPIE.md](MAGPIE.md) | Magpie 安装 → 插件 → 登录免费账号 → 选模型 → 接 Pi → 保活 → 排障；附录含配置字段、插件配置、模型路由组、额度、鉴权、日志详解 | 网关配置与排障 |
| 4 | [TUNNEL.md](TUNNEL.md) | 开隧道 + 保活：先问答选方案，再按清单逐步引导 | 想用手机远程访问 |
| 5 | [CLOUDFLARE-PI.md](CLOUDFLARE-PI.md) | 可选：Cloudflare 域名绑定逐步清单，每阶段有验证与停顿点 | 有域名、要固定地址 |
| 6 | [PROBE.md](PROBE.md) | 探针与保活大白话版：守夜人怎么判活、怎么自动修、重置后怎么恢复、外部监控的坑 | 服务要 7×24 跑、不想半夜被叫醒 |

配置模板在 `examples/`（Pi 的 models/settings、Magpie 的 settings/providers/plugins、cloudflared、Worker 反代、systemd 保活单元），密钥全是环境变量占位，可直接复制改。脚本在 `scripts/`（冒烟测试、保活自修）。

## 任务路由：什么活交给 Pi

原则：能用 Pi 就用 Pi，默认不询问；强模型只做分诊、审核、交付。免费模型可能留存/训练数据，只喂非敏感内容。

| 任务 | 默认路由 | 强模型保留 | 状态 |
|---|---|---|---|
| 资讯抓取/整理（定时速报） | Pi 抓取/筛选/去重/起草 | 核对去重、窗口、格式、无编造后交付 | ✅ 实测 |
| 海外求职扫描 | Pi 抓取/筛选/起草 | 审核交付，永不代投递 | 已固化 |
| 小说生成（短篇/章节初稿/口播稿） | Pi 写 | 润色审核；长篇大纲与人物一致性把控 | ✅ 实测 |
| 声音合成（TTS 多音色） | Pi 执行合成脚本 | 查文件时长大小后交付 | ✅ 实测 |
| 文案初稿（选题/推广文案） | Pi 起草 | 事实核实、红线审查、发布 | 已固化 |
| 链接初筛（GitHub/X 摘要） | Pi 初筛 | 审计结论、数字复核 | 已固化 |
| 代码粗活（初稿/测试/文档/翻译） | Pi 或 OpenCode | 审计、复测、推送 | ✅ 实测 |
| 资料批量整理（切分/标注/去重） | Pi | 抽检 | 已固化 |
| 注册/登录/付款/验证码 | ❌ 不交 Pi | 强模型或用户本人；付款先问 | 硬规则 |
| 密钥相关（订阅链接/API key） | ❌ 不交 Pi | 强模型 | 硬规则 |
| 审计结论/是否安装推送 | ❌ Pi 只可起草 | 强模型独立判断与复测 | 硬规则 |

兜底顺序固定：Pi（Magpie 免费档）→ OpenCode 免费通道 → Pi 备选 provider → 强模型本体。每级失败记录原因再降级，不静默换路。

## 日常调用示例

```bash
export PATH="$HOME/.local/bin:$PATH"

# 资讯抓取整理
timeout 300 pi -p --no-session "抓 Hacker News Top 30，筛免费/开源/AI 相关，输出标题+分数+链接，不要编造" </dev/null

# 小说生成（纯文本加 --no-tools 省轮次）
timeout 120 pi -p --no-session --no-tools "写一篇400字短篇，含旁白和2个角色对话，引号规范" </dev/null

# 代码/文档粗活：写明落盘路径，事后查文件验证
timeout 600 pi -p --no-session "把 ./notes 里的文件按主题归类，清单写到 ./index.md" </dev/null
```

交付前强模型独立验证：代码跑测试、文件查落盘、音频查时长、资讯查去重与链接。agent 自报成功不算数；报告末尾标注实际路由（如「路由：Pi（Magpie免费档）起草，强模型审核交付」）。

## 三条流水线示例

1. **资讯流水线**：Pi 抓取 + 筛选 + 去重 + 起草 → 强模型核对去重文件、时间窗口、链接真实性 → 交付。Pi 抓取被登录墙/反爬挡住时，强模型只做最小抓取，原始材料交回 Pi 整理。
2. **小说 → 多音色有声书**：Pi 写稿（含旁白+角色对话）→ 强模型审核文本 → Pi 执行多音色合成脚本（角色音色档案跨章复用不漂移）→ 强模型查输出文件存在/时长/大小 → 交付。
3. **定时任务**：资讯类定时任务（速报、扫描）的抓取整理先委托 Pi，强模型只审核交付并标注实际路由；涉及登录/密钥的巡检保持强模型；健康检查用零词元本地脚本，不用任何模型。

## 实测数据

以下为真实运行记录（2026-12-21），不是估算：

- **资讯抓取**：46 秒抓 Hacker News Top 30，筛出 5 条免费/开源/AI 资讯，标题与分数独立核实全部对上，无编造
- **小说生成**：9.4 秒写 403 字短篇，旁白 + 2 角色对话格式干净，可直接喂多音色 TTS 合成
- **声音合成**：Pi 独立执行多音色合成（自己看分配、合成、验证），58 秒 11 段全成功，输出 38.8 秒音频
- **README 起草**：本 README 的扩写提纲由 Pi（Magpie 免费档）30 秒起草，强模型审核定稿

### 路由组实测（2026-12-26）

Pi 默认走路由组（如 `group/never-stuck`）而不是单模型，组内按实测速度排序、
前一个限流/超时自动故障转移到下一个。网关短提示 PONG 实测：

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
| ima GLM | 58s 空返回 | 别放前排 |
| Zen / OpenRouter | 429 | 排最后兜底 |

2026-12-26 实测，速度与免费额度会变，**不是永久排名**；照 MAGPIE.md 第 5.1 节的方法自己测一遍再定顺序。

## 手机远程访问与保活（可选）

想在手机上看 Pi/Magpie 页面，或让服务掉线自动恢复，看 [TUNNEL.md](TUNNEL.md)：先回答几个问题选方案（默认 opentunnel，免域名、免账号；有域名可选 Cloudflare 固定地址，见 [CLOUDFLARE-PI.md](CLOUDFLARE-PI.md)），再按清单逐步操作。保活就像给家里派了个**守夜人（探针）**：守夜人每隔 15 秒~1 分钟就敲敲门，看灯亮不亮；灯灭了他自己去点，点不着才叫你。这全是本地脚本干，**不烧任何模型词元**。它怎么判“活”“死”、自动修的顺序、重置后怎么恢复，还有外面那个免费打卡员（UptimeRobot）的坑，都在 [PROBE.md](PROBE.md) 里，小学生都能看懂。暴露到公网前必须先设强密码鉴权，网关不要裸奔。

备用入口：可以用边缘函数（如 Gcore FastEdge）反向代理到主隧道做些短请求探活，
但 chat 长请求/流式会执行超时，不能当主线路，详见 MAGPIE.md A8 节。

## FAQ

**Pi 用的 API 要钱吗？**
不要。Pi 经 Magpie 网关走免费账号的免费模型档，不绑卡、不充值。免费额度会轮换，配置里优先选 `-free` 档模型，不要把模型 id 写死到只剩一个。

**免费模型会不会把我的数据拿去训练？**
可能。免费通道普遍可能留存/训练数据，所以只喂非敏感内容：密钥、账号、私人资料永不进提示词。涉及登录、付款、密钥的活不交 Pi。

**Pi 跑到一半挂死怎么办？**
先查是不是没关 stdin（加 `</dev/null`）；再探活网关 `curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:3425/`（200/401 都算活）；最后看 MAGPIE.md 排障速查（000/401/空目录/429/端口冲突）。

**模型目录是空的 / 报 429？**
多半是免费账号登录过期或额度用完：在 Magpie 界面重新登录，或等额度窗口刷新；流水线有固定兜底顺序，会自动降级到备选通道。

**没有域名能用吗？**
能。隧道默认 opentunnel，免域名；Cloudflare 域名绑定是可选模块，没有域名跳过不影响 Pi 本身。

**怎么知道活真的跑在免费通道上？**
查 Magpie 用量日志和 Pi 会话记录；没有日志证据不要声称省了词元。交付报告标注实际路由，方便抽查。

**能给我的 agent 装成技能吗？**
能。把整个仓库放进 agent 的技能目录（如 Muse 的 `~/workspace/custom-skills/pi-worker-pipeline/`，或 OpenClaw/Pi 的 skills 目录），之后资讯、小说、合成、文案、初筛、代码粗活会自动分流给 Pi，强模型只审核交付。

## 安全与风险

- 免费模型可能留存/训练数据：只喂非敏感内容
- 密钥、账号、订阅链接永不进提示词，永不写进仓库；模板里全是环境变量占位
- `~/.pi/agent/auth.json` 等登录态文件永不分享
- 插件有权限风险：安装前审查来源，非官方插件风险自担；免费账号有被封风险，不要用主力账号冒险
- 网关暴露公网前先设强密码；隧道链接不要公开分享（Pi 页面能执行命令）
- 免费额度不保证：保留兜底通道，关键任务不要只押一条免费路

## 文档目录

| 文件 | 内容 |
|---|---|
| `README.md` | 本文件：介绍、架构、快速开始、路由、实测、FAQ |
| `REPLICATE.md` | 小白复刻清单，一步步搭同款 |
| `SKILL.md` | 全流程技能文件（给 agent 装） |
| `MAGPIE.md` | Magpie 网关安装配置插件额度鉴权日志详解 |
| `TUNNEL.md` | 隧道选型问答 + 保活自修 |
| `PROBE.md` | 守夜人怎么守门：探针怎么判活、怎么自动修、重置后怎么恢复，外部监控 UptimeRobot 免费版的坑（小学生都能看懂） |
| `CLOUDFLARE-PI.md` | 可选：Cloudflare 域名绑定清单 |
| `examples/` | 配置模板（密钥全占位） |
| `scripts/` | 冒烟测试、保活脚本 |
| `CHANGELOG.md` | 变更日志：每版加了什么、为什么、你要做什么（大白话） |
| `LICENSE` | MIT 许可证（版权人 jangviktor-web，2026） |

## 版本

当前版本 v0.1.1（2026-12-29）。更新说明见 [Releases](https://github.com/jangviktor-web/pi-magpie-workshop/releases)。

本次更新要点：

- 新增 PROBE.md（小学生大白话版）：本地守夜人（探针）每 15 秒~1 分钟敲门，401/200/307 都算活、000 才算死；状态码判读表（大白话版）；自愈顺序：探本地 → 拉服务 → 查闹钟 timer 丢没丢 → 丢了先重装闹钟再拉服务 → 探外网 your-domain.example → route_conflict 冲突退避等下一轮、别硬重启；重置恢复清单（房子被清空重装但仓库 home 还在）；外部监控 UptimeRobot 免费版的坑：最小间隔 5 分钟、不能自定义期望状态码、401 入口会被误报 Down、监控 200/307 的同隧道入口间接覆盖、告警靠邮箱；静默自修，修不好才报人（连续 3 轮失败才告警）。
- 新增 scripts/probe-ensure.sh.example 与 examples/systemd/magpie-keepalive.{service,timer}.example：flock 防并发、401/200 判活、timer 丢失自动重装、连续 3 轮失败才告警、日志防膨胀
- 新增 ima（腾讯 ima 免费模型）与 freepi 社区插件接入说明，含复用已有登录态与 ima cookie 字段不全（模型失效 / 1411 类错误）的排障坑
- 新增 Pi 共享技能目录说明：skills 目录可指向主 agent 技能目录，凭据放本机配置文件（600）不进仓库
- 新增路由组（如 `group/never-stuck`）实测表与自测方法：按实测速度排序自动故障转移
- 提醒模型命名空间会变：改配置前先 `magpie models` 核对 id，不写死旧 id
- 分清网页登录 key 与网关 API key（`magpie gateway-key` 查看/轮换）
- 新增 FastEdge 类边缘函数备用反代说明（只适合短请求，不能当主线路）
- 新增 LICENSE（MIT，版权人 jangviktor-web，2026）
