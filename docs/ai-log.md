# 《如何开船》协作日志

最新记录放在最前面，编号接续[原日志 LOG-038](ai-log-xianyan/ai-log-xianyan-2026-12-07.md)。当前状态看[开发索引](dev.md)。此前按成员归档的 [xianyan](ai-log-xianyan/) 和 [haye](ai-log-haye/) 记录保留原位。

## LOG-043 · 2026-12-17 · 工单 07 前两批、3 槽位存档与手枪交互升级

**开始时的基线**　本地同步远端 `origin/main` 至 `c5aac0c`（椰影湾第九版代码与文档归档）。本地 `project.godot`、`addons/godot_mcp/` 与 `assets/水/coastal_water_preview.tscn` 为开发调试本地文件，未纳入功能改动。

**玩家已确认的取舍与试玩修正**

1. 在 [剧情与数值分析页](../narrative_and_faust_analysis.html) 新增与 TTK 沙盒联动的**载具耐久拉表与三头鲨生存模拟器**（`#sec-sandbox-hull`）。
2. 工单 07 未决项拍板：① **§05 地图传送**：测试期保留总开关，正式 Demo 禁用主动传送；② **§07 饱食度回血**：`>= 50` 触发自动回血，`< 50` 停止；③ 按批次先实现并试玩，暂不提交 Git。
3. 实机试玩连续反馈并当场修复：
   - OP 快捷键由 `F8`（Godot 停止运行）→ `F9`（Godot 暂停进程）最终定为 **小键盘 `*`（`KEY_KP_MULTIPLY`）**；
   - 修复海中游近木舟无法爬回与未解锁木舟零提示（放宽四向爬船包络至 `±2.9m × ±3.9m`，不吞 `boat` 焦点的 `E` 键，补清晰提示）；
   - 修复水面无法起跳导致难上礁石/岸边（[lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd) 水面起跳 `6.6 m/s`、`0.35 s` 冷却、无空中二段跳）；
   - 修复击败钳将军并解锁船后再次召唤钳将军导致无法上船/掌舵（解除 `duel.kind == 2` 硬限制，改为按 `data.boat` 放行，并把 Boss 战期间 OP 标识移至右上角避免遮挡血条）；
   - 去掉鼠标右键闪避，仅保留 `Ctrl`（手柄 LB）闪避，腾出鼠标右键给手枪轻度举枪瞄准（ADS）。
4. 存档机制定案：**椰影湾 3 槽位 + 暂停菜单（`Esc`）管理 + 通用 `SaveStore` 底层（供后续联机 L-12 复用）+ 保存非战斗实时坐标、生命/饱食度与木舟停泊位**，槽位 1 自动兼容迁移旧版 `coconut_bay_v3.json`。
5. 手枪全面优化（P0 + P1 + P2）并加入环境物品射击交互（枪击树上椰子/树果/灌木浆果掉落可拾取等）。

**本次实际改动清单**

