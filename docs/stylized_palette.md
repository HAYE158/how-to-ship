# 统一调色板与材质规范（Stylized Palette v0.2）

本项目《如何开船》采用**海岛低多边形暖调实用美学**：低金属度、哑光柔和漫反射、高可读性轮廓配色。所有小型动物、沙滩生物、道具、船只与营地资产统一从此 24 色调色板取色，并与 [小型动物模型规范](小型动物模型规范.md)（v0.3）配套使用。

- **调色板资源**：`assets/materials/stylized_palette.tres`（`StylizedPalette`，继承自 Godot 4.7 内置 `ColorPalette`，支持编辑器取色器直接载入 `colors` 及脚本访问 `PALETTE` / `names` / `snap_color()`）
- **脚本定义**：`scripts/resources/stylized_palette.gd`
- **基础材质模板**：`assets/materials/stylized_base.tres`（`StandardMaterial3D`）
- **顶点色吸附工具**：`tools/godot/snap_vertex_colors.gd`（顶部 `PALETTE` 常量与 `.tres` 严格一致）

---

## 1. 24 色统一调色板

### A. 海洋与天空 / UI 强调

| # | 标识 (`name`) | 中文名 | HEX | sRGB (0–255) | 推荐用途 |
|---:|---|---|---|---|---|
| 00 | `deep_sea_steel` | 深海钢蓝 | `#19292f` | `25, 41, 47` | 深水、船体暗部、金属冷影、UI 底色 |
| 01 | `harbor_slate` | 港湾青灰 | `#335461` | `51, 84, 97` | 浅海过渡、船舷涂装、水手服/雨衣冷色 |
| 02 | `mint_seafoam` | 薄荷青 | `#9ce8d3` | `156, 232, 211` | 浪花、浅水高光、浮标/发光点缀、强调色 |
| 03 | `sea_salt_gray` | 海盐灰 | `#c8dce4` | `200, 220, 228` | 浪沫、海雾高光、帆布冷亮部、浅灰石 |

### B. 沙滩、礁石与营地基础

| # | 标识 (`name`) | 中文名 | HEX | sRGB (0–255) | 推荐用途 |
|---:|---|---|---|---|---|
| 04 | `warm_sand` | 沙暖米 | `#e6cfa8` | `230, 207, 168` | 干燥沙滩、贝壳底色、帆布暖底、骨/牙 |
| 05 | `wet_sand` | 湿沙卡其 | `#c4a678` | `196, 166, 120` | 潮间带湿沙、麻绳、编织筐、草帽 |
| 06 | `sea_rock_light` | 海岩浅灰 | `#8b9294` | `139, 146, 148` | 风化礁石、鹅卵石、水泥码头、枪械亮钢 |
| 07 | `sea_rock_dark` | 海岩深灰 | `#4e5659` | `78, 86, 89` | 湿润礁石、船锚、铸铁/枪管暗钢 |

### C. 木材与金属

| # | 标识 (`name`) | 中文名 | HEX | sRGB (0–255) | 推荐用途 |
|---:|---|---|---|---|---|
| 08 | `warm_brass` | 暖金黄铜 | `#ffd58c` | `255, 213, 140` | 黄铜件、营地灯火、钥匙、鱼钩/装饰金属 |
| 09 | `amber_rust` | 琥珀锈铜 | `#c97b38` | `201, 123, 56` | 旧铜件、轻度锈迹、火堆余烬、狐狸亮毛 |
| 10 | `driftwood_brown` | 漂流木棕 | `#9c744f` | `156, 116, 79` | 漂流木、木舟甲板、钓竿、木屋墙板 |
| 11 | `walnut_dark` | 胡桃暗棕 | `#523826` | `82, 56, 38` | 深色龙骨、木柄、湿木桩、树干暗部 |

### D. 植被与海岛地貌

| # | 标识 (`name`) | 中文名 | HEX | sRGB (0–255) | 推荐用途 |
|---:|---|---|---|---|---|
| 12 | `meadow_fresh` | 草地嫩绿 | `#8bc45a` | `139, 196, 90` | 向阳草坡、嫩叶、灌木顶面 |
| 13 | `island_leaf` | 岛叶翠绿 | `#4f8c46` | `79, 140, 70` | 草地中调、棕榈/松针叶、苔藓 |
| 14 | `pine_deep` | 苍松深绿 | `#2c5938` | `44, 89, 56` | 树冠背阴、深林草丛、海藻暗部 |
| 15 | `dry_olive` | 枯草橄榄 | `#8a8f4c` | `138, 143, 76` | 海风枯草、帆布背包、野外道具 |

### E. 沙滩生物与暖色点缀

