# 《如何开船》AI 协作与开发日志 · 2026-12-07

| 项目 | 内容 |
|---|---|
| 编写 | lead（AI 协作）· 2026-12-07 |
| 协作工具 | DeepSeek Harness |
| 关联 | [每日任务书](../daily_task/daily_task_2026-12-07.md) · [上一日 AI-Log](ai-log-xianyan-2026-12-05.md) · [本日 Dev](../dev-xianyan/dev-xianyan-2026-12-07.md) · [PRD v0.2.21](../../PRD.md) · [Design v0.16](../../design.md) |

> 本日补记 2026-12-06 至 12-07 的四个提交（此前只有代码、没有 daily/dev/ai-log），并补齐三笔账。

## LOG-032 · 文档目录重组与链接治理

- 把 `docs/` 下散落的日报、Dev、AI-Log 分到 `daily_task/`、`dev-xianyan/`、`ai-log-xianyan/`、`ai-log-haye/` 四个子目录，根目录只留 PRD、Design、任务池、规范与两份长期计划。
- 重组后原有相对链接（`../PRD.md`、`task.md`、`dev-xianyan-*.md` 等）全部指向错误层级。新增 [check_doc_links.py](../../tools/check_doc_links.py)：扫描全库 markdown 相对链接，按唯一文件名补齐正确相对路径；`--fix` 直接改写，默认只报告。
- 结果：全库 0 断链；`design.md`、`task.md`、两份长期计划与 12-05 日报的链接已同步修正。

## LOG-033 · 3D 资产 QA 管线与统一调色板

- 新增 [inspect_glb.py](../../tools/inspect_glb.py)（只读检查：尺寸、轴心、朝向、面数、贴图、材质槽、扩展）与 [glb_clean.py](../../tools/glb_clean.py)（清洗：去扩展、关双面、烘焙旋转、按物种缩放、pivot 归底、保留贴图与 UV）。
- 新增 headless 审计 [asset_audit_check.gd](../../tests/asset_audit_check.gd)，扫描 `assets/` 下 45 个文件，自动生成 [asset_quality_audit.md](../asset_quality_audit.md)；阈值：单资产 ≤3,000 面、贴图 ≥256（低清判定 ≤64 或 ≤4096 像素）、`roughness 0.78–0.92`、`metallic 0`、单面、`DIFFUSE_BURLEY`。
- 落地 24 色统一调色板 [stylized_palette.tres](../../assets/materials/stylized_palette.tres)（`StylizedPalette` 继承 `ColorPalette`）、基础材质 [stylized_base.tres](../../assets/materials/stylized_base.tres) 与顶点色吸附工具 [snap_vertex_colors.gd](../../tools/godot/snap_vertex_colors.gd)；规范文档 [stylized_palette.md](../stylized_palette.md)。
- 审计首轮结论：40 个有效资产中纯原生占位 2、缺贴图/低清 12、PBR 偏离 6、超面 3（水母 7,760 / 海胆 3,700 / 狼 8,372）、无 LOD 39。

## LOG-034 · 模型贴图化与 GLB 清洗

- 动物、道具、木舟全部补 albedo 贴图并统一到哑光 PBR；`beach_crab.glb` 从 383 KB 降到 140 KB，开启 `generate_lods`，成为审计中唯一全项 PASS 的资产。
- 保留既有朝向（`-Z` 前）、脚底原点与 `world_model` 复用关系；贴图统一 256×256 / 512×512 sRGB 无 alpha，符合《小型动物模型规范》v0.2。
- 遗留：帆船仍有 24 个纯色材质项；`dock_cap`、`respawn_cabin` 仍是纯原生几何体；水母、海胆、狼超面且无贴图。

## LOG-035 · L-21 渐变速转向与 L-22 蜜獾步态

- [shore_wildlife.gd](../../scripts/prototype/shore_wildlife.gd)：新增 `Site.heading` / `angular_velocity` / `speed` / `alignment` / `turn_rate_norm` / `avoid_side` 等状态；`steer_toward()` 按物种配置做角加速度限幅、刹车曲线与朝向-位移耦合（`|delta| > 60°` 原地转身或压到 28% 速度，`< 20°` 恢复满速）；`snap_facing()` 只给生成、传送、复活、跃扑落地等白名单用；`_step_land()` 的七方向探测加入 420 ms 同侧迟滞，避免树边摆头。
- [wildlife_motion.gd](../../scripts/prototype/wildlife_motion.gd)：`step()` 增加 `turn_rate` / `alignment` 入参；步幅按实际速度映射，停步时用 0.20 s 收步到最近落足零点而不是冻结在半步；转身时躯干内侧 roll（≤0.11 rad）与头部预转（0.16 rad）。
- L-22 蜜獾：`honey_badger.tscn` 把腿与脚掌重组到 `FrontLeftHip / FrontRightHip / HindLeftHip / HindRightHip` 四个 `Node3D`，`_animate_badger()` 用对角步态 + 重踏沉降 + 冲锋前倾 + 转身 roll 驱动；普通与 Boss 共用模板，靠 `is_boss` 调步频与幅度。
- 验收：生态测试逐物种卡 180° 转身时长、单帧 yaw、起步到 90% 速度、绕障反转、转身 roll、头部预转；LAN 测试在狐狸 180° 转身时对比双端位置/朝向差与单帧跳变。

