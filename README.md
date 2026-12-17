# AntiHarmony（反和谐·基础工具）

面向《魔兽世界》正式服 **12.1.7（TOC `120107`）** 的初始化插件。定位是"地基"插件：反和谐相关能力 + 一批常用基础功能 + 12.1 API 现状整理。

## 目录结构

```
AntiHarmony.toc      TOC 元数据（Interface 120107，SavedVariables 声明）
Core.lua             命名空间、默认值、开关注册表（TOGGLES）、CVar 预设、通用工具
Harmony.lua          反和谐检测（overrideArchive）
AutoActions.lua      自动修理 / 自动卖灰
Info.lua             FPS/耐久度信息面板 + 小地图径向耐久环
ItemLevelOverlay.lua 装备等级显示（背包装备 + 人物装备槽直接标注装等）
CombatIcon.lua       战斗状态图标（按专精风格播放叠加层动画）
Media/               战斗图标贴图（256 个 .tga，部分为后续扩展预留）
Performance.lua      帧数优化（画质降档预设，自动备份/恢复原画质）
Settings.lua         设置面板（Blizzard Settings API）
Commands.lua         /ah 命令
Shortcuts.lua        快捷命令（/rl /fs /qg）
```

## 安装

1. 把本仓库（或仓库内全部文件）复制到 `_retail_/Interface/AddOns/` 下，**文件夹命名为 `AntiHarmony`**（`Media/` 路径硬编码了该文件夹名）；
2. 进入游戏，在角色选择界面确认插件列表中出现 "AntiHarmony" 并勾选启用；
3. 登录角色即生效。默认会应用"技能队列 180ms"一项设置（反和谐默认关闭，需手动开启）；
4. 首次安装后请**重启一次游戏**，客户端才会加载 `Media/` 里的战斗图标贴图；
5. 卸载：删除 `Interface/AddOns/AntiHarmony/`，同时在 `WTF/Account/<账号>/SavedVariables/` 删除 `AntiHarmonyDB.lua`。

---

## 功能说明

本插件共 10 个可开关功能，按用途分为四组。所有开关均可在设置面板勾选，也可用 `/ah` 命令切换；除另有说明外，改动即时生效，无需重载。

### 总览

| 分组 | 开关 | 作用 | 默认 |
| --- | --- | --- | --- |
| 反和谐 | 模型/特效反和谐 | 国服写入 `overrideArchive=0`，加载未和谐模型/特效 | 关闭 |
| 基础 | 自动修理 | 打开商人时自动修理（优先公会资金） | 关闭 |
| 基础 | 自动出售灰色物品 | 打开商人时自动卖掉灰色品质物品 | 关闭 |
| 基础 | 技能队列窗口 | `SpellQueueWindow=180`，缩短技能预输入窗口 | 开启 |
| 显示 | FPS/耐久度面板 | 屏幕显示帧数 + 装备平均耐久（可拖动） | 开启 |
| 显示 | 耐久度光环 | 小地图外圈画出装备耐久径向环 | 开启 |
| 显示 | 战斗状态图标 | 进/出战斗瞬间播放职业/专精动画 | 开启 |
| 显示 | 装备等级显示 | 背包装备、身上装备槽直接标注装等（按品质着色） | 开启 |
| 工具 | 帧数优化 | 按档位降画质换 FPS，可一键恢复 | 关闭 |
| 工具 | 画面锐利 | 100% 渲染 + CMAA2 锐化，人物不发虚 | 关闭 |
| 工具 | 技能特效增强 | 粒子/法术密度拉高，地面技能圈更清晰 | 关闭 |

另有两项**手动触发**（非开关）：

| 功能 | 触发方式 | 作用 |
| --- | --- | --- |
| CVar 优化预设 | `/ah tune` 或面板按钮 | 写入视角拉远、鼠标悬停拾取 |
| 窗口/全屏切换 | `/fs` | 调用引擎 `ToggleWindowMode` |

---

### 反和谐（国服）

