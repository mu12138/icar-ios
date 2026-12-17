# 交接：岁岁长安 · iOS 原生版（2026-12-15）

> 文档版本：2026-12-17（对应 App **1.30 / 53**）
> 新会话先读这篇，再读同目录 `AGENTS.md`。读完就能干活，不用问上下文。

---

## 1. 一句话

iOS 客户端是个**原生外壳**：界面用安卓那套网页（`iCar/WebUI`，WKWebView 加载本机 HTTP 服务，
端口 17822 优先），Swift 负责数据与系统能力（`NativeBridge` 桥 + 小组件 + 快捷指令）。
两端 UI 同源，但 **iOS 的网页是独立分支**，安卓改动靠手动挑过来（对照安卓正式版 7.9.39 / 406）。

## 2. 当前状态

| 项 | 值 |
|---|---|
| 版本 | **1.30 (53)**（`project.yml` 四个字段一起改，`release-ios.sh` 会自动改；CarWidget 也各有一份） |
| 最低系统 | **iOS 16.0**（`deploymentTarget.iOS`；所有后续版本都不许上调，出包后核 Info.plist） |
| 仓库 | `https://github.com/mu12138/icar-ios`（main，**必须公开**，见 §7） |
| 出包落点 | `/1000/AI/icar-mod/分享/`、夸克「iOS 测试版」（ipa）；zip 流程见 §5 |
| 更新/公告源 | 仓库 `update/version.json`（iOS 专用，与安卓 `icar-update` 隔离） |
| 线上推送 | `code=36 / version=1.13`，note=「增加桌面小组件，增加Siri控车」；notice=防倒卖公告（跳作者抖音） |
| 安装方式 | Sideloadly + 免费 Apple ID（7 天重签）；企业签不稳，别用 |

### 本阶段版本线（2026-12-11 → 12-15）

- **v1.6 (29)**：最低系统 17.0 → 16.0。原生侧无 iOS 17 专属 API，WebUI 无 iOS 16 不支持的 CSS/JS。
- **v1.7 (30)**：安卓 7.9.39 数据口径同步 —— 删「数据来源（三档）/ 数据校验」、油量 `fuelLocal` 优先且默认显示升数、
  续航只读 `remainedOilMile`、本次里程/油耗车端优先且 25.5 假值 → `--`、空调 `acOn` 三档判定
  （air.status → airStatus → 风量>0）、定位换 `/app2/api/car/location`（GCJ02）、亮屏 45 秒对车况。
- **v1.8 (31)**：柔和主题（9 套莫兰迪色，`SOFT_TONES` + `body.soft`）、多车切换（点车名 `car-pop`，
  carId/车型/vin 一起换，控车码按车存）、车辆名称自定义（`icar.carName`，只影响本机显示）。
- **v1.9 (32)**：CarWidget 小组件（App Group 共享快照）+ App Intents 快捷指令（10 个 intent + Siri 短语）。
- **v1.10 (33)**：小组件外观照安卓 `widget_car.xml` 重做：左油量+%胶囊+续航+进度条+锁/时间，右车模（按车型车漆取预渲染图），
  底部四图标按钮，深色毛玻璃圆角 22，只留中号 4×2。
- **v1.11 (34)**：恢复「快捷控车」小组件；无 App Group 时按钮走 `carremote://` 深链打开 App 执行；可用性改 `containerURL` 判断。
- **v1.12 (35)**：小组件按钮 iOS 17+ 一律 `Button(intent:)` 直接执行（不跳 App）；iOS 16 只显示图标；
  无快照也按安卓布局显示默认车模 + `--`；CI 打包前 ad-hoc codesign 带 entitlements；App 回前台自动写快照。
- **v1.13 (36)**：小组件 TimelineProvider 自己拉车况（快照超 2 分钟用 App Group 登录态调 `/app2/api/car/data`，
  同官方 `CarService.refresh`，失败用缓存）；组件内操作反馈条 45 秒（**不发系统通知**）；背景液态玻璃（四色光晕 + 玻璃反光 + 亮边）。
- **v1.14 (37)**：360 照片大图点开只有一个问号 —— `absUrl` 处理协议相对 `//host` → 补 `https:`（原被拼成
  `incallapi//host` 404）；lightbox 先直连原图再回退 `__img` 代理；空地址提示；代理超时 20→60 秒；失败提示带地址前缀。
- **v1.15 (38)**：小组件车模换成 App 内同款 3D 车模渲染图（13 车型 × 6 车漆，`scripts/gen-widget-cars.js`
  可重新生成）；网页换车漆/车模后立即写 App Group 快照刷新小组件；小组件背景去掉深蓝底和四色光晕，
  改成透明液态玻璃（中性白高光 + 细亮边，iOS 17+ 走 `containerBackground` 交给系统）。
- **v1.16 (39)**：修真机「换车漆/车模小组件不跟着变」—— 车模/车漆拆成 App Group 独立 key
  `icar.widgetModel/icar.widgetPaint`（小组件自拉车况不会覆盖），组件渲染优先读独立 key；车况快照
  显示内容变了才 reload，车模/车漆变化立即刷新；App 回前台兜底同步。小组件背景 iOS 17+ 改
  `.containerBackground(.clear, for: .widget)`（不自绘渐变）；iOS 26/27 系统玻璃容器仍无法透出壁纸。