| # | 标识 (`name`) | 中文名 | HEX | sRGB (0–255) | 推荐用途 |
|---:|---|---|---|---|---|
| 16 | `crab_orange` | 红蟹橘 | `#d95830` | `217, 88, 48` | 沙滩螃蟹、龙虾甲壳、救生浮标、警示涂装 |
| 17 | `crimson_shell` | 绯红甲壳 | `#9e2f28` | `158, 47, 40` | 螃蟹/龙虾暗部、生肉红调、红木漆 |
| 18 | `coral_pink` | 珊瑚粉 | `#f09086` | `240, 144, 134` | 珊瑚、扇贝/海螺内壁、兔耳内侧、肉纹高光 |
| 19 | `shell_cream` | 贝壳乳白 | `#f5ebd6` | `245, 235, 214` | 海螺/扇贝外壁、海鸟腹羽、白兔主色 |

### F. 动物毛皮与中性明暗

| # | 标识 (`name`) | 中文名 | HEX | sRGB (0–255) | 推荐用途 |
|---:|---|---|---|---|---|
| 20 | `fur_russet` | 兽毛赤棕 | `#b85d2e` | `184, 93, 46` | 狐狸/松鼠主毛、棕皮具 |
| 21 | `fur_tawny` | 兽毛暖棕 | `#8c6244` | `140, 98, 68` | 松鼠/浣熊背毛、鹿皮、泥土 |
| 22 | `fur_silver` | 兽毛银白 | `#d4d6d2` | `212, 214, 210` | 蜜獾背纹、浣熊眉纹、狐狸尾尖、白银 |
| 23 | `charcoal_black` | 炭黑 | `#232629` | `35, 38, 41` | 蜜獾/浣熊黑毛、眼睛、鼻头、焦炭、橡胶 |

---

## 2. 基础材质模板（`assets/materials/stylized_base.tres`）

新建资产材质时建议复制 `stylized_base.tres` 后仅替换 `albedo_texture`（禁止在模板文件上直接覆写具体贴图）：

| 属性 | 值 | 说明 |
|---|---|---|
| `diffuse_mode` | `0`（`DIFFUSE_BURLEY`） | **注意**：Godot 4.7.2 中 `BaseMaterial3D.DIFFUSE_BURLEY = 0`（`1` 为 `DIFFUSE_LAMBERT`） |
| `roughness` | `0.85` | 统一哑光风格，审计允许范围 `0.78–0.92` |
| `metallic` | `0.0` | 风格化非金属底色；不使用 metallic 贴图 |
| `metallic_specular` | `0.25` | 抑制过强塑料高光 |
| `cull_mode` | `0`（`CULL_BACK`） | 默认单面背面剔除，禁止随意开启 `CULL_DISABLED` 双面渲染 |
| `vertex_color_is_srgb` | `true` | 保持顶点色在 sRGB 空间与调色板直观一致 |
| `vertex_color_use_as_albedo` | `false` | 纯贴图模型保持关闭；仅含 `COLOR_0` 顶点色微调的资产在副本中勾选 |

---

## 3. 配色与使用规则（v0.2）

1. **贴图优先**：配色直接画在 `≤ 512×512` 的 sRGB 无 Alpha `albedo` 贴图上（`<name>_albedo.png`），不允许「无贴图纯顶点色」正式交付。
2. **严控自由取色**：新物种与新道具优先从上述 24 色中挑选主色、辅色与点缀色；如需局部明暗过渡，可在同色相内微调亮度或叠加顶点色微调。
3. **顶点色吸附**：使用顶点色微调的模型，入库前用 `tools/godot/snap_vertex_colors.gd` 吸附到统一色板。

---

## 4. 配套工具命令示例（PowerShell 5.1）

```powershell
# 安装 Python 依赖（numpy + Pillow）
pip install -r tools/requirements.txt

# 1) 单文件 / 目录质检 GLB（FAIL 退出码 1，PASS/WARN 退出码 0）
python tools/inspect_glb.py assets/beach_crab/beach_crab.glb
python tools/inspect_glb.py assets/models --json

# 2) 清洗 GLB（默认 --keep-texture，绝不覆盖源文件）
python tools/glb_clean.py assets/beach_crab/beach_crab.glb --report-only
python tools/glb_clean.py assets/beach_crab/beach_crab.glb --out out/beach_crab --palette 32 --max-tex 512

# 调试用：显式烘成平面顶点色（产物须标注「无贴图（调试）」）
python tools/glb_clean.py assets/beach_crab/beach_crab.glb --out out/crab_vc --vertex-color --flat --sample brightest --normalize-target 0.7

# 3) 顶点色吸附到 24 色板（dry-run 预览 / 输出到新路径）
$godot = "..\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . --script res://tools/godot/snap_vertex_colors.gd -- res://assets/动物/fox.tscn --dry-run
& $godot --headless --path . --script res://tools/godot/snap_vertex_colors.gd -- res://assets/动物/fox.tscn --out res://tmp/fox_snapped.tscn --metric weighted

# 4) 运行全项目 3D 资产审计并更新 docs/asset_quality_audit.md
& $godot --headless --path . --script res://tests/asset_audit_check.gd
```