- 仅国服客户端（`zhCN`）生效；其它语言自动跳过。
- 开启后写入 `overrideArchive=0` 并持久化到 `WTF/Config.wtf`，**重启游戏后当前会话生效**。
- 默认**关闭**，避免国服拉取器每次启动因该值触发"重新应用设置"读条。
- `/ah check` 可查看当前状态（已开启 / 未开启 / 不可用 / 非国服 / 未知）。若显示“不可用”，说明客户端已移除/不提供该 CVar（见下）。
- **12.2.0 变更（PTR，build 71330 起）**：`overrideArchive` 已从客户端 CVar 列表中移除（`C_Console`/`C_CVar`/`C_Locale` API 本身无变化，也没有新增替代 CVar/API）。届时 `C_CVar.SetCVar("overrideArchive","0")` 会被拒绝，插件会提示“当前客户端已移除/不提供 overrideArchive”，手动改 `Config.wtf` 也不会生效；12.1.7 及之前仍可正常使用。
- 图标还原不属本插件：自行把未和谐图标放入 `_retail_/Interface/ICONS/` 后重启即可。

**启动器重置 `Config.wtf`（已知边界）**

- 战网/国服启动器在更新或部分退出场景会**重写** `WTF/Config.wtf`，抹掉手动加的 `SET overrideArchive "0"`；只读属性也可能在强制更新时被绕过。NGA 共识：改文件前先完全退出战网，改完再开；或改完用 `Wow.exe` 直启绕过启动器写回。
- **Lua 无法根治**：插件在游戏内运行，读不到"启动前"的文件状态，也拦不住启动器重写；只能在每次登录时重放 `C_CVar.SetCVar("overrideArchive","0")`（本插件开关开启时已做），让**下一次**退出时游戏自己把值写回 `Config.wtf`。当前会话若启动时已被重置，仍需重启才生效。
- 网易 DD 的反和谐不走这条链路：其启动器按国服 build 拉云端 patch 列表做**模型文件替换**（在游戏外完成），因此不依赖 `overrideArchive`、也躲开了 `Config.wtf` 被重置的问题。本插件只用官方 CVar，不做文件替换。

### 自动修理 / 自动卖灰

- 监听 `MERCHANT_SHOW`：打开任何商人界面时立即执行；若商人数据尚未就绪（没发现灰色物品），之后 0.25s / 1.2s 再补两次。发现灰色物品后只请求一次出售并打印一次数量，后续重试自动停止；商人中途关闭则跳过所有延迟回调，不调用任何商人接口。
- 手动测试：面板里的「立即出售 / 立即修理」按钮，或 `/ah sell now`、`/ah repair now`（会打印数量与失败原因）。
- **修理**：`CanMerchantRepair()` 为真时调用 `RepairAllItems(CanGuildBankRepair())`，优先扣公会修理资金。
- **卖灰**：优先调用暴雪官方的 `C_MerchantFrame.SellAllJunkItems()`（与商人界面"出售所有垃圾"按钮同一条路径），一次卖掉所有灰色物品。
- **已知暴雪 bug 的兜底**：只要背包里有一件商人拒收的灰色物品（任务物品等，`hasNoValue = true`），"出售所有垃圾"会整体中断，表现就是点按钮没反应。插件在 0.4s / 1.5s 后用 `C_Container.UseContainerItem` 逐件补卖**能卖**的灰色物品（自动跳过拒收的），并提示有几件需要手动处理。这个补卖也挂在商人界面的"出售所有垃圾"按钮上——所以你点暴雪那个按钮，真正卖不掉时插件会把能卖的卖掉。
- 接口不存在的老客户端才退回纯逐件出售。
- 两者独立开关，互不影响；仅在商人界面触发，不修改暴雪框架的外观/布局（只给商人按钮追加一个 OnClick 后置脚本）。
- 调试：商人界面开着时，`/ah debug` 会列出背包里的灰色物品并标出商人不收的那几件。

### 技能队列窗口

- 开启时写入 `SpellQueueWindow=180`（默认 400ms），技能预输入窗口变短、连招手感更紧。
- 仅在开关为开时写入；关闭不会主动恢复旧值（CVar 持久在 Config.wtf，可手动改回）。
- 进游戏若开关仍为开，会自动重放写入。

### FPS/耐久度面板

- 一行显示 `FPS: NNN   耐久: NN%`，每 0.5s 刷新。
- 耐久为 18 个装备槽位的平均值：≥50% 绿、≥25% 黄、<25% 红；`max == 0` 的项跳过（防 -nan），读不到数据时沿用上次数值而不是显示假的 100%。
- **每 0.5s 主动重读耐久**（不只依赖事件）：`UPDATE_INVENTORY_DURABILITY`、`PLAYER_EQUIPMENT_CHANGED` 负责即时更新，周期复算兜底，修理/损耗后数值必定跟上。
- 圆角半透明背景（暴雪 Tooltip 贴图），框体随文字自适应宽高。
- 左键按住可拖动，位置存入 `statusPos`；默认停靠小地图左上角。
- 纯 UI 展示，不读取任何战斗/秘密数据。