- **v1.17 (40)**：车模/车漆在 `TimelineProvider` 里解析后写进 `CarStatusEntry.model/paint`，视图渲染阶段
  不再读 App Group；App Group 写入后先 `synchronize()` 再 reload；小组件车模资源补齐 78 张 PNG 并优先 PNG
  （WebP 仅兜底），生成脚本改为输出 PNG。`update/version.json` 已按用户要求推 code=37 / 1.14 更新条。
- **v1.18 (41)**：新增桥方法 `Native.widgetLook(model, paint)`，网页 `choosePaint/chooseModel` 直接调它、
  原生立刻写独立 key + 同步快照 + reload（不依赖 kv/full 车况刷新）；`chooseModel` 通知后延迟 250ms 再
  reload。背景：`.containerBackground(.clear)` 真机落回纯白，改回自绘中性深灰蓝玻璃
  （白色高光 + 细亮边，无四色光晕）。**新增「小组件透明背景」（假透明实验）**：设置 → 外观与首页 →
  小组件透明背景，选空白桌面截图拖框裁成 2.14:1 → `Native.setWidgetBg(dataUrl)` 存 App Group
  `widget-bg.jpg` → `CarStatusEntry.bgData` → `containerBackground` 里 `WidgetBackdrop` 铺图；
  `Native.clearWidgetBg()` 清除。WebHashes 已回写。
- **v1.19 (42)**：修 `Native.widgetLook` 传旧值 —— `Native.kvSet` 是异步消息，紧接着 `Native.kvGet`
  可能读回旧值；`choosePaint` 改传 `p.k`，`chooseModel` 传所选 key（auto 用 seriesCode 现算），
  `notifyWidgetLook(model, paint)` 参数显式传。WebHashes 已回写。
- **v1.20 (43)**：小组件长按编辑可手动选车模/车漆 —— iOS 17+ 用 `AppIntentConfiguration` +
  `CarWidgetConfigIntent`（车型 `WidgetCarModelChoice` / 车漆 `WidgetCarPaintChoice`，含「跟随 App」），
  `CarStatusIntentProvider`（`AppIntentTimelineProvider`）解析；kind 仍叫 `CarStatusWidget`，
  iOS 16 走原 `StaticConfiguration` 的 `CarStatusWidget`；`CarWidgetBundle` 用
  `WidgetBundleBuilder.buildBlock` 按 `#available(iOS 17)` 条件注册。小组件二次确认：
  App 的 `icar.confirm` 开关镜像到 App Group（`CarGroup.setConfirmEnabled/confirmEnabled`），
  iOS 17+ 按钮改 `WidgetCommandIntent`，开启时写 `CarGroup.setPendingConfirm` + reload，组件盖
  `WidgetConfirmOverlay`（确认 `WidgetConfirmIntent` / 取消 `WidgetCancelIntent`，90 秒过期）；
  `Native.widgetConfirm(on)` 在切换和页面加载时主动同步；`bindApp()` 页面加载也主动
  `notifyWidgetLook(currentModelKey(), paintKey())`。WebHashes 已回写。
- **v1.21 (44)**：**回滚 v1.20 的 AppIntentConfiguration / 条件 WidgetBundle**（真机桌面小组件变成
  灰色 placeholder，什么都没有）→ 恢复 `CarWidgetBundle` 直接 `CarStatusWidget(); CarQuickWidget()`
  的 StaticConfiguration；删掉 ConfigIntent / 枚举 / IntentProvider / Configurable Widget。
  手动外观改到 App：更多 → 车辆设置 → 小组件外观（`#wlook-sheet`，13 车型 × 6 车漆 + 跟随 App）；
  `Native.widgetLook(model, paint, manual)` 带 third param；`CarGroup.widgetManualEnabled/setWidgetManual`
  （App Group `icar.widgetManualOn`）；手动模式下 `syncWidget/syncWidgetAppearance` 跳过自动外观覆盖。
  二次确认 UI 保留。
- **v1.22 (45)**：车型缩略图改内嵌 base64（`MODEL_THUMBS`，13 张 ~104KB 进 app.js，去掉 `loading="lazy"`，
  修「小组件外观」+「车辆外观」缩略图问号）；`Native.widgetLook(model, paint, manual, cb)` 带回调
  （ok / no-app-group），界面底部显示「已写入」或「当前签名没有 App Group」；新增同步桥
  `Native.widgetGroup()`；`applyWidgetAppearance` 在 CarGroup 不可用时也写 bridge.log
  「小组件外观 xxx 写入失败：App Group 不可用」。
- **v1.23 (46)**：对照官方长安控车 1.11.8（`work/ios-unpack-changan-1.11.8/`、
  `docs/长安控车-小组件实现分析.md`）——官方组件车图是 Assets.car 里固定侧视图（`CarModelStyle`：
  yidong/yidong_white/yidong3/cs75_20/cs75_black/cs75plus/univ/univ_k + car_top_*），不跟 App 3D 车模/车漆，
  按钮无二次确认；官方共享是 UserDefaults + App Group 容器 `.bin` 文件双份，小组件读文件。
  我们照做文件优先：`CarGroup` 新增 `widget-look.json`（model/paint/manual/confirm）、`widget-snapshot.json`、
  `widget-pending.json`、`widget-action.json`，读文件优先、UserDefaults 兜底。新增 `widget-seen.json`
  读取回执（CarStatusProvider snapshot/timeline 里 `CarGroup.recordWidgetSeen`），`Native.widgetDiag()`，
  外观面板显示「小组件上次读取 xxx（HH:mm）」。
