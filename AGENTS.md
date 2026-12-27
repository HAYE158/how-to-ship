# 《如何开船》协作与开发约定

## 开始工作

先读 [docs/dev.md](docs/dev.md) 的当前状态和关联工单，再按任务查 [PRD](PRD.md)、[Design](design.md) 和代码。接续上一次工作时，读[协作日志](docs/ai-log.md)最新一条并检查 Git 工作区。按日期归档的计划、旧验收记录和通用模板只提供背景。

[开发设计原则](docs/开发设计原则.md)按编号逐项审批。后续开发只执行玩家已批准且在开发索引中列出的版本。待审批、退回和暂缓项仅供讨论，具体数值以对应工单为准。

## 搭档模式 C

- 用户决定体验和取舍，负责试玩并逐步接手小改动。助手前期承担主要实现、排查、验证和记录。用中文解释关键原因，结合本轮真实文件给一个能自己试的小步骤，按用户意愿逐步交接。
- 遇到影响玩法取舍、验收标准或范围的分歧，说明差异和建议，向用户对齐。把用户反馈、推测原因、实际复现和验证结果分开写。
- 收尾更新受影响的文档和[协作日志](docs/ai-log.md)。注明哪些改动原先已有、这次做了什么、测了什么、没测什么和下次从哪接手。自动检查通过和用户试玩通过分别记录。

## Demo 复用与验证

**小改动不需要完整回归测试。** 按实际影响范围做专项验证。涉及共享逻辑时，分别检查测试场地和 Demo 受影响的路径即可。仅在用户明确要求或影响范围广、专项无法覆盖风险时运行完整回归。

为 Demo 新增或扩展功能前，先检查 [测试场地](assets/水/测试场地.tscn) 和它引用的模型、场景、脚本、交互逻辑与测试。沿节点挂载和资源引用查到实际实现，包含运行时创建的组件。

- 有可复用的实现时，优先直接引用原资源或调用原脚本。若实现依赖测试场地的场景结构，先提取共享部分，让测试场地和 Demo 共用同一份逻辑。
- 仅在现有功能无法覆盖需求时补充必要的差异，并在交付时说明复用情况和差异原因。
- 修改共享资源或逻辑后，同时验证测试场地和 Demo 中受影响的路径。

## 当前开发基线与新增约定（2026-12-19）

- **最新交付记录**：详见 [协作日志 LOG-055](docs/ai-log.md#log-055--2026-12-19--工单-07-边界修正与复验) 与 [开发索引](docs/dev.md)。[工单 07](docs/工单_07_椰影湾试玩反馈与下一轮调整.md) 全部 10 项（§01–§10）及附加项（3 槽位存档、手枪环境交互、通用进食动画与咬食音效、无边框全屏、`LOG-052` 运行期底层性能重构）均已落地并通过自动化回归，待玩家集中实机终验。
- **共享木舟与物理同步**：[木舟控制器](scripts/vehicles/canoe.gd)统一承载耐久（`100`）、咬船扣血、沉没隐身禁碰撞、四向水中爬船范围及 `PhysicsServer3D` 安全重置/定位（`reset()` / `set_saved_pose()`）。任何涉及船体、甲板、水面起跳（[lagoon.gd](assets/岛屿/lagoon_island/lagoon.gd)）、`player.gd`、`shore_items.gd`、`shore_hotbar.gd`、`shore_shot_fx.gd` 或 `save_store.gd` 的改动，按上述范围从[海岸回归](tools/run_checks.ps1)与椰影湾 [verify.ps1](tools/lagoon/verify.ps1) 选取相关检查。
- **OP 测试模式、开关与键位红线**：椰影湾 OP 面板使用 **小键盘 `*`（`KEY_KP_MULTIPLY`）** 开关（或 `--op` 启动），进入后立即清空 `state.path` 严禁写入正式槽位。特性开关集中于 [island_features.gd](assets/岛屿/lagoon_island/island_features.gd)（`VITALS_REGEN`、`FAUNA_CONTACT`、`COOKING_V2`、`HUT_LANDING_V2`、`MAP_TELEPORT`）；调试版由 `MAP_TELEPORT` 控制，Release 版自动禁用玩家传送（OP 模式放行）。禁止占用 `F8`（停运）、`F9`（暂停）、`V`（视角/远眺）；鼠标右键在手枪下专用于轻度举枪瞄准（ADS），闪避仅保留 `Ctrl`（手柄 LB）。
- **多槽位存档与写保护**：正式单机存档由共享底层 [save_store.gd](scripts/save/save_store.gd) 管理，写入 `user://worlds/slot_1..3/save.json` 与 `user://worlds/index.json`（当前 `SCHEMA_VERSION = 7`，槽位 1 自动兼容迁移旧版 `user://coconut_bay_v3.json`，v1..v6 旧档兼容读取）；支持烤架订单、非战斗实时坐标、生命/饱食度与木舟停泊位恢复。主档与备份均损坏或遇到高于当前版本的 `schema_version` 时必须进入 `write_locked` 只读保护，严禁静默覆写。自动化测试继续使用隔离路径，不得污染玩家槽位。
- **烹饪、进食、落屋与手绘海图**：零级篝火统一长按 `E` `1.2 s` 单烤全食材（旧便当仅保留存档兼容），一级烤架支持最多 2 张同名异配订单与 10 秒可离开烤制；全部可食食物共用 `player.gd` / `ecology.gd` 抬手咀嚼进食动画与 `"bite"` 音效；一级小屋接地播 `"hut_land"` 重低音与 22 球无接缝非粒子翻卷烟团（旧 `dust()` 与 `"land"` 原样保留）；`M` 键航图由 [capture_island_chart.gd](tools/lagoon/capture_island_chart.gd) + [build_island_chart.py](tools/lagoon/build_island_chart.py) 基于真实地形生成，所有主动传送入口（地图、`H/X/F3` 与 `lagoon.gd` 地标快捷键）统一走 `MAP_TELEPORT`。
- **首岛专项检查**：[verify.ps1](tools/lagoon/verify.ps1) 已接入 `boat_op`、`boss_rework`、`boss_contact`、`rock_collision`（离屏真渲染）、`roast`、`cooking`、`hut_landing`、`map`、`map_window`、`rabbit_quest`、`save_system`、`pistol_upgrade`、`vitals`、`fauna_contact` 等检查（`island`/`check` 按实际窗口校验 `1920x1080`，支持 `-Offscreen`）。新增测试断言标题不要包含 `warning` / `error` / `fail` / `failed` / `cancelled` 字样，以免触发日志严格扫描误报；无头鼠标点击测试使用 `root.push_input(ev, true)` 避免虚拟窗口拉伸偏移。
- **下阶段建议**：集中实机终验工单 07 全部改动后规划下一里程碑（第 2 岛、多人联机接入或 `island_run.gd` / `shore_prototype.gd` 巨型脚本拆分）。