### 耐久度光环

- 用 12.1 新增的 `TextureBase:SetRadialProgressBar*` 在小地图外圈画一圈耐久环，颜色规则与面板一致。
- 与面板共用同一份耐久数据；随面板的 0.5s 周期复算同步，另在 `UPDATE_INVENTORY_DURABILITY` / `PLAYER_EQUIPMENT_CHANGED` 时即时刷新（仅在数值变化时重绘）。
- 若客户端不支持径向进度条 API，功能自动禁用（探测一次后缓存）。
- 纯表现层，不读战斗数据、不 hook 框架。

### 战斗状态图标

- **进战斗**（`PLAYER_REGEN_DISABLED`）：屏幕中央偏上（y≈280）显示当前专精图标，按风格播放叠加层动画约 0.8s，再淡出约 0.35s。
- **出战斗**（`PLAYER_REGEN_ENABLED`）：同一位置播放"由大收拢"的回收动画，与进入方向相反、一眼可辨。
- 尺寸 130×130，防重入（连续进出战斗不闪烁）。
- 贴图来自 `Media/`，按 specID 映射；动画风格四类：
  - `swell` 光圈涨缩：层同步外扩 + 淡出
  - `spark` 粒子四散：层错开向外散开 + 淡出
  - `converge` 聚拢：层由大收拢到小 + 淡出
  - `static` 静态：仅主图显示后淡出
- 唤魔师无对应资源，不显示；射击猎走 `static`；复仇DH 复用浩劫的图标与 `swell` 动画（原复仇盾图标过小、不明显）。恶魔猎手未收录的专精也会自动回退到浩劫图标。
- 纯贴图动画，不读取任何战斗数据、不影响战斗行为。

### 装备等级显示

- **背包装备**：背包 / 材料袋 / 银行背包里每件武器、护甲，左下角标注实际装等（`C_Item.GetCurrentItemLevel`，含升级/奖励加成），按品质着色；可堆叠时显示为 `装等x数量`（原生数量在右下角，互不遮挡）。
- **人物装备**：角色面板 16 个装备槽（头/颈/肩/胸/腰/腿/脚/腕/手/双戒指/双饰品/背/双手）底部标注装等。
- 物品资料未加载时先排队、由驱动器每帧最多发出 2 个 `C_Item.RequestLoadItemData`（避免一次性请求几十件物品造成卡顿），`ITEM_DATA_LOAD_RESULT` 到达后只补刷当时没拿到装等的那几项，不会闪烁或报错。
- 刷新时机：`PLAYER_EQUIPMENT_CHANGED`（只刷该槽位）、`UNIT_INVENTORY_CHANGED`（只刷装备槽）、`BAG_UPDATE_DELAYED`、物品资料加载完成，外加背包打开期间每 2s 的兜底全量刷新（覆盖排序/搜索等不触发事件的重排）。开包后先等 0.35s 让暴雪完成动画与布局再动手；所有刷新统一进队列去重，**每帧最多处理 10 项**，唤醒当帧不干活，行走中开包也不掉帧。**不 hook 任何暴雪函数**，全部走事件与自有扫描。
- `/ah ilvl` 打印装等报告：人物平均/穿着装等 + 背包装备件数与清单（按装等排序，最多列 12 条）。
- 数据只读：不写 CVar、不修改物品、不读取任何战斗/秘密数据。

### 帧数优化（三档）

按档位写入一组画质 CVar，用画质换 FPS；首次开启时自动备份原值，关闭时恢复。

| 档位 | 名称 | RenderScale | 阴影 | 粒子/法术 | SSAO | 视野距离 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 轻度 | 0.9 | 3 | 3 | 2 | 7 |
| 2 | 标准（默认） | 0.8 | 2 | 2 | 1 | 6 |
| 3 | 激进 | 0.65 | 1 | 1 | 0 | 4 |