- **v1.24 (47)**：删掉自选车模车漆方案（`wlook` 车漆行、`Native.widgetLook`、`widget-look.json` 手动模式、
  `widgetAppearance/setWidgetAppearance`、13×6 组合图与 WebP），`CarWidget/car` 只留 13 张 `<model>.png`，
  `scripts/gen-widget-cars.js` 每车型只生成一张固定白漆侧图。改为「每车型一张固定侧图 + 车系自动/手动样式」：
  `CarGroup.Settings`（carModelStyle/modelAuto/widgetConfirm）存 `suisui.settings` +
  `suisui.settings.bin` 双份，读文件优先；`modelStyle(snapshot:)` 自动按快照 `modelKey` 选图；
  `setModelStyle/currentModelStyleSetting`；App「车辆设置 → 小组件车模」单选（自动 + 13 车型），
  `Native.widgetStyleGet/widgetStyleSet/widgetModel`；快照/待确认/反馈/回执改 `suisui.statusSnapshot(.bin)`、
  `suisui.widgetPending(.bin)`、`suisui.lastAction(.bin)`、`suisui.widgetSeen.bin`。
- **v1.25 (48)**：删掉「小组件车模」设置入口/面板与 `widgetStyleGet/widgetStyleSet/widgetGroup/widgetDiag`
  桥；小组件车模完全自动跟 App：`Settings` 只留 `carModelStyle`（当前车系 key，App 自动写）+
  `widgetConfirm`，`NativeBridge.syncWidget/updateSnapshotModel` 写 `suisui.settings(.bin)` + 快照 modelKey；
  `CarGroup.modelStyle(snapshot:)` 读设置/快照。车图从 `CarWidget/car/*.png` 改为
  `CarWidget/Assets.xcassets/<model>.imageset`（编译进 Assets.car），widget 用 `UIImage(named:)`；
  `gen-widget-cars.js` 输出 imageset。App Group 不可用时 toast 一次提示。
- **v1.26 (49)**：车系再兜底——`CarGroup.setCarModelStyle` 同时写纯文本 `suisui.carModel`；
  `modelStyle` 读取顺序 `suisui.carModel` → `Settings.carModelStyle` → 快照 `modelKey` → c211。
  车模区右下角加临时诊断角标 `\(entry.model) · v\(版本)`（小字半透明），用于真机定位。
- **v1.27 (50)**：角标扩展 `<model> v<版本> g0/1 p<车系> s<车系>`（`CarGroup.widgetDebugTag()`：
  App Group 可用性、suisui.carModel 纯文本值、快照 modelKey）；`NativeBridge.updateSnapshotModel/syncWidget`
  在车系变化时 toast「已同步小组件车系 C236」；`toastJS` 统一入口。
- **v1.28 (51)**：v1.27 真机角标显示 `c211 v1.27 g0 p- s-` —— **扩展进程 App Group 不可用**（签名没带），
  车况是扩展自己用 Keychain token 拉接口得到的。车系改走 Keychain 跨进程：
  `CarGroup.setCarModelStyle` 写 `Store.set(style, for: "widgetCarModel")`；`modelStyle` 优先
  `Store.get("widgetCarModel")`；`confirmEnabled`/待确认/反馈也加 Keychain 通道；
  `NativeBridge.syncWidget/updateSnapshotModel` 无 App Group 也先写 Keychain；
  `CarIntentEngine` 快照 modelKey 用 `CarGroup.modelStyle`；角标加 `k<车系>`。
- **v1.29 (52)**：恢复车漆同步（无设置界面，自动跟 App）：Keychain `widgetCarPaint` + `Settings.carPaint`；
  `CarGroup.paintKeys/resolvePaint/carPaint/setCarPaint`；`NativeBridge` 新增 `widgetPaint` 桥与
  `syncWidget/syncWidgetAppearanceFromStore` 写车漆并 toast；网页 `choosePaint`/页面加载调
  `Native.widgetPaint`；`gen-widget-cars.js` 恢复 13×6 生成并把 78 组合 + 13 `<model>` 兜底写进
  `CarWidget/Assets.xcassets`（91 imageset）；widget `carImage(model,paint)` 取 `<model>_<paint>`；
  角标 `k<车型>_<车漆>`。真机确认 v1.28 车模 Keychain 通道生效（角标 kc281_p）。
- **v1.30 (53)**：删掉小组件诊断角标（`debugTag`/`widgetDebugTag`）；新增「小组件按钮二次确认」独立开关
  （`icar.widgetConfirm` → Keychain `widgetConfirm`，`NativeBridge` kvSet/foreground 与 JS toggle/boot 同步；
  App「操作二次确认」`icar.confirm` 只管 App 内）；小组件背景三选一 `gray/color/white`
  （Keychain `widgetBackdrop` + Settings.backdrop，`Native.widgetBackdrop/Get`；`WidgetBackdrop/style`
  + `WidgetColorBackdrop` 旧四色光晕 + `WidgetWhiteBackdrop` + 白色深色文字调色板；车况/快捷都生效）；
  透明截图 UI（`bindWidgetBg`/wbg sheet）删除。