| 模块 | 改动文件 | 主要内容 |
|---|---|---|
| 数值分析页 | [narrative_and_faust_analysis.html](../narrative_and_faust_analysis.html) | 新增 `#sec-sandbox-hull` 载具耐久度拉表、五档载具与三头鲨各头咬船生存计算器，并与 TTK 沙盒联动。 |
| 工单 07 第一批：自由甲板、水中起跳、OP 与木舟耐久 | [canoe.gd](../scripts/vehicles/canoe.gd)、[shore_prototype.gd](../scripts/prototype/shore_prototype.gd)、[island_op.gd](../assets/岛屿/lagoon_island/island_op.gd)、[lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd)、[voyage.gd](../assets/岛屿/lagoon_island/voyage.gd)、[night_fishing.gd](../assets/岛屿/lagoon_island/night_fishing.gd)、[island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)、[island_focus.gd](../assets/岛屿/lagoon_island/island_focus.gd)、[island_controls.gd](../assets/岛屿/lagoon_island/island_controls.gd)、[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)、[island_angling.gd](../assets/岛屿/lagoon_island/island_angling.gd) | 抽离共享木舟耐久/沉没/四向水中爬船/甲板边界逻辑并接入双端；取消首岛 `DECK` 逐帧锁位，支持自由甲板走动、随时跳水不重置船、四向水中爬船、水面跳跃、船上 `Q` 防误丢与偏离泊位提示；新增小键盘 `*` 隔离 OP 面板（5 个测试起点、生命/饱食度调节、模拟咬船/沉船、重置）；实现 `100` 耐久、沉船禁爬与栈桥 `E` 同局无复制重召（补 `PhysicsServer3D` 服务端重置）。 |
| 工单 07 第二批：钳将军与夺命三头鲨重做 | [island_tides.gd](../assets/岛屿/lagoon_island/island_tides.gd)、[island_encounter.gd](../assets/岛屿/lagoon_island/island_encounter.gd) | 钳将军改为「水面隆起 → 15 股错峰外挤破水 → `1.35s` 余波涟漪」三段式演出；蜜獾与钳将军升级平滑转向、侧移与左右钳自适应，移除定时假命中，改为真实碰撞与 `TRACK/TELL` 贴身碰撞（`OPEN` 期关闭、单招严格去重）；三头鲨改为实时绕船游弋、左咬 `-25` / 中激流 `-10` / 右重撞 `-30` + 船体冲量、侧舷预警、甲板对侧避伤、改航咬空 `0` 伤、浅水缩短冲撞（`0.58×`）与半伤（`0.5×`）、致命咬沉不秒人且游出深海脱战。 |
| 通用存档底层与 3 槽位热重载 | [save_store.gd](../scripts/save/save_store.gd)、[island_state.gd](../assets/岛屿/lagoon_island/island_state.gd)、[shore_pack.gd](../assets/岛屿/lagoon_island/shore_pack.gd)、[island_run.gd](../assets/岛屿/lagoon_island/island_run.gd)、[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)、[canoe.gd](../scripts/vehicles/canoe.gd) | 新增共享 `SaveStore`（原子写盘 + 回读校验 + `.previous` 轮转 + 损坏/高版本 `write_locked` 拒写 + `WorldSave`/`PlayerRecord` 预留）；椰影湾升级 3 槽位（`user://worlds/slot_1..3/save.json`），槽位 1 自动迁移旧档；保存非战斗实时坐标、生命/饱食度、在船状态与木舟停泊位，支持暂停菜单（`Esc`）手动保存、热重载切槽、新建、带二次确认的重置/删除及 25 秒安全自动存档。 |
| 手枪升级与环境射击交互 | [shore_shot_fx.gd](../scripts/prototype/shore_shot_fx.gd)、[shore_hud.gd](../scripts/prototype/shore_hud.gd)、[player.gd](../assets/角色/player.gd)、[shore_prototype.gd](../scripts/prototype/shore_prototype.gd)、[island_sound.gd](../assets/岛屿/lagoon_island/island_sound.gd)、[island_sidearm.gd](../assets/岛屿/lagoon_island/island_sidearm.gd)、[island_encounter.gd](../assets/岛屿/lagoon_island/island_encounter.gd)、[island_hud.gd](../assets/岛屿/lagoon_island/island_hud.gd)、[ecology.gd](../assets/岛屿/lagoon_island/ecology.gd)、[island_run.gd](../assets/岛屿/lagoon_island/island_run.gd) | 统一手枪与 Boss 受击节奏（`0.20s ≤ 0.222s`）消除连点吞子弹；合并 Boss 战双准星；接通镜头弹簧回正后坐、右键 `1.08×` 轻度 ADS、12 发弹匣与自动/智能 `R` 换弹（切槽打断不补弹）、潮印枪口蓝光与强化弹效；升级星芒火光/动态光/薄烟/黄铜抛壳/高速曳光/分层 4 变体枪声/弱点金叉暴击与蟹壳跳弹；新增射击树上椰子/树果/浆果击落为可拾取实体掉落、踢飞地面掉落物、篝火火花与水面/岩壁/沙地材质反馈。同时修复外部相机下第一人称枪口误取腰间挂点与拔枪自动缩角两处旧缺陷。 |
| 自动化专项与门禁 | [boat_op_check.gd](../tools/lagoon/boat_op_check.gd)、[boss_rework_check.gd](../tools/lagoon/boss_rework_check.gd)、[save_system_check.gd](../tools/lagoon/save_system_check.gd)、[pistol_upgrade_check.gd](../tools/lagoon/pistol_upgrade_check.gd)、[verify.ps1](../tools/lagoon/verify.ps1) | 新增 4 项椰影湾无头专项测试（共 195 项新断言）并登记进 `verify.ps1`。 |