- 开关：`/ah boost [1-3\|on\|off]`；不带参数翻转当前开关。
- 档位变化时若已开启，立即按新档位重写。
- 进游戏若开关仍为开，自动重放当前档位预设。
- 关闭或 `/ah reset` 时从 `fpsBackup` 恢复。

### 画面锐利

强制清晰渲染，适合"人物不要发虚"的 1080p 需求：

- `RenderScale=1.0`、`DynamicRenderScale=0`
- `ResampleAlwaysSharpen=1`、`ResampleSharpness=0.15`
- `ffxAntiAliasingMode=4`（CMAA2）、`CMAA2ExtraSharpness=1`

首次开启备份原值，关闭恢复。

### 技能特效增强

拉高特效可见度，适合"技能效果要较清楚"：

- `graphicsParticleDensity=3`（粒子：Good）
- `graphicsSpellDensity=5`（法术密度：Everything）
- `graphicsProjectedTextures=1`（投影纹理）

首次开启备份原值，关闭恢复。

### CVar 优化预设（手动）

执行 `/ah tune` 或点击面板"应用 CVar 优化"按钮时写入：

```
cameraDistanceMaxZoomFactor = 2.6   视角最大拉远距离（零售上限 2.6）
lootUnderMouse = 1                  鼠标指向拾取
```

### 快捷命令（非开关）

| 命令 | 行为 |
| --- | --- |
| `/rl` | 重载界面（`ReloadUI`） |
| `/fs` | 窗口化/全屏切换（写入引擎 `ToggleWindowMode`，12.1 已无 `gxWindowed`） |
| `/qg` | 若任务框体可见，点击当前可用的完成/接受/继续按钮；战斗中拒绝执行 |

---

## 使用方法

### 打开设置面板

三种等价方式：

1. **菜单**：`Esc → 选项 → 插件 → 反和谐·基础工具`
2. **命令**：`/ah panel`
3. **面板内按钮**：工具分区可一键"应用 CVar 优化 / 恢复默认设置"

面板分区：

| 分区 | 内容 |
| --- | --- |
| 反和谐 | 当前状态文本 + 重新检测按钮 + 反和谐开关 |
| 基础功能 | 自动修理 + 立即修理、自动卖灰 + 立即出售、技能队列 |
| 显示 | FPS 面板、耐久光环、战斗图标、装备等级显示 |
| 工具 | 帧数优化、画面锐利、技能特效增强；应用 CVar / 恢复默认按钮；底部说明文字 |

勾选任一开关立即生效并写入本角色 SavedVariables（`AntiHarmonyDB`）。

### 用命令开关功能

主命令为 `/ah`（大小写不敏感）。开关类命令一般接受 `on` / `off`；不少命令不带参数则**翻转**当前状态。

#### 必备

| 命令 | 说明 |
| --- | --- |
| `/ah help` | 打印命令帮助 |
| `/ah panel` | 打开设置面板 |
| `/ah check` | 反和谐状态检测 |
| `/ah debug` | 卖灰诊断：接口是否存在、开关状态、商人界面、灰色物品数量 |
| `/ah reset` | 恢复全部默认值（含画质备份恢复） |

#### 开关（`on` / `off`）

| 命令 | 对应开关 |
| --- | --- |
| `/ah harmony on\|off` | 模型/特效反和谐（仅国服） |
| `/ah repair on\|off` | 自动修理（`/ah repair now` 立即修理） |
| `/ah sell on\|off` | 自动出售灰色物品（`/ah sell now` 立即卖灰） |
| `/ah spellqueue on\|off` | 技能队列 180ms |
| `/ah combat on\|off` | 战斗状态图标 |

#### 开关（可带参数，省略则翻转）

| 命令 | 对应开关 |
| --- | --- |
| `/ah fps [on\|off]` | FPS/耐久面板 |
| `/ah ring [on\|off]` | 耐久度光环 |
| `/ah ilvl [on\|off]` | 装备等级显示 |
| `/ah sharp [on\|off]` | 画面锐利 |
| `/ah fx [on\|off]` | 技能特效增强 |

#### 帧数优化

| 命令 | 行为 |
| --- | --- |
| `/ah boost` | 翻转开关（开则用当前档位，关则恢复备份） |
| `/ah boost on` | 用当前档位开启 |
| `/ah boost off` | 关闭并恢复原画质 |
| `/ah boost 1` | 开启并切到轻度 |
| `/ah boost 2` | 开启并切到标准（默认） |
| `/ah boost 3` | 开启并切到激进 |