## 3. 目录

```
/1000/AI/icar-mod/ios-native          ← fnOS：我的文件/AI/icar-mod/ios-native
├─ iCar/
│  ├─ WebUI/            网页界面（index.html / css/app.css / js/app.js / bg / img / xm / textures / 3D 缩略图）
│  ├─ CarWeb/3D/        3D 车模 glb（25M，本机服务按 /3D/xxx.glb 取）
│  ├─ Shared/            App 与小组件共用：CarGroup.swift（App Group 快照/反馈/车型车漆）、
│  │                     CarIntentEngine.swift（执行指令/拉车况）、CarIntents.swift（App Intents + Siri 短语）、
│  │                     CarURL.swift（carremote:// 构造）
│  ├─ NativeBridge.swift JS 桥（同步 prompt / 异步 messageHandler；车况/空调/照片/轨迹/地图/更新检查）
│  ├─ WebUIView.swift    WKWebView 容器：加载/重试/崩溃恢复/安全区/键盘
│  ├─ CarWebServer.swift 本机 HTTP 服务：端口 17822 优先；`__bg.jpg`、`__img?u=` 图片代理（URLSession+NSCache，超时 60s）
│  ├─ ChangAnAPI.swift   登录/车况/下发指令/轮询（RSA-OAEP）/token 刷新/多车列表与切换
│  ├─ API+Features.swift 轨迹/记录/定位/360 照片/开放平台空调（openExec 带温度）
│  ├─ CarURLHandler.swift carremote:// 深链 → App 进程执行指令并 toast（App target 专用）
│  ├─ Keychain.swift     Store：Keychain + App Group 可用时镜像给小组件（token/carId/pinCode…）
│  ├─ Hardening.swift    调试器·越狱探测 + 网页资源 SHA-256 自检
│  ├─ WebHashes.swift    构建时由 scripts/gen-web-hashes.py 生成，别手改
│  ├─ DebugLog.swift     日志落 Documents/bridge.log（`DebugLog.shared.add(...)`）
│  └─ iCar.entitlements  App Group：group.cn.icar.native
├─ CarWidget/
│  ├─ CarWidget.swift    CarStatusWidget（安卓同款车况）+ CarQuickWidget（快捷控车）+ 液态玻璃 WidgetBg + 反馈条
│  ├─ CarWidget.entitlements
│  └─ car/               安卓 widget/car 预渲染车模图（100 张，13 车型 × 车漆 webp + 车型 png，2.9M）
├─ scripts/              gen-web-hashes.py、check-web.js（无头自检，假 Native 桥 + 无头 chromium）、
│                        gen-widget-cars.js（从 App 3D 车模渲染小组件车模图）
├─ update/version.json   iOS 更新/公告源
├─ .github/workflows/build.yml  CI：runs-on macos-15-intel，xcodegen，编译，ad-hoc codesign 带 entitlements，打 ipa
├─ release-ios.sh   publish-ios.sh   push-update.sh   push-notice.sh
├─ project.yml   AGENTS.md   HANDOFF.md（本文）   README.md（更新记录）
```

## 4. 架构要点

- **桥两条通道**：同步（`state/kvGet/version/pinCode/accepted…`）走 `prompt("icar:{…}")` 当场返回；
  异步（`status/exec/trips/photos/air…`）走 `messageHandlers.icar` + `window.__cb(id, ok, msg)` 回调。
- **数据口径**（与安卓 7.9.39 一致）：`fuelLocal = fuelLeftover/油箱`，没有才用 `remainingFuel`；默认显示升数，
  点油量卡切 %；续航只读 `remainedOilMile`；本次里程/油耗车端字段优先，25.5 是除零假值 → 退回行程记录或 `--`。
- **空调**只走开放平台：`Native.air(temp)` → `openExec("openAir", temperature:)`，`mapArgsJson` 为
  `{"temperature":"24"}`；关闭传 `{}`。温度存网页 `icar.acTemp`（18–32）。开关判定 `air.status` →
  `airStatus` → 风量 >0 三档兜底。
- **主题**：`applyTheme()` 读 `icar.themeMode`：`custom` / `neu`（新拟态，三档强度）/ `soft`（柔和，9 套色
  `SOFT_TONES`，写 `--sb-*` 变量，`body.soft` 皮肤；切回 custom 还原 `--bg: #08090D`）。
  当前柔和主题只做了配色与皮肤，安卓的霓虹主题没搬。
- **多车 / 车名**：`CarURL` 无关；点 `#car-name` → `api.cars()` → `car-pop` 列表 → `api.switchCar(id)` 后整页 reload；
  `ChangAnAPI.refreshCars/cachedCars/switchCar`，控车码按车存 `pinCode.<carId>`。
  自定义车名存 `icar.carName`（网页 store + Native kv），只改本机显示，不改服务器。