**验证结果（自动检查 vs 实机试玩分别记录）**

- **海岸原型全量回归**（`tools/run_checks.ps1`）：**6 / 6 PASS**（`shore_water_zones`、`shore_ecology`、`shore_firearm`、`shore_camp`、`asset_audit`、`shore_lan` 含木舟双人乘客与换座）。
- **椰影湾全量回归**：**12 / 12 PASS**（0 Error / 0 Warning）——`pistol_upgrade`（30/30）、`save_system`（45/45）、`boat_op`（58/58）、`boss_rework`（62/62），以及 `reuse`、`options`、`tide`、`reef`、`staging_edges`、`voyage`、`normal`、`island`（三 Boss 全程通关）。
- **玩家已试玩并确认修复**：OP 快捷键改小键盘 `*`、海中爬船、水面起跳、再召钳将军登船、去除右键闪避。
- **待玩家实机最终复验**：钳将军破水自然度、三头鲨咬船摇晃与侧舷可读性、3 槽位热切手感、手枪视听与枪击树果掉落手感。

**未实施与下次接手**　尚未实施工单 07 **第三批**（§03 一级小屋重低音与球状烟团、§06 零级篝火长按单烤与一级烤架外卖订单、§07 饱食度 `>= 50` 自动消耗回血）与 **第四批**（§05 俯视地图与传送开关）；本轮代码、专项回归与文档已随本轮提交归档至 `main`。

## LOG-042 · 2026-12-16 · 两段录像改为仅本地保存

- 用户确认从最后一次归档提交中移除演出实录和交互复测视频。两段原件保留在本地，由 [.gitignore](../.gitignore) 精确排除。截图、日志与其他资源保留。
- [工单 06](工单_06_椰影湾演出与交互反馈.md)、[交付说明](../art_source/岛屿/交付说明.md)及 [Design](../design.md) 改为引用仓库中的截图与测试记录。此变更不涉及玩法。
- 核对本地文件哈希、Git 跟踪范围和文档链接。仅替换最后的归档提交，若远端主分支已变化则停止推送。

## LOG-041 · 2026-12-16 · 第九版 Git 归档

- **范围**　通过已有 SSH 远端 `origin` 同步 `HAYE158/how-to-ship` 的 `main`。保留 `art_source/` 下的正式归档，含用户确认保留的 11 张与检查目录同内容的配图。排除 `.check/` 和 `.checks/`，本地截图保留。
- **提交**　`170f28c` 收录既有第九版程序、场景、资源、工具与测试，并补充 `.check/` 忽略规则。本次文档提交收录项目说明、工单、正式实机资料及[开发索引](dev.md)。此次归档没有实施工单 07。
- **核对**　对照远端起点 `7ff8792`、归档范围和文档链接。上传结果以远端分支记录为准。本次不涉及玩法试验，工单 06 仍待调整。

## LOG-040 · 2026-12-16 · 第九版试玩反馈与三项定案

**玩家已确认**

1. 沿用测试场木舟，甲板自由走动，随时可以跳下水，也能从水里爬回来。
2. 首岛木舟有耐久。三头鲨咬坏船会导致沉没，回营后可以重新召船。更新了过去「船损留给后续岛屿」的约定。
3. 白耳朵任务按亲手击倒普通兔计数，取消必须拾取的旧条件。对应 LOG-039 末尾的疑问。

**反馈和证据**　[工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md)依次记录船、Boss、小屋落地、OP、俯视地图、烹饪与订单、饱食度回血。两处场景确实引用同一份木舟，甲板角色固定和离船仅限泊位来自首岛控制逻辑。玩家当时无法下船的完整条件尚未复现。PRD §9 已有三头分工、停船换位与浅水策略，明确咬船及首岛耐久来自本次反馈。

**文件与范围**　新增工单 07，修改[工单 06](工单_06_椰影湾演出与交互反馈.md)、[首页](../README.md)、[开发索引](dev.md)、[任务池](task.md)、[PRD](../PRD.md)、[Design](../design.md)、[交付说明](../art_source/岛屿/交付说明.md)和本日志。PRD 更新至 v0.2.31，Design §4.18 为开发前补记。游戏仍为第九版。