## LOG-036 · 玩家手感：手臂、划桨与近战

- [player.gd](../../assets/角色/player.gd)：新增第一人称手臂建模（`_build_hand_node` / `_build_loft_mesh`）、呼吸与移动摆动、落地下沉、镜头后坐与震动、近战拖影（`ImmediateMesh`）与命中停顿（hitstop）。
- [rowing_pose.gd](../../assets/角色/rowing_pose.gd)：改为直接驱动 `Skeleton3D`（骨盆/脊柱/胸/头/锁骨）输出划桨姿态，`set_stroke()` 接收两侧桨的相位与力度，替代整臂旋转。
- [melee_attack.gd](../../scripts/prototype/melee_attack.gd)：命中时触发停顿与拖影采样，供第一/第三人称共用。
- 回归：单人枪械、近战与 LAN 持姿用例保持 PASS。

## LOG-037 · 补账：文档追平、姿态包决策与回归入口

- **账① 文档断层**：补齐 12-07 任务书、Dev v0.11、本日志；`task.md` 标记 L-21 完成 / L-22 进行中；长期优化计划升 v0.3 并记录落地证据；PRD 升 v0.2.21；Design 升 v0.16。
- **账② L-21 姿态包**：代码仍是 `POSE_INTERVAL = 0.075`（13.3 Hz）+ `REPLICA_INTERP_RATE = 24`。**决定本期不调到 20–24 Hz**：LAN 用例已卡住朝向差 <10° 与单帧跳变 <18°，提高发包频率只是拿带宽换平滑，M1 期不做无收益的联机改动；升级触发条件（弱网回归出现甩头 / 四人同屏）写进计划书 §3.3。
- **账③ 回归入口**：新增 [run_checks.ps1](../../tools/run_checks.ps1)，一条命令跑完水域、生态、枪械、资产审计与双进程 LAN，输出汇总与日志目录，失败 exit 1。T-41 负责接入每日流程并把 L-21/L-22 指标落成基线表。
- **wolf 核对**：按《小型动物模型规范》v0.2 逐项比对，`wolf.tscn` 面数 8,372（上限 3,000）、材质 8 个（上限 1）、无 albedo 贴图（v0.2 起必须 1 张），三项越界，且规范适用范围不含狼。本轮**未**修改 `wildlife_spawn.gd`——物种接入所需的 `WOLF_MEAT`、`Species.WOLF`、掉落表与 AI 都还不存在，直接加会空引用。

## LOG-038 · 对齐：wolf 归入第 2 岛精英、审计去时间戳与门禁口径

- **wolf 定案（A）**：归类为**第 2 岛精英、与蜜獾同列**；本轮只收敛**材质与贴图**——8 材质并 1、补 1 张 ≤512 albedo；**面数 8,372 保留，减面与 LOD 归 L-16**（按“大型怪面数以后再说”改回）。蜜獾同步把 7 材质（含 2 个程序化 Shader）并为 1 材质，已有 256 albedo 保留；面数 2,840 已达标，LOD 随 L-16。规范升 v0.3，§2.1 写明“面数/LOD 本轮不强制”。物种接入（`WOLF_MEAT`、`Species.WOLF`、掉落表、AI）随第 2 岛内容另排，任务书 §4 留 T-47 占位。
- **资产审计去时间戳**：确认 `docs/asset_quality_audit.md` 不再写生成时间，避免每次跑门禁都产生脏 diff。本轮只登记，T-41 执行时改 `asset_audit_check.gd` 一行。
- **门禁口径**：**默认全量**（含双进程 LAN），不自动降级；需要快跑时手动 `-SkipLan`。只考虑 Steam / Windows，不为 Linux CI 提前改脚本。
- **本机环境**：已把用户环境变量 `GODOT_BIN` 指向本机的 console 版 Godot 4.7.2（`...\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`），`--headless --version` 返回 `4.7.2.stable.official`；用该 exe 跑 `shore_water_zones_check.gd` 得到 `T25 SINGLEPLAYER: PASS`，headless 链路可用。路径只在本机，不写进仓库。
- **脚本语言**：`run_checks.ps1` 只是 PowerShell 薄封装，测试本体全部是 GDScript；将来若转 CI（bash / Python / Godot 内 runner），只需复刻 `godot --headless --path . --script ...` 命令行，不构成迁移风险。
