# 《如何开船》开发现状与文档索引

**2026-12-16 · 椰影湾第九版 · 试玩发现问题，待调整。** [工单 07](工单_07_椰影湾试玩反馈与下一轮调整.md)记录七条反馈、已确认的取舍和复查建议。[工单 06](工单_06_椰影湾演出与交互反馈.md)保留第九版交付证据。[协作日志](ai-log.md)记录各轮实际改动。第一次试玩从[项目首页](../README.md)开始。

## 下次从这里接手

**已经对齐**　沿用测试场木舟，甲板可走，可随时跳水并游近爬回。首岛三头鲨咬船扣耐久，归零沉船，回营能重新召船。这些是待开发目标。白耳朵任务沿用现有计数，亲手击倒即算。

**建议的第一轮验证**　先在测试入口拿到已解锁的船，离座走至船头，跳入水中再爬回。单独验证沉船后能在营地重召，再接三头鲨战。地图、烹饪与回血详见 [PRD 新需求](../PRD.md#第九版试玩后的需求补记2026-12-16) 与 [Design §4.18](../design.md#418-第九版试玩后的设计补记)。尚未排期。

1. 读[协作约定](../AGENTS.md)和工单最上方的反馈。先确认玩家看见的现象和想要的结果，再把可复现的问题与偏好分开。以同一场景、同一操作复查。
2. 在工程根目录查看 `git status --short`。第九版代码和场景基线是 `170f28c`，工单和实机资料随后的文档提交一起归档。复查时请使用包含两次提交的版本。工单 07 仍是待开发目标。
3. 根据下表定位脚本。需要扩展 Demo 时先沿[海岸测试场地](../assets/水/测试场地.tscn)查挂载资源和运行时创建的组件。修改共享内容后，两边分别验证。
4. 交付时把实际修改、验证和遗留写入日志。玩法定案更新 [PRD](../PRD.md)，实现约定更新 [Design](../design.md)，操作变更更新[交付说明](../art_source/岛屿/交付说明.md)。试玩结论回到对应工单。

## 目前可玩的范围

| 范围 | 已有实现与边界 |
|---|---|
| F5 首岛 | [工程配置](../project.godot)启动[椰影湾](../assets/岛屿/lagoon_island/main.tscn)。单人、本地存档。火边取竿，钓虾蟹，向白耳朵投递结款。长按 `Q` 瞄准，松开抛出。订单派送尚未接入。`M` 目前列出地标，甲板位置固定，未实现自由下水回船及咬船耐久。 |
| 三个进度条件 | 山顶蜜獾首胜掉钥匙，拾取后回营建屋。钳将军可提前遇见，首胜且小屋落地后才开放木舟和铁匠。出海挑战三头鲨，胜利获得离岛资格，Demo 到结算为止。 |
| F6 海岸测试场 | 单独打开测试场景运行。包含已有的联机原型。双进程的选物和归属测试只覆盖测试场，首岛尚未接入多人组房和队友救援。 |
| 仍在规划 | 正式版 1–4 人、五岛、Steam 联机等见 PRD。第 2 岛的船网、追猎者和第 3 岛的飞天鱼竿都不在本次试玩范围内。 |

## 改动前查哪段代码

[main.tscn](../assets/岛屿/lagoon_island/main.tscn)挂载 [lagoon.gd](../assets/岛屿/lagoon_island/lagoon.gd)。它在 `_ready()` 中组装生态、探索、航行和水流，正常游玩时再创建 [island_run.gd](../assets/岛屿/lagoon_island/island_run.gd) 的 `Campaign` 实例。只看编辑器的场景树会漏掉这些组件。

| 要查的行为 | 首岛入口 | 复查路径 |
|---|---|---|
| 输入、镜头、操作提示 | [输入适配](../assets/岛屿/lagoon_island/island_controls.gd) → [主流程](../assets/岛屿/lagoon_island/island_run.gd) → [HUD](../assets/岛屿/lagoon_island/island_hud.gd) | [分支与手柄模拟](../tools/lagoon/island_options_check.gd) |
| 白边、拾取、临时手持与投递 | [选中和使用](../assets/岛屿/lagoon_island/island_focus.gd) → [库存与投递](../assets/岛屿/lagoon_island/shore_pack.gd) → [存档](../assets/岛屿/lagoon_island/island_state.gd) | [拾取边界](../tools/lagoon/staging_edges_check.gd)、[交互复测](../tools/lagoon/reuse_check.gd) |
| 采集、动物、钓鱼 | [生态](../assets/岛屿/lagoon_island/ecology.gd)、[动物](../assets/岛屿/lagoon_island/island_fauna.gd)、[抛竿与渔获](../assets/岛屿/lagoon_island/island_angling.gd) | [采集](../tools/lagoon/forage_check.gd)、[岸抛](../tools/lagoon/cast_check.gd) |
| 营地、夜潮、首胜条件 | [营地](../assets/岛屿/lagoon_island/island_camp.gd)、[潮汐](../assets/岛屿/lagoon_island/island_tides.gd)、[遭遇](../assets/岛屿/lagoon_island/island_encounter.gd) | [主线](../tools/lagoon/island_check.gd)、[首胜顺序](../tools/lagoon/tide_check.gd) |
| 水流、演出、回营 | [溪潭](../assets/岛屿/lagoon_island/island_flow.gd)、[特效](../assets/岛屿/lagoon_island/island_effects.gd)、[音效](../assets/岛屿/lagoon_island/island_sound.gd)、[布娃娃](../assets/岛屿/lagoon_island/island_ragdoll.gd) | [演出](../tools/lagoon/staging_check.gd)、[性能](../tools/lagoon/staging_perf_check.gd) |
| 探索、航行与夜钓 | [探索](../assets/岛屿/lagoon_island/exploration.gd)、[航行](../assets/岛屿/lagoon_island/voyage.gd)、[夜钓](../assets/岛屿/lagoon_island/night_fishing.gd) | [探索](../tools/lagoon/explore_check.gd)、[航行](../tools/lagoon/voyage_check.gd)、[外礁](../tools/lagoon/reef_check.gd) |

**存档隔离**　正常游玩读写 `user://coconut_bay_v3.json`。`--fresh` 只对普通游玩开启不读写主线进度的新局。带 `demo_check` 标记的场景使用 `island_check_v1.json` 或 `staging_v9.json`，同一测试存档的用例要串行运行。不要用清空玩家存档的办法重测。

## 怎样读测试结果

- **首岛**　[运行命令](../art_source/岛屿/交付说明.md)和[总回归脚本](../tools/lagoon/verify.ps1)配套。12 月 15 日的[总日志](../art_source/岛屿/第九版实机/v9_grid.txt)覆盖当时的 11 项。后来补了[交互专项记录](../art_source/岛屿/第九版实机/交互复测/reuse_final.txt)，当前脚本含 `reuse` 共 12 项。旧总日志不能证明现有 12 项在同一次运行中全部通过。
- **专项**　岸抛、夜潮性能、演出及其边界和性能另跑。固定步长可查行为，帧率只引用实际渲染记录。第九版未复测电池模式。
- **共享逻辑**　[海岸回归](../tools/run_checks.ps1)和[双端测试](../tests/shore_lan_check.gd)独立于首岛。已有[房主](../art_source/岛屿/第九版实机/交互复测/lan_host.txt)和[访客](../art_source/岛屿/第九版实机/交互复测/lan_guest.txt)日志，未覆盖跨机器延迟。[12 月 7 日基线](test_baseline.md)供历史对照。
- **试玩**　自动化用例能证明对应条件下的结果。玩家报告的问题、舒适度和最终验收以工单反馈为准。

## 文档索引

| 需要查什么 | 读哪些文件 |
|---|---|
| 单机规则与实现 | [PRD](../PRD.md) 开头的第九版和第八版保留规则，[Design](../design.md) §4.15–4.17。更早条目与目标架构按标注使用。 |
| 版本演进 | [工单 02 美术](工单_02_潟湖岛美术.md) → [03 洞湖与生态](工单_03_潟湖岛洞湖与生态.md) → [04 第七版](工单_04_椰影湾Demo交互与营地.md) → [05 第八版](工单_05_椰影湾水域生态与自然遭遇.md) → [06 第九版](工单_06_椰影湾演出与交互反馈.md)。[07 试玩反馈](工单_07_椰影湾试玩反馈与下一轮调整.md)为需求记录，不代表已交付新版。选型编号只在各自工单内有效。 |
| 地图与美术 | [场景流程](岛屿场景优化流程.md)、[已批准的七条探索路线](潟湖岛探索设计_待审批.md)、[早期椰影岛素材](../assets/岛屿/椰影岛/README.md)、[模型规范](小型动物模型规范.md)、[调色板](stylized_palette.md)、[自动生成的资产审计](asset_quality_audit.md)。 |
| 后续设计 | [长期任务池](task.md)、[动物动作](长期优化计划.md)、[改件计划](长期优化计划_枪械改件与改件技能.md)、[飞天鱼竿](长期优化计划_飞天鱼竿.md)、[剧情研讨](../narrative_and_faust_analysis.html)。提案和任务优先级不代表当期排期。 |
| 历史和模板 | [每日任务](daily_task/)、[按日期归档的 Dev](dev-xianyan/)、[xianyan 日志](ai-log-xianyan/)、[haye 日志](ai-log-haye/)、[通用模板](../docs_prompt/README.md)。查过去的决定时再展开。 |