#### 手动工具

| 命令 | 行为 |
| --- | --- |
| `/ah tune` | 应用视角/拾取 CVar 预设 |
| `/ah ilvl` | 打印装等报告（人物平均/穿着装等 + 背包装备清单） |

#### 全局快捷键

| 命令 | 行为 |
| --- | --- |
| `/rl` | 重载界面 |
| `/fs` | 切换窗口化/全屏 |
| `/qg` | 交接当前任务（点击系统按钮） |

### 典型使用流程

**首次安装（国服反和谐）**

1. 装好插件、重启一次游戏（加载 Media 贴图）。
2. `/ah harmony on` 或面板勾选"模型/特效反和谐"。
3. **完全退出并重启游戏**（若走战网更新，先确认开关为开——登录时插件会重写被启动器抹掉的值）。
4. `/ah check` 应显示"已开启"。
5. 若仍显示未开启：完全退出战网后手动在 `WTF/Config.wtf` 末行加 `SET overrideArchive "0"`，再启动；详见「反和谐」小节的启动器重置说明。

**1080p 清晰画质（人物锐 + 特效清楚）**

1. `/ah sharp on` —— 100% 渲染 + 锐化，人物不发虚。
2. `/ah fx on` —— 粒子/法术密度拉高，地面技能圈更清楚。
3. **不要**同时开 `/ah boost 2|3`（会把 RenderScale 和粒子密度再压回去）。若必须提帧，用 `/ah boost 1` 轻度档，或关掉 sharp/fx 二选一。

**团本/大秘境提帧**

1. `/ah boost 3`（激进）或 `/ah boost 2`（标准）。
2. 需要时 `/ah sharp off`、`/ah fx off`，避免互相覆盖。
3. 打完 `/ah boost off` 一键恢复原画质。

**日常商人**

1. `/ah repair on`、`/ah sell on`。
2. 之后每次打开商人自动修理 + 卖灰，无需再点。

**恢复一切默认**

- `/ah reset` 或面板"恢复默认设置"：所有开关回到默认，帧数/锐利/特效的画质备份一并写回。

### 配置存放位置

| 内容 | 位置 | 说明 |
| --- | --- | --- |
| 插件开关 | `WTF/Account/<账号>/<服务器>/<角色>/SavedVariables/AntiHarmonyDB.lua` | 每角色独立；删除即恢复默认 |
| 游戏 CVar | `WTF/Account/<账号>/SavedVariables/../Config.wtf`（按角色） | 经 `C_CVar.SetCVar` 写入，**不是**本插件配置；游戏设置里改过、下次进游戏若开关仍开会再被覆盖 |

---

## 影响范围

### 插件会修改哪些 CVar

| CVar | 值 | 生效时机 | 影响 |
| --- | --- | --- | --- |
| `overrideArchive` | 0 | 进游戏（开关开启时） | 加载未和谐模型/特效，**重启游戏后当前会话生效**；12.2.0 起客户端已移除该 CVar |
| `SpellQueueWindow` | 180 | 进游戏（开关开启时） | 技能预输入队列由默认 400ms 缩短为 180ms |
| `cameraDistanceMaxZoomFactor` | 2.6 | `/ah tune` | 放大视野上限 |
| `lootUnderMouse` | 1 | `/ah tune` | 鼠标指向拾取 |
| `ToggleWindowMode` / `gxMaximize` | 切换 | `/fs` | 窗口化/全屏切换（12.1 已无 `gxWindowed`） |
| `RenderScale` 等画质组 | 见帧数优化/锐利/特效 | 开关开启时 | 见「功能说明」对应小节；关闭时从备份恢复 |

> CVar 经 `C_CVar.SetCVar` 写入后持久化在 `WTF/Config.wtf`（按角色），**不是**本插件自己的配置；在游戏设置里改动对应项，下次进游戏时若开关仍开启会被插件再次覆盖。

### 自动行为的影响与边界

- **自动修理 / 自动卖灰**：仅在 `MERCHANT_SHOW` 触发；卖灰走官方 `C_MerchantFrame.SellAllJunkItems()`，由引擎判定并出售灰色物品；修理优先公会资金。
- **战斗状态图标**：仅监听进/出战斗事件显示贴图动画，**不读取任何战斗数据、不影响战斗行为**，纯表现层。