- **照片**：列表 `/appserver/api/file/getMediaFilesByUserIdAndCarId`；网格缩略图走本机 `__img?u=` 代理；
  点开大图先直连 `data-full` 原图（官方 App 做法），失败再走代理；`absUrl` 处理 `//host`、反斜杠、无协议主机、空地址。
  代理参考 `Referer: https://m.iov.changan.com.cn/`，被 401/403/404 拒绝时自动去 Referer 重试。
- **安全区**：`didFinish` 把 `--sat/--sab` 写进页面。
- **加固**：网页 5 个关键文件 SHA-256 对不上 → 界面照常，控车指令返回「执行失败，请稍后重试」。
  改 WebUI 任何哈希文件后必须 `python3 scripts/gen-web-hashes.py` 并提交回写。

### 4.1 桌面小组件（CarWidget，岁岁长安设置字段）

- 两个 widget：`CarStatusWidget`（4×2，安卓同款布局，含车模）、`CarQuickWidget`（2×2 / 4×2，四按钮）。
- **外观**：v1.18 起 iOS 17+ 和 iOS 16 都用 `WidgetBackdrop`：有用户裁好的壁纸块
  （App Group `widget-bg.jpg`，存在 `CarStatusEntry.bgData`）就铺壁纸图（假透明），否则用中性玻璃
  `WidgetGlassBackdrop`（深灰蓝玻璃底 + 白色高光 + 细亮边，无彩色光晕）。iOS 17+ 走
  `containerBackground(for: .widget) { WidgetBackdrop(bgData:) }`，iOS 16 走 `.padding(14).background(...)`。
  **`.containerBackground(.clear)` 真机落回纯白**（系统不给透壁纸），iOS 26/27 桌面小组件还会被系统套
  自己的液态玻璃容器（公开 API 拿不掉；若容器背景被系统替换，截图背景也会被换掉）。
- **透明背景（假透明）**：设置 → 外观与首页 → 小组件透明背景 → 选空白桌面截图 → 拖 2.14:1 虚框到
  4×2 小组件位置 → 保存（`Native.setWidgetBg(dataUrl)` → `CarGroup.saveWidgetBackground` 写 App Group
  `widget-bg.jpg` 并 reload）；清除用 `Native.clearWidgetBg()`。裁切在网页 canvas 里做
  （`bindWidgetBg`/`wbgLayoutCrop`，app.js）；Android/无 Native 环境点了会提示不支持。
- **车模**：appex 资源目录 `CarWidget/Assets.xcassets/<model>.imageset`（13 个车型各一张固定白漆侧图，
  `scripts/gen-widget-cars.js` 可重生成），小组件用 `UIImage(named: model)` 取图。**自动跟随 App 当前车系/车模，
  没有小组件专属设置**：
  - `CarGroup.Settings`（`carModelStyle` 当前车系 key、`widgetConfirm`）存 UserDefaults `suisui.settings` +
    容器文件 `suisui.settings.bin` 双写，读文件优先（`loadSettings/saveSettings`）。
  - App 每次 status 组装（`syncWidget`）或换车模（`Native.widgetModel` → `updateSnapshotModel`）都调
    `CarGroup.setCarModelStyle(m)` 写共享设置，并更新快照 `modelKey`。
  - 小组件 `CarGroup.modelStyle(snapshot:)` 先读设置里的车系 key，无效则退回快照 `modelKey`，最后 `c211`。
  - App Group 不可用时 `NativeBridge.warnWidgetGroupOnce()` 在网页 toast 一次「小组件共享不可用：当前签名没有 App Group」。
- **数据**：App Group `group.cn.icar.native` 存 `CarGroup.Snapshot`（`suisui.statusSnapshot` / `.bin`，JSON）、
  `CarGroup.commands`、车名、操作反馈；App 每次 status 组装（`NativeBridge.syncWidget`）写快照；
  `CarGroup.save` 只在显示内容真的变了时才 reload（网页亮屏每 45 秒拉一次车况，无变化不刷新）。
  小组件 `TimelineProvider` 自己拉：快照超 2 分钟或没有快照时，用 `CarIntentEngine.refreshSnapshotQuiet()`
  调 `/app2/api/car/data`（`saveQuiet` 只写不 reload，避免循环），15 分钟兜底；失败用缓存。
  待确认/动作反馈文件：`suisui.widgetPending(.bin)`、`suisui.lastAction(.bin)`。
- **App 回前台**：`NativeBridge.syncWidgetAppearanceFromStore()` 同步二次确认开关与当前车系 key。
- **按钮**：iOS 17+ `Button(intent: WidgetCommandIntent(command:))` 执行（`openAppWhenRun=false`）。
  开着「操作二次确认」时先在 App Group 记待确认指令并 reload，`WidgetConfirmOverlay` 盖一层
  「确认 XXX？[取消][确认]」（`WidgetCancelIntent` / `WidgetConfirmIntent`，90 秒过期）；关掉就直接
  `CarIntentEngine` 下发。iOS 16 系统不支持小组件交互按钮，只显示图标。四格指令 =
  `CarGroup.defaultCommands`：解锁/锁车/空调/启动（默认 `UnLockDoor/LockDoor/openAir/OpenEngine`）。
- **反馈**：不弹系统通知（官方小组件也不发；只有主 App 有 `UNUserNotificationCenter`）。执行成功/失败写入
  `CarGroup.recordAction` → 小组件顶部显示「已下发：解锁」45 秒（`CarStatusEntry.action` + 两张 timeline entry）。
