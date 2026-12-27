# 《如何开船》开发现状与文档索引

**2026-12-19 · 椰影湾第十版基线**　[工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md)十项已落地。07 收尾补齐订单配比、存档保护、白耳朵计数与发布版传送限制，详见 [LOG-055](ai-log.md#log-055--2026-12-19--工单-07-边界修正与复验)。初次试玩见[项目首页](../README.md)。

## 下一步开发计划

**2026-12-24 · 建议顺序，待试玩后确认取舍**　首岛单人版已整合工单 08 A–F（含 A2）与 09，工单 10 已接入跃岩、昼夜和立杆碰撞，工单 11 已接入第二轮双 Boss 调整，工单 12 已接入持续受击和血量重算，存档 v14。[上轮原地脱战](ai-log.md#log-079--2026-12-22--原地脱战与开发设计原则送审)已通过首岛 37 项与海岸 6 项自动检查。先按[工单 10](工单_10_椰影湾试玩修改.md#2026-12-22-一键-op-试玩)复验营地、栈桥、蟹钳与存活脱战，再继续下表。玩家验收另记。

| 顺序 | 要做的事 | 怎么判断做完了 |
|---|---|---|
| 1 · 玩家先试双 Boss | [08 F](工单_08_椰影湾战斗演出与系统调整.md#f-批双-boss-实战试玩)先试军刀抢攻和眩晕追刀、手枪持续射击与卡沙打眼，再试半血、天亮归海与远海召唤。看不懂的招式用 A 批无伤复播 | 每场记下武器、人称、距离、剩余生命。分清「没看出破绽」和「看懂了但赶不上」。前者先改动作或提示，后者再对照反击时长、出招间隔和伤害。三头鲨只复测 |
| 2 · 复验反胃和蘑菇 | [工单 10 第 01 项](工单_10_椰影湾试玩修改.md#01-反胃时的角色表现)在「低生命与反胃」吃焦透浆果，跑动、转身、按 `V` 切人称。[第 11 项](工单_10_椰影湾试玩修改.md#11-蘑菇平台实体碰撞)从「树冠信封 · 手枪击落」起步，试顶头、斜跳和完整攀爬 | 黑线贴头、身体泛紫，第一人称无遮挡，关闭扭曲保留角色表现，反胃结束后恢复。六个菌盖能落脚、侧面挡人、下方顶头，树冠仍能从下穿过 |
| 3 · 合并试玩 07–09 | 用 `--fresh` 从沙滩走到三头鲨结业，先不查攻略、不传送，记下首次卡住的位置。再用 [07 起点](工单_07_椰影湾试玩反馈与下一轮调整.md#玩家终验路线)和 08 分组补测落屋、料理交单、狐狸与精英、蟹钳、落水爬船和维修 | 不收集碎片也能说明下一步目标。另按[09 清单](工单_09_方向A船长驾校剧情骨架与碎片化叙事.md#6-验收方式自动检查与试玩分开记录)核对航海册与海图。先修卡关、误选、物品丢失或重复，再按反馈分批调难度和餐价 |
| 4 · 验证单人试玩包 | 在同一版本跑[首岛全量](../tools/lagoon/verify.ps1)和[海岸六项](../tools/run_checks.ps1)，用隔离样档验旧档升级、重读、只读保护。实测 Windows Release 包和实体手柄 | 分别记录自动结果、1080p 帧率、实体手柄通关与玩家意见。检查非 OP 发布版禁传送，首胜、钥匙、木舟和结业进度读回一致 |

**新手试玩怎么记**　按 [PRD §12](../PRD.md#12-验收与试玩记录)的建议，首次见钳将军时先不提示弱点，观察 5 名新手中是否至少有 4 人能认出一次有效反击机会。把首次反应和看过演示后的重试分开记。

**建议的下一里程碑**　按 [PRD §11](../PRD.md#11-两人排期与取舍建议)和[长期任务 L-11、L-12](task.md)，优先验证两台电脑能在首岛合作。先在 [F6 海岸](../tests/shore_lan_check.gd)复查升营疏散与领枪偶发问题，再把组房、拾取和结算接到 F5。第一轮只走两人钓蟹、交单、同船换座和断线重连，目标是连续 30 分钟两端库存、点数一致且无重复结算。再扩展到首胜、救援与四人测试。按复用需要拆脚本。第二岛船网与追猎者按 M3 另做内部原型。

## 下次从这里接手

**2026-12-26 · [工单 15 三重水带](工单_15_钳将军翻海复印三重水带.md)已接入，待玩家终验。** 招式仍叫「借海落印」。岸战三环同时砸下，朝圆心或背离圆心移动到[两圈之间](工单_15_三环俯视.svg)。工单 13 和 LOG-091 的外推与同向缺口已经撤下。先用 OP 彩排「借海落印」按 J 重播、V 切视角，再用「借海落印 · 半血」实战。重点看 6.8 米悬停高度、海蓝光、无地面环影时能否判断安全间隔及拔钳节奏。

**首岛渲染优化已实施，待实机试玩。** [计划](perf26/task_plan.md) · [代码审查与取舍](perf26/findings.md) · [实测与回归](perf26/progress.md)。首岛 42 项与海岸 6 项均通过，巡岛 209.18 FPS，主线未稳定达到 200 FPS。复验时看营地树影、草丛淡出与夜间水面。

**[LOG-092 · 飞鱼落地小兵](ai-log.md#log-092--2026-12-26--飞鱼落地小兵) · 已实现，待玩家试玩**　鱼弹飞过瞄准点 3 米落到干地变成一蹦一跳的小兵：咬一口 5 点，手枪或近战一下打掉一只，活 8 秒消失；一阶段 3 只，二阶段最多同时 5 只。`boss_moves` 新增用例和 `crab_pace`、`boss_preview`、`crab_lifecycle`、`disengage`、`boss_duels` 通过。外观沿用原鱼弹模型，蹦跳节奏是初版数值。`island` 全程重跑通过（第一遍在「烤熟」一步失败，与本轮改动无关，原因未查）。复验从 OP「钳将军 · 岸战」开始，6 步见[工单 13 第 09 项](工单_13_钳将军反放风筝与出招灵动.md#09-2026-12-26-追加飞鱼落地小兵)。

**[LOG-091 · 转阶段减速、潮环大招、鱼弹逐发瞄准与 island 复现](ai-log.md#log-091--2026-12-26--转阶段减速潮环大招鱼弹逐发瞄准与-island-复现) · 已实现，待玩家试玩**　钳将军转阶段从举海到圆环放完，玩家走、跑、游泳全程减半（`Ctrl` 闪避不受影响），并新增三道向外扩的同心水环，环上的缺口是躲避处；鱼弹每发瞄玩家当前位置，不再预判。`island` 全程检查已修稳，连跑两遍都通过，蟹钳战出招节奏两遍仍不完全相同，原因未证实。飞鱼落地小兵等参考视频。复验从 OP「钳将军 · 岸战」开始，4 步见[工单 13 第 08 项](工单_13_钳将军反放风筝与出招灵动.md#08-2026-12-26-追加转阶段减速潮环大招鱼弹逐发瞄准)。

**[工单 14 · 取消锁定线、陨石蹦砸黏人、二阶段连续冲刺](工单_14_钳将军锁定线与连续冲刺.md) · 已实现，待玩家试玩**　钳将军和蜜獾都取消锁定线；陨石和蹦砸的圈和落影追人、落地前定住，只有按住疾跑才躲得过；二阶段冲刺改连续 2～3 段，或单段后立刻接陨石 / 蹦砸。10 项自动检查通过，战长仍在工单 12 区间（手枪 113.1 / 112.63 秒、蟹钳 68.2 / 67.75 秒）。追人上限定 20 米，工单建议 12 米，偏离原因和改回方法见[工单 14 第 08 项](工单_14_钳将军锁定线与连续冲刺.md#08-实施结果2026-12-26)。复验从 OP「钳将军 · 岸战」开始：先只走路看陨石和蹦砸是否必中，再按住 `Shift` 看能否躲过。`island` 全程检查已修稳（连跑两遍都通过），原因和修法见 [LOG-091](ai-log.md#log-091--2026-12-26--转阶段减速潮环大招鱼弹逐发瞄准与-island-复现)。

**[LOG-089 · 钳将军反放风筝与出招灵动](ai-log.md#log-089--2026-12-25--钳将军反放风筝与出招灵动) · 已实现，待玩家试玩**　新增[工单 13](工单_13_钳将军反放风筝与出招灵动.md)：加权随机选招、二阶段变招与连招、逼近横走，以及「跃身砸落」和二阶段「连环蹦砸」。自动检查 9 项通过，钳将军手枪实战 127.60 秒仍在工单 12 区间。转阶段减速和飞鱼落地小兵按玩家要求推迟。复验从 OP「钳将军 · 岸战」开始，路线见工单 13 第 06 项。

**[LOG-088 · 钳将军演出第一轮](ai-log.md#log-088--2026-12-25--钳将军演出第一轮) · 已实现，待玩家试玩**　姿势缓动与待机、镜头入蟹淡出、鱼弹拖尾、水刃加深，只改演出不动判定。自动检查 9 项通过。从 OP「钳将军 · 岸战」实机复验；抓帧工具为 `tools/lagoon/boss_frames.tscn`。

**[工单 12 · 双 Boss 持续受击与血量重算](工单_12_椰影湾Boss持续受击与血量重算.md) · 已实现，待玩家复验**　山巅蜜獾 1400 血、700 转场，钳将军 1750 血、875 转场。两者平时减伤 42%，眩晕、卡沙和浪窝受困时承受全额伤害。三头鲨沿用船战规则。下方工单 10、11 的旧战长仅作对照。

- [第 04 项](工单_12_椰影湾Boss持续受击与血量重算.md#04-用印拉起钳将军立即开战)用印收竿即开战。小键盘 `*` →「实战 Boss」→「起点 2 · 夜岸 · 钳将军出场前」，在跃起和涉水时开枪，确认登岸不回血。用 `-Only crab_lifecycle` 复查。
- 小键盘 `*` →「实战 Boss」→「战斗调校 · 08 F」。先试「山巅蜜獾 · 小刀」迎面抢刀，再试「钳将军 · 岸战」边躲边开枪，卡沙时瞄眼。按 `J` 重开，记录整场时间及破绽外能否看清掉血。
- `verify.ps1 -Only boss_duels,boss_moves,crab_pace` 可直跑三场实战、分阶段判伤和两种远程武器的战长。工单 12 只验 Boss 战。

**工单 11 · 双 Boss 第二轮优化，已实现，待玩家复验**　[山巅蜜獾、钳将军和普通蜜獾](工单_11_椰影湾Boss战演出第二轮优化.md)

- 山巅蜜獾起滚原地留刺。二阶段平地提速至 16 米/秒，跃岩后无提前预警，触顶即返、落地再留刺。
- 钳将军生命和手枪伤害由工单 12 更新，喷泡每簇 6 点、横扫每次 28 点。熟练玩家全力输出，按 ±10% 验收，手枪 108～132 秒，蟹钳远程 63～77 秒。
- 横行前摇 0.65 秒，吐鱼前摇 0.75 秒，间隔 0.15 秒连射 3 波。一阶段直线三连发，每条 5 点。二阶段五路扇形总角度 60°，相邻 15°，每波 8 点。两阶段每波命中都击退。落印后立即拔钳进攻。近岸、远海用印均直接破水跃起，自然出场保留冒泡。
- 普通蜜獾 88 血，军刀 4 下、木棍 5 下、球棍 3 下、手枪 4 枪。军刀 12 点，木棍 10 点，球棍 18 点。领地内相距 6.5 米打中也直接蓄势。平时按距离选招，受到远程攻击后优先滚动反击。蓄势 0.40 秒，速度 8 米/秒，撞击扣 8 点。滚动无刺，所有招式均无地面攻击预警。

**工单 11 复验**　从 OP 的「疯狂弹球 · 空场」「钳将军 · 岸战」和「洞内领地」开始。工单 11 原始记录见[自动样本与玩家复验](工单_11_椰影湾Boss战演出第二轮优化.md#12-月-24-日实施与复验)。

**工单 10 · 05–07、09 已实现，待玩家复验**　按[工单路线](工单_10_椰影湾试玩修改.md#05-山巅蜜獾场地岩石常驻)试山巅岩壁、食物装饵、外海自动遇鲨与桥下游泳。[专项检查](../tools/lagoon/remaining_check.gd)使用 `-Only remaining`。按[协作约束](../AGENTS.md)小改动只验证受影响路径。

**工单 10 · 第 12–15 项**　[LOG-082](ai-log.md#log-082--2026-12-23--蜜獾跃岩战长样本昼夜和立杆)　[山巅蜜獾](工单_10_椰影湾试玩修改.md#12-山巅蜜獾跳岩回滚与眩晕)保留跃岩和 8 分加 10 秒眩晕。按工单 11，二阶段回滚已取消预警。先从「疯狂弹球 · 空场」试岩顶跳下和侧移，再用军刀打一场，记每次眩晕跑近和出刀时间。[战长样本](工单_10_椰影湾试玩修改.md#13-单人-boss-战长与承伤基准)中蜜獾 288 血，两场脚本分别耗时 82.50、131.22 秒。120 秒目标待玩家判断。此处为旧样本，现行数值见工单 12。[昼夜](工单_10_椰影湾试玩修改.md#14-白天与黑夜各十分钟)各十分钟，试 `T` 和 OP 切时，再过[营地两组彩旗](工单_10_椰影湾试玩修改.md#15-营地门口两根立杆补碰撞)。

**设计原则 · 待玩家审批**　[逐项审批表](开发设计原则.md#逐项审批表)含 8 条跨岛总纲、16 个系统条目和一份[设计单范例](开发设计原则.md#新内容设计单)。可分批批准、退回或暂缓。建议先审 G01–G08 和 S01–S04。[S01 单人战长与承伤](开发设计原则.md#单人-boss-战长与承伤基准)已补入玩家确认的试玩目标，[S03](开发设计原则.md#s03-战斗与数值)补入试算和实测方法。各条审批状态不变。

**设计原则 · 正式规则**　尚无整条已批条目。S01、S03 的 v0.2 送审稿已同步工单 12，首岛按玩家确认的工单执行。批准后在这里按编号、版本和日期链接对应条目。现有玩法仍按 PRD、Design 和已确认工单执行。

**工单 10 · 原地脱战**　[第 10 项](工单_10_椰影湾试玩修改.md#10-boss-原地脱战)已实现。试蜜獾领地内撤战后出圈重进、自然钳将军回岸再战和掌舵远离用印个体。检验位置、生命、船位和消耗。死亡仍回营。[第 09 项](工单_10_椰影湾试玩修改.md#09-码头甲板下的支撑柱碰撞)栈桥柱脚已补碰撞。

**工单 10 · 等玩家复验**　重新用 `git-tools/OP模式启动.bat` 启动，复走彩旗到火堆，检查四根枕木、原栈桥与泊位。再按[蟹钳复验路线](工单_10_椰影湾试玩修改.md#08-洞窟蟹钳命中巡逻钳将军)试夜间开战。对照[伤害公式讨论稿](工单_10_椰影湾试玩修改.md#伤害公式讨论稿)记录卡沙到首击耗时与反击轮数。[01 反胃与 11 蘑菇](ai-log.md#log-081--2026-12-22--反胃贴身表现与蘑菇实体碰撞)已可试玩。

**工单 08 · F 已可试玩**　[双 Boss 实战](工单_08_椰影湾战斗演出与系统调整.md#f-批双-boss-实战试玩)用 `-- --op --combat-lab` 直达。先测小刀引撞、卡沙连射，再对照半血、自然归海和远海召唤。`J` 重开，`[` / `]` 换场。数值等玩家反馈，见 [LOG-076](ai-log.md#log-076--2026-12-21--双-boss-实战与潮汐进退场)。

**工单 08 · E 已可试玩**　[岛上威胁](工单_08_椰影湾战斗演出与系统调整.md#e-批岛上威胁试玩)用 `-- --op --danger-lab` 直达。测试狐狸落影、精英领地、低血与反胃。正式写入升到 v12。见 [LOG-075](ai-log.md#log-075--2026-12-21--岛上威胁与受击反馈)。

**工单 08 · D 已可试玩**　[三格自由料理](工单_08_椰影湾战斗演出与系统调整.md#d-批三格自由料理试玩)用 `-- --op --grill-lab` 直达。小键盘 `*` →「营地与养成」还能单测装备混烤。见 [LOG-074](ai-log.md#log-074--2026-12-21--三格自由料理与旧单迁移)。

**08 / 09 本地合并**　保留 08 的人称和火候，接入 [09 剧情](工单_09_方向A船长驾校剧情骨架与碎片化叙事.md)、窗口切换、分组 OP 和兔子教练面板。小键盘 `*` →「营地与养成」找起点 9、10，→「钓鱼与水域」找起点 6–8。`V` 切人称，`Tab` 在航海册翻页、北坡观景台远眺。详见 [LOG-073](ai-log.md#log-073--2026-12-21--整合工单-08-与-09)。

**工单 08 · C 已可试玩**　用 `-- --op --heat-lab` 或[起点 9、10](工单_08_椰影湾战斗演出与系统调整.md#c-批营地与火候试玩)试篝火续烤和焦食入餐。已补柜、炉、两柱碰撞，固定灌木果实。见 [LOG-072](ai-log.md#log-072--2026-12-21--营地碰撞采果与火候)。

**B 批复验 · 船上转镜与人称**　站在甲板默认第一人称，坐下掌舵默认第三人称。按 `V` / Back 切换，观景台用 `Tab` 远眺。看[高帧率检查](../tools/lagoon/view_check.gd)与 [LOG-071](ai-log.md#log-071--2026-12-20--船上转镜与人称切换)。

**工单 08 · B 已可试玩**　[起点 7、8](工单_08_椰影湾战斗演出与系统调整.md#b-批视角与落水试玩)测划桨环视、脱战维修与零体力自救。用 `-- --op --water-lab` 直达。改动与复验见 [LOG-064](ai-log.md#log-064--2026-12-20--视角落水与木舟维修)。双 Boss 数值与难度继续等玩家反馈。

**工单 08 · A2 已可试玩**　[洞窟蟹钳](工单_08_椰影湾战斗演出与系统调整.md#e1-洞窟蟹钳)已接入首岛。OP 起点 6 或 `-- --op --claw-lab` 提供三枚印。见[收竿](../assets/岛屿/lagoon_island/island_angling.gd)、[横扫与喷泡](../assets/岛屿/lagoon_island/island_claw.gd)、[装备归属](../assets/岛屿/lagoon_island/shore_pack.gd)、[自动检查](../tools/lagoon/claw_check.gd)与 [LOG-063](ai-log.md#log-063--2026-12-20--洞窟蟹钳)。

**工单 08 · A 批待试玩**　[双 Boss 操作与实机对照](工单_08_椰影湾战斗演出与系统调整.md#a-批双-boss-试玩)已接入 OP。用 `-- --op --boss-lab` 直达 14 个预设。记录演出意见后再讨论调校。第四轮取消顶点停顿，改为快速腾起、自由下落，触地时玩家镜头下沉回弹，见 [LOG-062](ai-log.md#log-062--2026-12-20--钳将军自由下落与落地回震)。第二轮补了陨石接地扬尘、气泡预警与破水水柱，见 [LOG-060](ai-log.md#log-060--2026-12-19--钳将军扬尘与破水)。首批记录见 [LOG-059](ai-log.md#log-059--2026-12-19--工单-08-双-boss-演出试玩)。阶段衔接与退场已接入 F 批。

**07 体验复验**　[玩家终验路线](工单_07_椰影湾试玩反馈与下一轮调整.md#玩家终验路线)按五个 OP 起点安排。剩余体验项包括船和 Boss 手感、落屋视听、烤架提示、地图可读性，以及正式导出包与实体手柄复验。

**版本兼容**　存档首次正式写入时升级到 v14，旧档野外蜜獾按剩余生命比例换算。兼容 v1–v13，包括 08 火候版和 09 航海册版两种 v9。旧程序不能回读新档。Release 版自动关闭主动传送，调试版保留 `MAP_TELEPORT`。后续规划见[长期任务池](task.md)。

1. 读[协作约定](../AGENTS.md)和[最新协作日志](ai-log.md)，核对本地变更。
2. 按小键盘 `*` 进入 OP。按 `Esc` → 存档管理 → 读取槽位可退出 OP。OP 内不允许覆盖、重置或删除正式存档。
3. 根据下表定位脚本。需要扩展 Demo 时先沿[海岸测试场地](../assets/水/测试场地.tscn)查挂载资源和运行时创建的组件。修改共享内容（如 `canoe.gd`、`player.gd`、`shore_shot_fx.gd`、`save_store.gd`）后，两边分别验证。
4. 交付时把实际修改、验证和遗留写入日志。玩法定案更新 [PRD](../PRD.md)，实现约定更新 [Design](../design.md)，操作变更更新[交付说明](../art_source/岛屿/交付说明.md)。试玩结论回到对应工单。

## 目前可玩的范围

| 范围 | 已有实现与边界 |
|---|---|
| F5 首岛 | [工程配置](../project.godot)启动[椰影湾](../assets/岛屿/lagoon_island/main.tscn)。单人、3 槽位本地存档（`Esc` 管理，槽位 1 自动迁移旧档，Schema v14）。火边取竿，钓虾蟹，在零级篝火长按 `E` `1.2 s` 烤熟任意生食材（果实/生肉/兔子/虾蟹/鱼），松开再按可续烤至熟透、微焦、焦透，生肉/虾蟹直食仅加饱食度不加血，全部可食食物（含熟肉/虾蟹/便当/大餐）已具备第一/第三人称抬手咀嚼进食动画与 `"bite"` 音效；一级烤架可无单制作七种餐品，支持中途抽料重烤、装备返还、最多 2 张同名异配外卖订单、10 秒可离开烤制、夹单绳 `1.5×` 交付（20 秒补单）与兔子教练原价收购（三句随机气泡、不关闭订单）；一级小屋落地播低沉重低音 `"hut_land"` 与 22 球无接缝非粒子翻卷烟团；按 `M` 打开由真实地形生成的俯视手绘海图（含 10 地标图钉、目标菱形、木舟位置、实时朝向箭头与视野扇形，主动传送由 `MAP_TELEPORT` 总开关统一控制）；获船后支持甲板自由走动、跳水、水面起跳、四向水中爬船与木舟耐久/沉船栈桥重召；手枪支持右键轻度瞄准、12 发弹匣与智能 `R`、弱点金叉与枪击树果掉落；小键盘 `*` 打开隔离 OP 测试面板。受伤后饱食度高于 `50` 自动回血，枕木休息期间饱食度不掉；狐狸追击与 Boss 逼近/蓄力/回撤贴身扣血；瀑布与洞窟 240 块石头有碰撞体积。 |
| 三个进度条件 | 山顶蜜獾首胜掉钥匙，拾取后回营建屋。钳将军可提前遇见，首胜且小屋落地后才开放木舟和铁匠。乘木舟进入外海深水区自动遇到三头鲨（可咬船扣耐久/沉船，浅水冲撞缩短减伤），胜利获得离岛资格，Demo 到结算为止。 |
| F6 海岸测试场 | 单独打开测试场景运行。包含已有的联机原型与共享木舟、枪械、水中爬船逻辑。双进程的选物、换座和归属测试只覆盖测试场，首岛尚未接入多人组房和队友救援。 |
| 仍在规划 | 正式版 1–4 人、五岛、Steam 联机等见 PRD。第 2 岛的船网、追猎者和第 3 岛的飞天鱼竿都不在本次试玩范围内。 |

## 改动前查哪段代码

[main.tscn](../assets/岛屿/lagoon_island/main.tscn)挂载 [lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd)。它在 `_ready()` 中组装生态、探索、航行和水流，正常游玩时再创建 [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd) 的 `Campaign` 实例。只看编辑器的场景树会漏掉这些组件。

| 要查的行为 | 首岛入口 | 复查路径 |
|---|---|---|
| 输入、镜头、操作提示、海图与 OP | [输入适配](../assets/岛屿/lagoon_island/island_controls.gd) → [主流程](../assets/岛屿/lagoon_island/island_run.gd) → [HUD](../assets/岛屿/lagoon_island/island_hud.gd)（含手绘海图 [island_chart_meta.gd](../assets/岛屿/lagoon_island/island_chart_meta.gd)）/ [OP 面板](../assets/岛屿/lagoon_island/island_op.gd) | [俯视海图与传送](../tools/lagoon/map_check.gd)、[分支与手柄模拟](../tools/lagoon/island_options_check.gd)、[木舟与 OP](../tools/lagoon/boat_op_check.gd) |
| 多槽位存档、白边、拾取与投递 | [通用底层](../scripts/save/save_store.gd) → [存档状态](../assets/岛屿/lagoon_island/island_state.gd) → [选中](../assets/岛屿/lagoon_island/island_focus.gd) / [背包](../assets/岛屿/lagoon_island/shore_pack.gd) | [存档系统](../tools/lagoon/save_system_check.gd)、[拾取边界](../tools/lagoon/staging_edges_check.gd)、[交互复测](../tools/lagoon/reuse_check.gd) |
| 手枪手感、ADS、换弹与环境射击 | [手枪适配](../assets/岛屿/lagoon_island/island_sidearm.gd) → [共享特效](../scripts/prototype/shore_shot_fx.gd) / [玩家动作](../assets/角色/player.gd) / [主流程](../assets/岛屿/lagoon_island/island_run.gd) | [手枪与环境交互](../tools/lagoon/pistol_upgrade_check.gd)、[测试场枪械](../tests/shore_firearm_check.gd) |
| 采集、动物、钓鱼 | [生态](../assets/岛屿/lagoon_island/ecology.gd)、[动物](../assets/岛屿/lagoon_island/island_fauna.gd)、[抛竿与渔获](../assets/岛屿/lagoon_island/island_angling.gd) | [采集](../tools/lagoon/forage_check.gd)、[岸抛](../tools/lagoon/cast_check.gd)、[接触伤害](../tools/lagoon/fauna_contact_check.gd) |
| 08 OP 演出 | [调度](../assets/岛屿/lagoon_island/boss_rehearsal.gd) → [蜜獾](../assets/岛屿/lagoon_island/boss_badger.gd) / [钳将军](../assets/岛屿/lagoon_island/boss_general.gd) → [岩面](../assets/岛屿/lagoon_island/boss_summit.gd) / [预警与特效](../assets/岛屿/lagoon_island/boss_signals.gd) / [钳将军扬尘与水柱](../assets/岛屿/lagoon_island/boss_breakwater.gd) | [单招与中断检查](../tools/lagoon/boss_preview_check.gd) |
| 营地、夜潮、Boss 破水与碰撞 | [营地](../assets/岛屿/lagoon_island/island_camp.gd)、[潮汐](../assets/岛屿/lagoon_island/island_tides.gd)、[遭遇](../assets/岛屿/lagoon_island/island_encounter.gd) | [Boss 重做](../tools/lagoon/boss_rework_check.gd)、[Boss 贴身](../tools/lagoon/boss_contact_check.gd)、[主线](../tools/lagoon/island_check.gd)、[首胜顺序](../tools/lagoon/tide_check.gd) |
| 岛上威胁 | [共享动物](../scripts/prototype/shore_wildlife.gd)、[精英领地](../assets/岛屿/lagoon_island/island_elites.gd)、[受击反馈](../assets/岛屿/lagoon_island/damage_feedback.gd) | [E 批专项](../tools/lagoon/danger_check.gd)及海岸生态与联机 |
| 三格料理与退还 | [烤架状态](../assets/岛屿/lagoon_island/island_cooking.gd)、[炭火与装盘](../assets/岛屿/lagoon_island/grill_display.gd) | [D 批专项](../tools/lagoon/grill_check.gd)，含交付、原物、弹药、蟹钳编号与 v1–v11 样档 |
| 单件火候、焦食效果与采果 | [火候](../assets/岛屿/lagoon_island/island_heat.gd)、[烤斑](../assets/岛屿/lagoon_island/roast_surface.gdshader)、[食效](../assets/岛屿/lagoon_island/food_effects.gd)、[采果](../assets/岛屿/lagoon_island/ecology.gd) | [C 批专项](../tools/lagoon/camp_heat_check.gd)，含设施碰撞、双面订单与隔离存档 |
| 篝火单烤、烤架订单与进食 | [烤架订单](../assets/岛屿/lagoon_island/island_cooking.gd) + [营地](../assets/岛屿/lagoon_island/island_camp.gd)（长按单烤与夹单绳 3D 展示）→ [行囊](../assets/岛屿/lagoon_island/shore_pack.gd)（原位替换、白耳朵大餐三句气泡与定价）→ [生态](../assets/岛屿/lagoon_island/ecology.gd)（全食谱进食）；物品表在 [shore_items.gd](../scripts/prototype/shore_items.gd)，开关在 [island_features.gd](../assets/岛屿/lagoon_island/island_features.gd) | [单烤检查](../tools/lagoon/roast_check.gd)、[烤架订单](../tools/lagoon/cooking_check.gd) |
| 瀑布与洞窟石块碰撞 | [石块碰撞](../assets/岛屿/lagoon_island/island_rocks.gd)（由 `lagoon.gd` 挂到 `Island/Rocks`） | [石块碰撞检查](../tools/lagoon/rock_collision_check.gd)（需真实渲染） |
| 水流、演出、回营 | [溪潭](../assets/岛屿/lagoon_island/island_flow.gd)、[特效](../assets/岛屿/lagoon_island/island_effects.gd)、[球状烟团着色器](../assets/岛屿/lagoon_island/rolling_dust.gdshader)、[音效](../assets/岛屿/lagoon_island/island_sound.gd)、[布娃娃](../assets/岛屿/lagoon_island/island_ragdoll.gd) | [落屋与进食](../tools/lagoon/hut_landing_check.gd)、[演出](../tools/lagoon/staging_check.gd)、[性能](../tools/lagoon/staging_perf_check.gd) |
| 落水、借力、脱战维修 | [首岛水中状态](../assets/岛屿/lagoon_island/island_water.gd) / [共享玩家](../assets/角色/player.gd) / [木舟](../scripts/vehicles/canoe.gd) | [B 批专项](../tools/lagoon/survival_check.gd)、[死亡边界](../tools/lagoon/staging_edges_check.gd) |
| 共享木舟、探索、航行与夜钓 | [木舟控制器](../scripts/vehicles/canoe.gd) → [航行](../assets/岛屿/lagoon_island/voyage.gd) / [夜钓与甲板](../assets/岛屿/lagoon_island/night_fishing.gd) / [探索](../assets/岛屿/lagoon_island/exploration.gd) | [木舟与 OP](../tools/lagoon/boat_op_check.gd)、[航行](../tools/lagoon/voyage_check.gd)、[外礁](../tools/lagoon/reef_check.gd)、[探索](../tools/lagoon/explore_check.gd) |

**存档隔离**　正常游玩通过 [SaveStore](../scripts/save/save_store.gd) 读写 `user://worlds/slot_1..3/save.json` 与 `user://worlds/index.json`（槽位 1 自动迁移旧版 `user://coconut_bay_v3.json` 且保留旧档；异常损坏或高版本自动进入只读保护）。`--fresh` 与 OP 模式（小键盘 `*` / `--op`）将 `state.path` 置空不写入正式槽位。带 `demo_check` 标记的测试场景使用独立测试路径（`island_check_v1.json`、`staging_v9.json` 或 `save_system_check_worlds`），同一测试存档的用例要串行运行。不要用清空玩家存档的办法重测。

## 怎样读测试结果

- **首岛**　[总回归](../tools/lagoon/verify.ps1)共 **42 项**（含[独立实战](../tools/lagoon/boss_duels_check.gd)、[钳将军计时](../tools/lagoon/crab_pace_check.gd)、[山巅跃击](../tools/lagoon/summit_check.gd)、[昼夜](../tools/lagoon/day_cycle_check.gd)、[原地脱战](../tools/lagoon/disengage_check.gd)、[招式](../tools/lagoon/boss_moves_check.gd)、[进退场](../tools/lagoon/crab_lifecycle_check.gd)、[岛上威胁](../tools/lagoon/danger_check.gd)、[三格料理](../tools/lagoon/grill_check.gd)和[剧情碎片检查](../tools/lagoon/lore_check.gd)）。启动支持 `-- --windowed`（`1280×720` 带标题栏窗口）/ `-- --fullscreen`（及 `-- -w` / `-- -f`）与运行期 `F11` / `Alt+Enter` 切换（详见[交付说明](../art_source/岛屿/交付说明.md)）；常规渲染测试（含 `rock_collision` 与 `map_window`）默认以 **`960×540` / `1280×720` 带标题栏小窗口**运行（直接命令行跑 `tools/lagoon/` 下非 1080p 脚本也会自动切小窗口，不改正常 `F5` 无边框全屏）；`island` / `check` 两项 1080p 性能基准默认走 `--verify-offscreen` 离屏不占屏（仅加 `-Visible1080p` 才在前台显示）；`run_checks.ps1` 全程 `--headless`。可用 `-Offscreen` 隐藏全部渲染测试，或用 `-Only disengage,boss_moves,crab_lifecycle,danger,grill,cooking,lore,camp_heat,view,survival,boat_op,reef,claw,boss_preview` 选跑。主线与自检仍要求 1920×1080、关闭垂直同步且至少 60 FPS。09 分支原实测见 [LOG-066](ai-log.md#log-066--2026-12-20--工单-09-bc-批碎片化叙事航海册-v9-与-0-字造景)。
- **专项**　岸抛、夜潮性能、演出及其边界和性能另跑。固定步长可查行为，帧率只引用实际渲染记录。第九版未复测电池模式。
- **共享逻辑**　[海岸回归](../tools/run_checks.ps1)和[双端测试](../tests/shore_lan_check.gd)独立于首岛。`run_checks.ps1` 的 `-Godot` 参数覆盖问题已于 2026-12-18 修复（`$script:godotBin`），现在可直接用 `-Godot` 或 `GODOT_BIN` 指定 Godot。已有[房主](../art_source/岛屿/第九版实机/交互复测/lan_host.txt)和[访客](../art_source/岛屿/第九版实机/交互复测/lan_guest.txt)日志，未覆盖跨机器延迟。[12 月 7 日基线](test_baseline.md)供历史对照。
- **试玩**　自动化用例能证明对应条件下的结果。玩家报告的问题、舒适度和最终验收以工单反馈为准。

## 文档索引

| 需要查什么 | 读哪些文件 |
|---|---|
| 单机规则与实现 | [PRD](../PRD.md) 开头的第九版和第八版保留规则，[Design](../design.md) §4.15–4.17。更早条目与目标架构按标注使用。 |
| 版本演进 | [工单 02 美术](工单_02_潟湖岛美术.md) → [03 洞湖与生态](工单_03_潟湖岛洞湖与生态.md) → [04 第七版](工单_04_椰影湾Demo交互与营地.md) → [05 第八版](工单_05_椰影湾水域生态与自然遭遇.md) → [06 第九版](工单_06_椰影湾演出与交互反馈.md)。[07 试玩反馈](工单_07_椰影湾试玩反馈与下一轮调整.md)记录现状和实机复验路径，[08 战斗演出与系统](工单_08_椰影湾战斗演出与系统调整.md)推进中，[09 方向 A 剧情与碎片化叙事](工单_09_方向A船长驾校剧情骨架与碎片化叙事.md) A/B/C 三批已全部落地（见 [LOG-066](ai-log.md#log-066--2026-12-20--工单-09-bc-批碎片化叙事航海册-v9-与-0-字造景)），待实机终验。选型编号只在各自工单内有效。 |
| 地图与美术 | [场景流程](岛屿场景优化流程.md)、[已批准的七条探索路线](潟湖岛探索设计_待审批.md)、[早期椰影岛素材](../assets/岛屿/椰影岛/README.md)、[模型规范](小型动物模型规范.md)、[调色板](stylized_palette.md)、[自动生成的资产审计](asset_quality_audit.md)。 |
| 后续设计 | [长期任务池](task.md)、[动物动作](长期优化计划.md)、[改件计划](长期优化计划_枪械改件与改件技能.md)、[飞天鱼竿](长期优化计划_飞天鱼竿.md)、[剧情研讨](../narrative_and_faust_analysis.html)。提案和任务优先级不代表当期排期。 |
| 历史和模板 | [每日任务](daily_task/)、[按日期归档的 Dev](dev-xianyan/)、[xianyan 日志](ai-log-xianyan/)、[haye 日志](ai-log-haye/)、[通用模板](../docs_prompt/README.md)。查过去的决定时再展开。 |