**验证**　核对场景资源、输入与角色位置、船权、战斗、营地、进食和旧回归证据。检查 52 份 Markdown，未发现相对链接缺失或歧义，渲染后 37 处章节跳转均有效。只更新文档，未改游戏、资源或存档，未重跑游戏测试，未提交 Git。

**下一步建议**　先用隔离测试进度复现船上操作。船损数值与重召等待、OP 工具范围、订单结款、回血比例及 50% 临界值都未确定。建议顺序和用例见工单，未排期。

## LOG-039 · 2026-12-16 · 确认分工与整理第九版文档

**用户决定**

- 采用搭档模式 C。用户参与体验、取舍和试玩，从能看懂并验证的小改动开始逐步接手。Codex 前期承担主要实现、解释和验证。
- 用户已试玩椰影湾第九版并发现问题。[工单 06](工单_06_椰影湾演出与交互反馈.md)从「待体验验收」改为「待调整」。没有把先前的自动化通过记为玩家通过。

**开始时的工程**

本机 `main` 的 HEAD 为 `7ff8792`。本轮开始前已有未提交的 PRD、Design、岛屿资源、脚本、测试、工单和日志。本次按工作区核对，以改动前的文档副本区分本次编辑。第九版功能、交互复测及视频均为已有成果。保留 PRD v0.2.30 与 Design v0.25 的功能版本号。

**实际文档改动**　相对于本轮开始时的工作区，新增 3 份、修改 14 份 Markdown。

| 文件 | 这次做了什么 |
|---|---|
| 新增 [README](../README.md)、[开发索引](dev.md) 和本日志 | 给首次试玩和后续接手分别提供入口，补充场景、脚本、测试与历史文档的对应关系。 |
| [AGENTS](../AGENTS.md) | 写入搭档模式、反馈与复测记录方式。保留测试场复用和双路径验证约定。 |
| [PRD](../PRD.md)、[Design](../design.md) | 分开首岛现状、历史原型与正式版规划。校正虾蟹拾取、制饵、首胜条件及存档说明，将长期待调参数分组，标出钥匙、肉价与隐藏任务的实现差异。将 Design 中 18 处指向 PRD 旧行号的链接改为章节链接。 |
| [工单 06](工单_06_椰影湾演出与交互反馈.md)、[交付说明](../art_source/岛屿/交付说明.md) | 更新试玩状态，区分旧版 11 项总日志、后加的 `reuse` 专项与现有 12 项脚本。分列首岛、测试场和其他专项的范围。 |
| [长期任务池](task.md)、[12 月 7 日 Dev](dev-xianyan/dev-xianyan-2026-12-07.md) | 补上单机已实现部分与剩余范围，标明旧 F5 入口所属日期。保留原排期和历史结论。 |
| [场景流程](岛屿场景优化流程.md)、[探索路线](潟湖岛探索设计_待审批.md)、[椰影岛素材](../assets/岛屿/椰影岛/README.md) | 理清第六、七、九版源图及打包顺序，标明 A–G 已批准，区分早期地图和当前场景。 |
| [调色板](stylized_palette.md)、[模板入口](../docs_prompt/README.md) | 更新模型规范引用，修正模板目录和项目文件的对应关系。修复 [Design 模板](../docs_prompt/02-design.md) 和 [README 模板](../docs_prompt/04-readme.md) 中嵌套代码块提前结束的问题，清理示例路径。 |

**验证与边界**

核对 `project.godot`、场景挂载、运行时组件、按键与存档分支、测试脚本及既有日志。本机示例程序执行 `--version` 返回 `4.7.2.stable.official.ed1daf0bf`。执行 `python tools/check_doc_links.py`，并用 Pandoc 按 GitHub 风格渲染 Markdown 后复核相对路径和章节跳转。

检查覆盖 51 份 Markdown。文件链接无缺失或歧义，渲染后 27 处章节跳转均能找到目标。对比开始时的清单，非 Markdown 文件的 Git 状态未变化。

工程内只改 Markdown。未启动游戏、重建地图、重跑玩法回归、修改玩家存档或提交 Git。12 月 15 日的数据均来自原记录。

**下次接手**　按工单反馈补齐复现条件，再安排对应调整与复验。另有一处独立差异，白耳朵任务的实际计数时点与旧需求不同，见 [PRD §3](../PRD.md#3-营地升级与岛内-npc)。该差异没有被认定为本次试玩问题。
