# KuroCalc · 库街区养成计算器（macOS）

《鸣潮》库街区「养成计算器」的 macOS 原生桌面版：SwiftUI 编写，不依赖浏览器，打开即用。
选中角色 → 设定目标等级/技能等级 → 立刻算出还需要哪些材料、还差多少。

> 非官方工具，与库洛游戏无关。数据来自 `api.kurobbs.com/aki/calculator/*`，需要填写你自己的库街区登录 token。

## 下载使用

在 [Releases](https://github.com/LeeOSwald368/KuroCalc/releases/latest) 下载 `KuroCalc-macOS.zip`，解压得到 `KuroCalc.app`，拖到「应用程序」或任意位置双击运行即可（**无需安装**）。

- 支持 macOS 15 及以上，Universal 二进制（Apple Silicon / Intel 通用）
- 应用是 ad-hoc 签名的，首次打开如果提示「无法验证开发者」，请**右键 → 打开**（或终端执行 `xattr -dr com.apple.quarantine KuroCalc.app`）

### 首次配置

打开应用后按 `⌘,` 进入「设置」，填入库街区账号的登录信息后点「保存并刷新」：

| 项 | 说明 |
|---|---|
| `token` | 库街区登录 token（请求头 `token`） |
| `userId` | 库街区账号 id |
| `roleId` / `serverId` | 游戏内角色 id / 区服 id（用于读取你已拥有的养成数据） |
| `devcode` `ip` `model` `user-agent` `version` `versioncode` | 设备指纹，沿用你抓包/插件里的那份即可 |

配置保存在 `~/Library/Application Support/KuroCalc/config.json`，不会上传到别处。

> 如果你本机装有 PI-Desktop 的 `local.kuro-checkin` 插件，应用首次启动会自动读取它的 `settings.json` 里的 token 和设备信息，无需手动填。

## 已实现的功能

| 功能 | 说明 |
|---|---|
| **共鸣者养成计算** | 左侧按「已拥有 / 全部」分组并支持搜索；右侧显示该角色当前等级、突破、武器等级、5 个技能等级，设定当前等级 → 目标等级、技能目标等级，可选「同时计算武器」，一键算出所需材料清单（总数 + 缺口标注） |
| **多角色养成清单** | 在角色详情里点「加入清单」（最多 8 个，与官方页面限制一致），一次批量算出合计材料，并按角色拆分明细，可逐条移除或清空 |
| **武器养成计算** | 任意武器 1→90 区间算材料，支持搜索、星级筛选 |
| **声骸养成计算** | 选声骸、品质（5★上限 25 / 4★20 / 3★15 / 2★10）、所属套组、是否已调谐、等级区间，算材料 |
| **计算历史** | 读取账号之前的计算记录，可展开查看上次提交的完整参数（美化后的 JSON） |
| **账号数据刷新** | 工具栏刷新按钮会先让服务端重新拉取游戏内数据（`refreshData`），再刷新静态库和账号状态；启动时、回到前台超过 5 分钟也会自动刷新；侧栏底部显示上次刷新时间 |
| **材料明细** | 每种材料显示图标、名称、总需求数量；已拥有材料自动扣除并标出「缺 N」，够用的标「够」 |
| **本地缓存** | 角色/武器/声骸/套组静态库与账号状态缓存在本地，二次启动秒开，联网后自动更新 |

## 用到的接口

全部 `POST https://api.kurobbs.com`，`application/x-www-form-urlencoded`，成功 `code=200`。

| 接口 | 用途 |
|---|---|
| `/aki/calculator/listRole` | 角色静态库（67 个角色） |
| `/aki/calculator/listWeapon` | 武器静态库（127 把） |
| `/aki/calculator/listPhantom` | 声骸静态库（208+ 个） |
| `/aki/calculator/listFetter` | 声骸套组（39 个） |
| `/aki/calculator/ownedRole/roleInfo` | 账号已拥有的角色 |
| `/aki/calculator/roleCultivateStatus` | 指定角色的当前养成状态（等级/突破/武器/技能/行迹节点） |
| `/aki/calculator/roleCost/history` | 之前的计算历史 |
| `/aki/calculator/refreshData` | 让服务端重新拉取游戏内账号数据 |
| `/aki/calculator/batchRoleCost` | 算共鸣者养成材料（支持一次提交多个角色） |
| `/aki/calculator/batchWeaponCost` | 算武器养成材料 |
| `/aki/calculator/batchPhantomCost` | 算声骸养成材料 |

关键点：请求头里的 `source` 必须与 token payload 里的 `source` 一致；payload 没有该字段时用 `h5`，否则接口一律返回 `220 登录已过期`。

材料计算的请求体是 `content=<JSON 数组>` 加上 `userId`、`serverId`、`roleId`，可附 `save=true` 写入历史。

## 从源码构建

需要 macOS 15+、Xcode 26+（Swift 6）。

```bash
./build.sh
# 产物:
#   dist/KuroCalc.app      —— 双击运行
#   dist/KuroCalc-macOS.zip —— 发布用压缩包
```

构建脚本会编译 Universal（arm64 + x86_64）二进制、组装 `.app`、ad-hoc 签名并打 zip。

### 自检

```bash
./dist/KuroCalc.app/Contents/MacOS/KuroCalc --selftest
```

会走一遍全部接口并打印结果（角色库、已拥有角色、养成状态、单角色计算、多角色批量、武器、声骸、历史、刷新），最后输出 `SELFTEST OK`。

## 项目结构

```
Sources/KuroCalc/
  KuroCalcApp.swift          @main 入口、--selftest 入口、窗口
  Models.swift               数据模型（Role / Weapon / Phantom / Fetter / RoleStatus / CostResult / PlanEntry …）
  KuroAPI.swift              KuroClient：请求头、表单编码、11 个接口封装
  AppModel.swift             @Observable 全局状态：缓存、账号数据、清单、计算方法、自动刷新
  ContentView.swift          NavigationSplitView + 工具栏 + 4 个 sheet
  RoleSidebar.swift          角色列表（已拥有分组 + 搜索）
  RoleDetailView.swift       当前状态 / 目标设置 / 单角色计算 / 加入清单
  PlanSheet.swift            多角色养成清单：合计 + 按角色拆分
  WeaponCalculatorSheet.swift
  EchoCalculatorSheet.swift
  HistorySheet.swift
  MaterialListView.swift     材料清单（总数 + 缺口）
  RemoteIcon.swift           远端图标 + 失败兜底
  SettingsView.swift         token / 设备信息设置
  SelfTest.swift             端到端自检
```

## 数据存放

- 配置：`~/Library/Application Support/KuroCalc/config.json`
- 缓存：`~/Library/Application Support/KuroCalc/cache.json`

## 说明

- 静态数据（角色/武器/声骸）由接口实时返回，应用不做本地硬编码；游戏更新后无需改代码。
- 目前没有开发者证书，所以未做 Apple 公证（notarization），首次打开需要右键 → 打开。