### 数据与文件

- 插件自身只保存一个**每角色** SavedVariables：`AntiHarmonyDB.lua`，删除即恢复默认。
- 插件只通过 `C_CVar.SetCVar` 写 CVar（持久化到 `WTF/Config.wtf`），**不修改任何游戏数据文件**。
- `Config.wtf` 可能被战网/启动器在更新或退出时重写（含 `overrideArchive`）；插件只能在登录时重放已开启的开关，无法阻止启动器改文件。

### 明确不做的事

- 不读取/不依赖任何 12.1 秘密数据（光环、单位身份、冷却等战斗信息）；
- 不 hook 或改写任何暴雪自带框架（`/qg` 只是主动点击系统按钮）；
- 不涉及图标还原（需自行把未和谐图标放入 `Interface/ICONS/`，插件不提供该类文件）。

---

## 扩展指引

- 新功能：新建 `XXX.lua`，在 TOC 中追加一行，用 `local _, ns = ...` 拿到命名空间。
- 新开关：在 `Core.lua` 的 `ns.defaults.char` 加默认值字段，并在 `ns.TOGGLES` 注册 `{ label, cvar, cvarValue, apply }`——侧效应会自动统一到设置面板、`/ah` 命令与进游戏应用三处。
- 遵守 12.1 安全模型：不要在战斗/大秘境中读取光环、单位身份、冷却等秘密数据；自定义光环展示请迁移到 AuraContainer。

## 12.1 API 现状整理（已核对 12.1.7 / TOC 120107）

### 版本与安全模型背景

12.0「Midnight」起暴雪实施"插件卸除计划"（Addon Disarmament），12.1 继续收紧：

- **Secret Values（秘密值）**：战斗/副本/大秘境/PvP 中，敏感 API 返回"黑盒"值。addon 代码不能比较、算术运算秘密值，否则 Lua 报错。尝试 `format("%.1s", secret)` 这种精度格式化也已于 12.0.1 起禁止。
- **Forbidden Aspects（禁制面）**：帧对象被标记后，addon 无法安装脚本处理器、注册事件、调用输入类 API 等（见 `Enum.ForbiddenAspect`）。
- **Private Script Objects / Forbidden Partition**：脚本对象可拆分"禁区表"，addon 不可达。

### 12.1 核心变化（对普通 UI 插件影响最大的部分）

- **Aura（光环）全面改造**：新增原生对象 `AuraContainer` / `AuraButton`，addon 通过 `AddAuraGroup/AddAuraSlot` 声明过滤规则，由系统负责追踪/排序/布局，addon 只做展示。传统 `SecureAuraHeaderTemplate` 已在正式服移除。
- **UnitAura API 收紧**：`C_UnitAura`、`C_TooltipInfo` 中按索引/slot/instanceID 获取光环的 API，在光环为秘密时 addon 调用会直接 Lua 报错；`UNIT_AURA` 事件在秘密时负载全秘密。按 spellID/名称查询仍可用。
- **Unit 身份保密**：`UnitClass/UnitClassBase/UnitRace/UnitSex/UnitInRaid/UnitIsGroupLeader` 等一批 API，目标身份保密时返回秘密值；`GetGuildInfo` 不再接受复合单位 token；`UnitName` 在 PvP 对局中不再返回秘密值。
- **冷却时长对象**：旧 `C_ActionBar.GetActionCooldownRemaining*`、`C_Spell.GetSpellCooldownRemaining*`、`C_UnitAuras.GetAuraDurationRemaining*` 已移除，统一改用 duration object（`SetCooldownFromDurationObject`、`EvaluateRemainingDuration` 等）。`ActionButton_ApplyCooldown` 不再通过安全委托执行。

### 12.1 新增 / 更名 / 移除（精选）

**新增**
- `Frame:SetOnUpdateMode(mode)`：控制 OnUpdate 触发时机（Disabled / RunWhenVisible / RunWhenVisibleOnce / RunOnce / RunAlways）
- SVG 纹理 + `VectorGraphics` 对象类型（高精度渲染；暂不支持旋转/遮罩/texCoord）
- 径向遮罩：`Texture/StatusBar:SetRadialProgressBar*`
- TOC 新增 `[Bootstrap]` 指令（Load-on-Demand 插件指定启动即加载的文件）
- `C_Roleset` 角色组系统（`ApplyRolesetFilters` 等），帧可挂 `IsRolesetFiltered` / `alwaysBlocked`
- `FrameScriptObject:HasAccessConstraints` / `CanBeAccessedInContext`
- `Frame:ResizeToBoundsRect`（按子对象边界自动调整大小）
- 新 CVar 一批：`tooltipShowAuraSpellIDs`、`nameplateForceShowUnitName`、`worldMapShowCursorCoords` 等（共新增 23 个）