- **签名 / App Group 限制**：`CarGroup.available` 用
  `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)` 判断（`UserDefaults(suiteName:)` 没权限也不是 nil）。
  免费 Apple ID 拿不到 App Group → App 与快捷指令照样可用，小组件显示占位（`--` + 默认车模 + 提示），
  按钮点下去会报没登录。完全生效需付费开发者账号启用 App Group，或 TrollStore 这类放开 entitlements 的环境。
  CI 构建是 `CODE_SIGNING_ALLOWED=NO`，打包前用 `codesign --force --sign - --entitlements ...` 给
  `CarWidget.appex` 和 `iCar.app` ad-hoc 签名，把 App Group 带进 ipa（`build.yml` 里有）。
- **状态同步给小组件**：`Store.set` 在 Keychain 成功且 App Group 可用时把 `store.<key>` 镜像进 App Group，
  `Store.get` 先读 Keychain 再读镜像（小组件进程读不到 App 默认组 Keychain）。`iCarApp.onOpenURL` → `CarURL.handle`
  处理 `carremote://open` / `carremote://cmd?c=<cmd>&t=<temp>`（深链按钮 v1.12 已撤，仅保留 URL scheme 与 open）；
  `CarURLHandler` 在 App 进程里执行并 `toastJS`。
- **快捷指令（App Intents）**：`ControlCarIntent`（14 指令可选）、`LockCarIntent`、`UnlockCarIntent`、
  `OneKeyLockIntent`、`OpenACIntent`（带温度）、`CloseACIntent`、`FindCarIntent`、`FlashLightsIntent`、
  `RefreshStatusIntent`、`CarStatusIntent`（返回文字）、`CarShortcuts: AppShortcutsProvider`（Siri 短语）。
  共享文件 `iCar/Shared/CarIntents.swift` 同时编译进 App 与 CarWidget target。

## 5. 发布（顺序别换）

> iOS 更新提示（`push-update.sh`）的下载链接**默认固定** `https://pan.quark.cn/s/99af162ad542`；
> 除非用户明确说换链接，否则不换。脚本第 3 个参数可省略（直接传更新说明），或传非 URL 说明。
> 1.30 起下载页仍是该网盘（ipa 只放 GitHub Release，网盘如未同步更新，用户可能仍拿到旧包）。

```bash
cd /1000/AI/icar-mod/ios-native
./release-ios.sh 2.6           # 1) 出包：升版本四字段 → commit&push → 等 Actions → 下载 ipa 到 分享/ 与夸克「iOS 测试版」
# 2) 压 zip 并传到夸克「我的分享/iOS控车（先下载后解压）」
./push-update.sh 2.6 38 https://pan.quark.cn/s/99af162ad542 "更新说明一句话"
# 3) 校验 raw + jsDelivr
```

- 出包是 `release-ios.sh <版本>`，它会自动改 `project.yml` 里 iCar 与 CarWidget 两个 target 的
  `MARKETING_VERSION`/`CURRENT_PROJECT_VERSION`/`CFBundleShortVersionString`/`CFBundleVersion`（四字段），commit、push、
  等 CI（按 commit sha 找 run）、下载 ipa、存 `分享/` 与夸克、发 GitHub Release。
- `publish-ios.sh <版本>` 是「出包+压缩+上传+推送+校验」一条龙，但它会**重新出包并把 build +1**；已出好包时别用。
- 只发公告：`./push-notice.sh "文字" [链接] [按钮文字]`（与更新条独立，可同时存在；按文字去重）。
- 夸克上传：iOS 出包后自动传「iOS 测试版」已授权；zip 流程只在照 §5 手工做时动。
- **CI 环境**：`build.yml` 用 `runs-on: macos-15-intel`。macos-15（arm64）在 2026-12-15 多次排队拿不到 runner；
  macos-14 会报 `configuration 'macos-14-arm64-us-default' is not supported`。如果 run 失败先看日志：
  「was not acquired by Runner」是队列问题，`gh run rerun <id> --failed` 或重推。
- **push 网络**：HTTPS 常 GnuTLS/连不上；用 `git -c http.version=HTTP/1.1 push` 并多试几次。
  脚本里 `release-ios.sh` 重试 3 次可能不够，失败后手工推或再跑 `./release-ios.sh`（没参数用当前版本重编）。

## 6. 已知限制 / 待办

1. **桌面小组件与共享登录态**：要付费账号的 App Group（`group.cn.icar.native`）+ ad-hoc entitlements 被重签保留；
   免费 Apple ID 下小组件只能占位（iOS 16 还不能点按钮）。官方做法已对照：App Group 快照 +
   `CarService.refresh` 自己拉 + AppIntent 直接执行。
2. **近场取车机行车记录仪**：官方 App 的包协议未知，需要抓包或官方资料；iOS 本地网络权限免费可用，自动连热点要付费能力。
3. **与安卓的差距**（基准安卓正式版 7.9.39 / 406；**天气主题不做**，用户 2026-12-11 明确；iOS 快捷指令已做 = App Intents）：
   霓虹主题、行车记录仪、车模透明、多车设置按车隔离（目前只切车 carId/车型/vin/控车码）、卡片点按切换、快捷指令排序、360 照片删除/隐藏（目前长按隐藏是本机）等，按用户点名「挑功能」搬。
