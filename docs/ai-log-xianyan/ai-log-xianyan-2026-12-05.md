# 《如何开船》AI 协作与开发日志 · 2026-12-05

| 项目 | 内容 |
|---|---|
| 编写 | xianyan · 2026-12-05 |
| 协作工具 | Antigravity |
| 关联 | [每日任务书](../daily_task/daily_task_2026-12-05.md) · [上一日 AI-Log](ai-log-xianyan-2026-12-04.md) · [本日 Dev](../dev-xianyan/dev-xianyan-2026-12-05.md) · [PRD v0.2.20](../../PRD.md) · [Design v0.15](../../design.md) |

## LOG-027 · T-37 枪械升级与改件接口预留

- 新增 [weapon_upgrade_defs.gd](../../scripts/prototype/weapon_upgrade_defs.gd)，按 Design §4.7 / §5 预留 `WeaponModDef`（强校验 `stat_deltas` 与 `drawback_deltas` 均非空、无 `price` 字段、`unlock_source` 仅允许 `base_with_weapon` / `first_clear`）、`WeaponUpgradeDef`（固定 `mod_slot_count = 1`）、`ModUnlockDef`（`ttl_sec = 60.0`、`grants_inventory = false`）与 `PlayerWeaponState`（按玩家各自维护 `equipped_mods` 单槽/空槽与 `mastery` 计数器）。

## LOG-028 · T-35 枪械基础参数与类《无畏契约》手感数学

- 新增 [firearm_defs.gd](../../scripts/prototype/firearm_defs.gd) 与 [firearm_rules.gd](../../scripts/prototype/firearm_rules.gd)，固化手枪/步枪/狙击枪参数初值与 `resolve_effective()` 组合管线（基础值 → 熟练度手感层不加伤害 → 改件收益/代价 → 上下限 clamp）。
- 落地水平速度 `< 0.6 m/s` 且落地触发的 `0.12–0.18s` 急停收敛、移动/滞空散布放大、前 3 发极低横向偏移（步枪 `±0.10°`）、`max_recoil_deg` 封顶、停火平滑回正、距离衰减、爆头/弱点倍率及测试期 `10` 伤覆盖开关。

## LOG-029 · T-34 三把枪实体模型、共用贴图与正交映射图标

- 生成海岛实用美学共用调色板贴图 [firearms_albedo.png](../../assets/道具/firearms_albedo.png)（256×256 sRGB 无 alpha，深海钢蓝 / 漂流木暖棕 / 复古黄铜 / 海盐灰 / 青色镜片），构建并保存 [pistol.tscn](../../assets/道具/pistol.tscn)（含可动滑套 `Slide`）、[rifle.tscn](../../assets/道具/rifle.tscn) 与 [sniper.tscn](../../assets/道具/sniper.tscn)（含可动拉栓 `BoltHandle` 与 `ScopeCamera`），统一配置 `MuzzleSocket`、`GripSocket`、`OffhandSocket` 及 `AttachMuzzle / AttachMag / AttachOptic` 挂点。
- 新增可复用正交渲染脚本 [render_firearm_icons.gd](../../tools/render_firearm_icons.gd)，在 D3D12 Forward+ 透明 `SubViewport`（4× MSAA + 三点光）下渲染生成 `pistol.png`、`rifle.png`、`sniper.png`（256×256），实机目视核验无裁边、无白模与接缝瑕疵（并精修了狙击木托与机匣接合处），登记至 [shore_items.gd](../../scripts/prototype/shore_items.gd) 与 [shore_hotbar.gd](../../scripts/prototype/shore_hotbar.gd)。

## LOG-030 · T-36 持枪动作、动态准星、权威射击与靶场接入

- 在 [player.gd](../../assets/角色/player.gd) 接入单手手枪与双臂长枪持姿（第一/第三人称区分清晰）、滑套回弹、拉栓周期、换弹倾斜压枪与 ADS FOV 平滑缩放（狙击开镜隐藏枪模防穿镜）。
- 在 [shore_hud.gd](../../scripts/prototype/shore_hud.gd) 接入按散布角与相机 FOV 实时换算像素的 4 线动态十字准星（急停收敛薄荷绿轻提示、普通/爆头 `×` 与瞬镜命中提示）、航海刻度狙击镜遮罩与右下角弹匣/换弹提示；划桨或打开菜单自动隐藏。
- 在 [shore_prototype.gd](../../scripts/prototype/shore_prototype.gd) 接入房主权威射击校验（持枪、余弹、射速 CD、换弹锁、起点合理性）、射线命中与部位倍率结算、全端枪口火光 + `0.08s` 曳光弹道、`R` 换弹与切槽/`Q` 丢弃/上下船打断不补弹。
- 在 [melee_practice.gd](../../scripts/prototype/melee_practice.gd) 为稻草靶自动补齐头部弱点 `HeadHurtbox` 与持续 3 秒的靶面弹着点标记，并在 [测试场地.tscn](../../assets/水/测试场地.tscn) 新增三把枪陈列台与 30m 远距靶 `StrawDummy30m`。

## LOG-031 · T-38 单双人验收与回归

- 单人枪械自动化测试 [shore_firearm_check.gd](../../tests/shore_firearm_check.gd)（37 项断言）全部 `PASS`；既有生态回归 [shore_ecology_check.gd](../../tests/shore_ecology_check.gd)（`T28/T33 SINGLEPLAYER: PASS`）与水域回归 [shore_water_zones_check.gd](../../tests/shore_water_zones_check.gd)（`T25 SINGLEPLAYER: PASS`）零回归。
- 同机双 Godot 进程 ENet UDP `7000` [shore_lan_check.gd](../../tests/shore_lan_check.gd) 扩展枪械联机用例（手枪单手 vs 步枪双臂第三人称持姿同步、权威射击扣 1 发无双倍扣弹、`Q` 丢弃与双人 `E` 抢拾零复制），双端全部 `PASS`。