**更名**
- `UIParentLoadAddOn` → `LoadAddOnWithErrorHandling`
- `CanAccessObject` → `FrameScriptObject:CanBeAccessedInContext`
- `C_UnitAuras.AddPrivateAuraAppliedSound` → `AddAuraSound`（并支持 added/applied/removed 阶段）

**移除（Removed，19 项全局 API 中的一部分）**
- `C_BattleNet` 一批好友标签/称号好友 API（旧称号好友系统重构）
- `C_Discord` 一批 Discord 集成 API
- `C_CVar.AreCVarsLoaded`、`C_Browser.CloseFullscreenBrowser`
- `C_CooldownViewer.GetGroupBuffItems`
- `gxWindowed` / `gxWindow`（窗口模式 CVar，改用 `ToggleWindowMode`）
- `CanAcceptQuest` / `CanCompleteQuest`（应改为点击任务框体按钮）

**废弃（Deprecated）**
- `getglobal` / `setglobal`
- `RaidNotice_AddMessage/Clear` → `RaidWarningUtil`/`RaidWarningFrameMixin`
- `C_DyeColor.GetDyeColorForItem*` → 复数版 `GetDyeColorsForItem*`
- `GetSpecialization` / `GetSpecializationInfo`（11.2 起，改用 `C_SpecializationInfo.*`，全局别名仍可作回退）

完整 diff 见 [warcraft.wiki.gg/wiki/Patch_12.1.0/API_changes](https://warcraft.wiki.gg/wiki/Patch_12.1.0/API_changes)，源数据比对：[Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source/compare/12.0.7..12.1.0)、[Ketho/BlizzardInterfaceResources](https://github.com/Ketho/BlizzardInterfaceResources/compare/12.0.7...12.1.0)。

### 本插件用到的 12.1 安全 API

- CVar：`C_CVar.GetCVar / SetCVar`
- 设置面板：`Settings.RegisterCanvasLayoutCategory / RegisterAddOnCategory / OpenToCategory`
- 交互：点击系统任务按钮（不依赖已移除的 `CanAcceptQuest/CanCompleteQuest`）
- 商人：`C_MerchantFrame.SellAllJunkItems / GetNumJunkItems / CanMerchantRepair / RepairAllItems / CanGuildBankRepair / C_Container.GetContainerNumSlots / C_Container.GetContainerItemInfo`（`C_Container.UseContainerItem` 自 12.x 起受限，仅作旧客户端回退）
- 装备等级：`GetAverageItemLevel / C_Item.GetCurrentItemLevel / C_Item.GetItemInfoInstant / C_Item.GetItemQualityColor / C_Item.RequestLoadItemData / GetInventoryItemLink / C_Container.GetContainerItemLink`，事件 `PLAYER_EQUIPMENT_CHANGED / UNIT_INVENTORY_CHANGED / BAG_UPDATE_DELAYED / ITEM_DATA_LOAD_RESULT`
- 径向遮罩：`TextureBase:SetRadialProgressBar*`（12.1 新增，用于耐久光环）
- 专精：`C_SpecializationInfo.GetSpecialization / GetSpecializationInfo`（全局别名自 11.2 起废弃，仍可作回退）
- 帧数优化：画质预设 CVar（`RenderScale`、`graphicsShadowQuality`、`graphicsParticleDensity`、`graphicsSpellDensity`、`graphicsSSAO`、`graphicsComputeEffects`、`graphicsProjectedTextures`、`graphicsViewDistance`）
- 其他：`ReloadUI / InCombatLockdown / GetLocale / GetFramerate / GetInventoryItemDurability / Enum.ItemQuality.Poor`

## 高清图标

[高清图标: https://github.com/AcidWeb/Clean-Icons-Mechagnome-Edition](https://github.com/AcidWeb/Clean-Icons-Mechagnome-Edition)