4. **状态栏颜色**：新拟态 / 柔和浅底时 iOS 状态栏文字色暂未跟随（桥里没有对应方法，需要时再加）。
5. **小组件透明**：v1.16/1.17 的 `.containerBackground(.clear)` 在真机落回系统白底（纯白），不是透明；
   桌面小组件公开 API 没法透出壁纸（扩展读不到壁纸，系统容器强制背景；iOS 26/27 还会系统套液态玻璃
   容器，参考 GitHub Rabetv/ios-transparent-widget 的结论 —— 完全透出只能私有 API
   `CHSWidgetDescriptor.setTransparent`，不稳）。v1.18 改回自绘中性玻璃 + 加「假透明」截图方案
   （设置 → 外观与首页 → 小组件透明背景）；若系统替换容器背景，假透明图也会被换掉。
6. **360 照片打不开**：v1.14 修了协议相对 URL 归一 + 先直连再代理；若真机仍失败，提示条会带地址前缀，
   `bridge.log` 里有「照片代理失败/拒绝」，让用户发那行。安卓 7.9.39 网页仍是直连 `it.url`，若安卓同样现象另修。

## 7. 踩过的坑（别再踩）

- **`icar-ios` 必须公开**：App 匿名拉 `raw.githubusercontent.com/.../update/version.json`，仓库私有 → 404 →
  更新条和公告静默失效。仓库里没有密钥/证书。
- **`note` 与 `notice` 别写同一句**：会同时弹两条一样的（更新条 + 公告条）。
- **所有后续版本都必须兼容 iOS 16.0**（2026-12-11 用户定规）：`deploymentTarget.iOS` 不许上调；出包后核
  `Payload/iCar.app/Info.plist` 与 CarWidget 的 `MinimumOSVersion` 都是 16.0。
  引用 iOS 17+ API（`viewIsAppearing`、`registerForTraitChanges`、`isInspectable`、`onChange(of:_:)` 双参数版、
  `@Observable`、`ContentUnavailableView`、`Button(intent:)`、`containerBackground` 等）必须包 `if #available(iOS 17, *)`。
  **iOS 16 的小组件不能点按**（系统能力）：`Button(intent:)` 只在 iOS 17+ 生效。
- 改完 `iCar/WebUI` 里任何文件，**必须** `python3 scripts/gen-web-hashes.py`；否则 App 判资源被改 → 控车失败。
  `bg/` 图片不在哈希表里。
- **WKWebView 里网页内容不受 `NSAllowsArbitraryLoads` 约束**，要单独开 `NSAllowsArbitraryLoadsInWebContent`；
  360 图像从 v1.14 起先直连 `https` 原图再回退 `__img` 代理（ATS 放 http，但官方 App 无 ATS 例外 → 直连 https）。
- `DebugLog` 单例：`DebugLog.shared.add(...)`。
- POST 不带多余 body：安卓这些接口是空 body，多余 body 会 500。
- 地图 URL 中文必须百分号转义，否则 `URL(string:)` 为 nil。
- `LSApplicationQueriesSchemes` 不加，`canOpenURL` 永远 false；但 `CFBundleURLTypes` 已加 `carremote`（深链）。
- 端口随机会导致页面 localStorage 失效 → 固定 17822，占用回退。
- **CI**：`macos-15`/`macos-15-intel` 队列与 runner 错误见 §5；`CODE_SIGNING_ALLOWED=NO` 下 entitlement 不会自动进 ipa，
  要靠 `build.yml` 里的 ad-hoc `codesign --force --sign - --entitlements`（先 appex 后 app）。
- **改车模/车漆/3D 渲染参数后**要重跑 `node scripts/gen-widget-cars.js`（默认覆盖 `CarWidget/car/`），
  小组件车模图是离线渲染的静态图，不会跟着 GLB 自动变；脚本自带裁剪与 `*.png` 白漆兜底。
- **小组件车模/车漆别只存在 `CarGroup.Snapshot` 里**：组件自己的 `refreshSnapshotQuiet` 会用
  快照里旧的 `prev.modelKey/paintKey` 重写整份快照，容易把刚换的车漆/车模盖回去；v1.16 起用独立
  App Group key `icar.widgetModel/icar.widgetPaint`，组件渲染优先读它。
- **SwiftUI 小组件视图体里别读 App Group**：渲染阶段不一定在扩展进程里跑，读不到只会走 fallback；
  v1.17 起先把车模/车漆解析进 `CarStatusEntry`（`model` / `paint`），视图只用 entry 里的值。
  另外 App Group 写完先 `synchronize()` 再 `reloadAllTimelines()`，避免刷新请求先到读到旧值。
- **小组件车模优先用 PNG**：`UIImage` 对 WebP 的支持随系统版本/环境有差异，v1.17 起随包带 78 张
  `<model>_<paint>.png`，代码 PNG → WebP → `<model>.png` 兜底。
- **别在每次 status 都 `reloadAllTimelines`**：网页亮屏每 45 秒拉一次车况，`CarGroup.save` 现在对比
  旧快照，显示内容（车况/车名/车模车漆等）真变了才 reload；外观变化单独走 `setWidgetAppearance` 立即刷新。
- **桌面小组件透明不了**：`.containerBackground(.clear)` 在真机会落回系统底色（纯白），iOS 26/27 还会被
  系统强制套液态玻璃容器；公开 API 没法让壁纸透出（要做得用空白桌面截图裁切当背景的假透明方案）。
  不要再靠 `containerBackground` 调透明了；v1.18 已改回中性玻璃自绘背景。
- **小组件扩展进程读不到 App 的 Keychain**（默认访问组不同），App Group 可用时靠 `Store` 镜像 `store.<key>`；
  `UserDefaults(suiteName:)` 没权限时也可能非 nil，判定可用性用 `FileManager.containerURL(forSecurityApplicationGroupIdentifier:)`。
- **小组件 TimelineProvider 里拉完车况要 `CarGroup.saveQuiet`**（不 `reloadAllTimelines`），否则自己触发自己。
- `CarStatusEntry.action` 用 `var action: String? = nil`（用 `let` 带默认值会被 memberwise init 排除，编译不过）。
- **CarWidget target 编译共享文件时**：`iCar/Shared/*` 全进两个 target；只给 App 用的（访问 `NativeBridge`）不能放 Shared，
  如 `iCar/CarURLHandler.swift` 放 App target（`Shared/CarURL.swift` 只放纯 URL 构造）。
- 免费签名没有 App Group：`CarGroup.available` 为 false 时 `available` 占位文案；不要用 `Link` 假装直接控车（v1.11 的
  深链方案在 v1.12 被用户否了：官方不启动 App）。
- 官方小组件**不发系统通知**；反馈是组件内 `ActionFeedbackBanner`。
- 版本号四字段一起改（`project.yml` 里 iCar 和 CarWidget 两份，`release-ios.sh` 的 sed 会全部替换）。
- `update/**`、`*.md`、`*.sh` 的提交不触发重新编译（workflow `paths-ignore`）。
- 二级弹层滚不动：`.sheet-bd` 必须 `min-height:0`。
- 文档/交付改完要升版本号 + `README.md`「更新记录」+ 本文档状态表；文档改动不触发 CI，不用等构建。

## 8. 常用命令

```bash
cd /1000/AI/icar-mod/ios-native
node scripts/check-web.js --shot /tmp/ios-check.png   # 无头自检（假 Native 桥：首页/主题/名称/多车入口/360 断言，已加 v1.8 柔和+名称+car-pop 断言；跑完会自关 chromium）
./release-ios.sh 1.15           # 出包（版本号升四字段 → commit&push → CI → 下载 ipa → 分享/ + 夸克 + Release）
SKIP_QUARK=1 ./release-ios.sh 1.15  # 同上但不上传夸克（只存 分享/ 并发 Release）
node scripts/gen-widget-cars.js       # 重新渲染小组件车模图（13 车型 × 6 车漆）
./push-update.sh 1.13 36 https://pan.quark.cn/s/99af162ad542 "增加桌面小组件，增加Siri控车"  # 只推更新提示
./push-notice.sh "公告" [url]    # 只发公告
python3 scripts/gen-web-hashes.py
gh run list --limit 3           # 看 CI
gh run view <id> --log-failed   # 看失败日志
gh api -X PATCH repos/mu12138/icar-ios -f visibility=public   # 万一又变私有
```

- 出包后核对：解包 ipa 看 `Payload/iCar.app/Info.plist` 与 `CarWidget.appex/Info.plist` 的
  `MinimumOSVersion`（=16.0）、版本号（iCar 与 CarWidget 一致）、`分享/` 与夸克「iOS 测试版」sha256 一致。
- 日志：手机 文件 App → 岁岁长安 → `bridge.log`（每次网络请求 + 桥调用 + 照片列表/代理失败原因 + 照片代理拒绝）。
- 真机验证：登录/扫码/小组件添加/按钮/快捷指令由用户做；不要替他点手机确认。

## 9. Scriptable 版（`/1000/AI/icar-mod/ios/`，另一条腿）

- 现状 **v1.8**：登录输入改原生弹窗，读值三重兜底（`TextField.text` → `textFieldValue` → `textFields[0].text`），
  读不到退剪贴板；菜单里带「输入框自检」；16 份脚本副本内容一致，靠文件名映射指令。
- 新增 Scriptable 后**不要用 Alert 文本框收输入**（新版读不回值）；WebView 也不行
  （`present()` 不带值、`completion` 只对 `evaluateJavaScript` 生效）。
- 包：`ios/iCar-脚本包-v1.8.zip`（只含 `scripts/`，不再带单文件）；说明 `ios/使用说明-Scriptable版.md`。

## 10. 跟用户沟通的约定

- 回答短，先结论再证据；步骤一条一条列。
- 交付物给完整路径 + fnOS 位置；改完必须升版本号并写更新记录（`README.md` 的「更新记录」）。
- 真机/车辆验证由用户做；不要替他点手机上的确认，不要自动删除手机上的东西。
- 只有用户明确说「推送/发公告」才推，默认静默。
- 天气主题不做（2026-12-11 用户明确）；iOS 快捷指令已做（App Intents）。
- 用户要求所有会话的思考过程用中文（2026-12-15 写入全局档案）。
