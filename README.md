# 岁岁长安 · iOS 原生版

SwiftUI 写的车控 App，界面用 iOS 原生毛玻璃材质（`.ultraThinMaterial`）。

## 功能（v0.2，对齐 Android 公开版）

**车控**
- 手机号 + 短信验证码登录（token 存 Keychain，自动刷新）
- 车况：油量、续航、车速、车外温度、车锁、空调、总里程、四门/四窗/天窗状态
- 14 个快捷指令：解锁、锁车、开窗、留缝、关窗、天窗翘起、天窗全开、关天窗、启动、熄火、开空调、关空调、闪灯、寻车
- 空调走开放平台（`open.iov.changan.com.cn`，自动完成二维码授权链路）
- 车辆位置 + 一键导航
- 操作二次确认（可关）

**其他页**
- 轨迹：今天 / 7 天 / 30 天，含里程、油耗、均速汇总
- 360 全景：查看、车外拍照、长按删除（服务端）/ 隐藏（本机）
- 设置：控车码、二次确认、操作记录、退出登录

## 更新记录

### v1.32 (55)
- **删掉「小组件共享不可用：当前签名没有 App Group」弹窗提示**：当前签名 App Group 一直不可用，跨进程数据已走 Keychain；
  `NativeBridge.warnWidgetGroupOnce()` 不再 `toastJS`，只在 DebugLog 记一次「App Group 不可用（Keychain 通道已生效，不弹提示）」。

### v1.31 (54)
- **新增「点击震动」和「操作提示音」开关**（设置 → 操作与反馈，默认都开）：
  - 点击震动（`icar.haptic`）：点按钮、快捷指令、设置行时轻震一下；指令成功 / 失败再给不同的触感
    （`UINotificationFeedbackGenerator` 的 success / error，普通点击 `UIImpactFeedbackGenerator` light）。
  - 操作提示音（`icar.sound`）：指令下发成功 / 失败时响一声（成功上行两音、失败下行两音；运行时合成 WAV，
    不依赖音频文件）；`AVAudioSession` 用 `.ambient`，跟随静音键，不打断正在播放的音乐。
  - `toast()` 成功 / 失败自动触发触感 + 提示音；打开开关时立刻示范一次；可点元素用 `pointerdown` 事件委托统一轻震。
  - 原生新增 `iCar/Feedback.swift`，桥新增 `Native.haptic(kind)` / `Native.sound(kind)`。
  - `scripts/check-web.js` 补了 5 条断言（两个开关默认开、toast 触发、关开关后不触发），全过。

### v1.30 (53)
- **删掉小组件车模右下角的诊断小字**（`debugTag` 字段与 `CarGroup.widgetDebugTag()` 一并移除）。
- **新增「小组件按钮二次确认」开关**：设置 → 操作与反馈 → 小组件按钮二次确认（默认开）；
  独立存储 `icar.widgetConfirm`，走 Keychain `widgetConfirm` 给小组件；App 的「操作二次确认」只管 App 内操作。
  打开时点小组件按钮先出「确认 XXX？[取消][确认]」，确认后才执行；关闭则直接执行。
- **小组件背景改成 3 选 1**（设置 → 外观与首页 → 小组件背景）：灰色（现用深灰蓝玻璃）、
  彩色（v1.13 旧版深蓝 + 四色光晕）、白色（白底 + 深色文字/图标，车图带阴影）；
  存 Keychain `widgetBackdrop`（同时写 App Group 设置），小组件自动读取；车况与快捷控车都生效。
  透明截图背景入口删除（需要 App Group，当前签名用不了）。

### v1.29 (52)
- **恢复小组件车漆同步（全自动跟随 App，无设置界面）**：
  - 车漆走 Keychain `widgetCarPaint`（无 App Group 也能跨进程）+ 共享设置 `carPaint`；
    App 换车漆（`choosePaint`）、页面加载、车况同步/回前台都会调 `Native.widgetPaint` 写入；
  - 小组件 `CarGroup.carPaint()` 读取顺序：Keychain → 设置 → white；
  - 车图恢复 13 车型 × 6 车漆：`gen-widget-cars.js` 重新生成 78 张组合图 + 13 张
    `<model>` 白漆兜底，全部放进 appex 的 `Assets.xcassets`（共 91 个 imageset）；
  - 小组件 `carImage` 取 `<model>_<paint>`，找不到退回 `<model>`；
  - 角标改为 `k<车型>_<车漆>`（例：`c281_p v1.29 g0 p- s- kc281_p_blue`）。
- 车模仍走 Keychain `widgetCarModel`（v1.28 的通道已真机确认生效）。

### v1.28 (51)
- **小组件角标给出答案：`g0`** —— 扩展进程读不到 App Group（用户签名没带这个能力；车况还是好的，因为扩展是
  自己拿 Keychain 里的 token 拉接口）。于是车系改走 **Keychain 跨进程**：
  - `CarGroup.setCarModelStyle` 额外 `Store.set(model, for: "widgetCarModel")`；
    `modelStyle` 读取顺序：Keychain `widgetCarModel` → 纯文本 `suisui.carModel` → 共享设置 → 快照 → c211。
  - `confirmEnabled`、待确认指令、操作反馈也补了 Keychain 通道（`widgetConfirm`、`widgetPendingCmd/At`、
    `widgetLastActionText/At`），没有 App Group 也能二次确认和回显。
  - App 的 `syncWidget/updateSnapshotModel` 不再因无 App Group 提前返回，先写 Keychain 车系。
  - 角标加 `k<车系>`（Keychain 读到的值）：`g0 p- s- k236` 即通道成功。
- `CarIntentEngine` 刷新快照时 modelKey 用 `CarGroup.modelStyle`（Keychain 优先）。

### v1.27 (50)
- 小组件车模右下角临时角标扩展为：`<车型> v<版本> g<0/1> p<车系> s<车系>`
  （g=扩展进程 App Group 是否可用，p=`suisui.carModel` 纯文本车系，s=快照 modelKey）。
- App 侧同步成功时 toast 一行「已同步小组件车系 C236」；App Group 不可用时仍是
  「小组件共享不可用：当前签名没有 App Group」。
- 用于定位：App 换 C236 后，看 App 有没有 toast、小组件角标 g/p/s 是什么。

### v1.26 (49)
- **小组件车系再加一层兜底**：App 每次同步车模都额外写纯文本 `suisui.carModel`（内容就是 c211/c236…），
  小组件读车模顺序改为：`suisui.carModel` → `suisui.settings.carModelStyle` → 快照 `modelKey` → c211。
- **临时诊断角标**：车况小组件车模区右下角显示 `<车型 key> · v<包版本>`（例：`c236 · v1.26`，小字半透明）。
  用来判断：角标是不是新版本、换车模后角标 key 有没有变、图有没有跟着换。

### v1.25 (48)
- **小组件车模设置彻底删除**：去掉车辆设置里的「小组件车模」入口和面板
  （`row-widget-look` / `#wlook-sheet`）、`Native.widgetStyleGet/widgetStyleSet`、`Native.widgetGroup/widgetDiag`、
  `CarGroup.setModelStyle` 等；小组件车模完全自动跟随 App 当前车系/车模，不再有任何小组件专属设置。
- **自动同步车系**：`CarGroup.Settings` 只留 `carModelStyle`（当前车系 key，App 自动写入）+ `widgetConfirm`；
  `NativeBridge.syncWidget` / `updateSnapshotModel` 每次把当前车系写进 `suisui.settings(.bin)` 并更新快照
  `modelKey`；小组件 `CarGroup.modelStyle` 读共享设置（快照兜底），每个车型显示固定白漆侧图
  （和官方一样：每车型一张图，不跟车漆）。
- **车图改 appex 资源目录**：13 张图从 `CarWidget/car/*.png` 移到
  `CarWidget/Assets.xcassets/<model>.imageset`（编译进 `Assets.car`），小组件用 `UIImage(named: model)` 取图；
  `scripts/gen-widget-cars.js` 改成直接生成 imageset。
- **App Group 不可用会提示**：App 写共享失败时网页 toast 一次
  「小组件共享不可用：当前签名没有 App Group」。

### v1.24 (47)
- **删掉自选车模车漆方案**：去掉 App 内「小组件外观」的车漆/车模双选、`Native.widgetLook`、
  `widget-look.json` 手动模式、13×6 车图（删 169 个旧 PNG/WebP），`CarWidget/car/` 只留 13 张
  `<model>.png`；`gen-widget-cars.js` 改为每车型只生成一张固定白漆侧图。
- **改成「每车型一张固定侧图 + 车系自动/手动样式」**：
  - 共享设置 `CarGroup.Settings`（`carModelStyle`、`modelAuto`、`widgetConfirm`）存
    `suisui.settings`（UserDefaults）+ `suisui.settings.bin`（App Group 文件）双份，读文件优先；
  - `modelAuto=true` 时按快照 `modelKey`（App 当前车系）选 `<model>.png`；网页换车模调
    `Native.widgetModel(model)` 更新快照车系；
  - 手动在「车辆设置 → 小组件车模」（`#wlook-sheet`）单选 13 个车型或「自动」，只影响小组件、不影响
    App 内 3D 车模；走 `Native.widgetStyleGet/widgetStyleSet`，不再有车漆选项；
  - 快照/待确认/反馈/回执统一岁岁长安字段：`suisui.statusSnapshot(.bin)`、`suisui.widgetPending(.bin)`、
    `suisui.lastAction(.bin)`、`suisui.widgetSeen.bin`；
  - 保留小组件二次确认、透明背景与 `widgetGroup/widgetDiag` 诊断。

### v1.23 (46)
- **对照官方长安控车 1.11.8 的小组件（拆包在 `work/ios-unpack-changan-1.11.8/`）**：
  - 官方小组件车图**不是** App 里的 3D 车模/车漆，而是 `Assets.car` 里几套固定侧视图
    （`car_yidong` / `car_yidong_white` / `car_yidong3` / `car_cs75_20` / `car_cs75_black` /
    `car_cs75plus` / `car_univ` / `car_univ_k` / `car_top_*`），按 `CarModelStyle`（逸动 / UNIV / CS75 等，
    `modelAuto` 自动选）挑一张；没有车漆联动，按钮也没有二次确认。我们保留自己的 13 车型 × 6 车漆
    真实车模渲染，比官方全。
  - 官方跨进程共享用的是 **UserDefaults + App Group 容器里的 `.bin` 文件双份**
    （`carremote.statusSnapshot.bin`、`carremote.settings.bin` 等），小组件读文件；官方还列了 5 个候选
    App Group 兼容重签。我们照做：`CarGroup` 新增 `widget-look.json`（车模/车漆/手动模式/二次确认开关）、
    `widget-snapshot.json`、`widget-pending.json`、`widget-action.json`，**读文件优先 + UserDefaults 兜底**，
    避免小组件进程里 UserDefaults 缓存读到旧值。
- **读取回执诊断**：小组件 timeline/snapshot 解析完车模车漆后写 `widget-seen.json`
  （`CarGroup.recordWidgetSeen`）；App 的「小组件外观」面板会显示「小组件上次读取 c211_blue（HH:mm）」；
  新增同步桥 `Native.widgetDiag()`，能直接看出是 App 写入失败、组件没读取，还是读取了但显示没刷新。

### v1.22 (45)
- **修车型缩略图变问号**：`小组件外观` 和原有 `车辆外观` 两个界面里的车型缩略图（`3D/thumbs/*.jpg`）
  在真机 WKWebView 里没加载出来。改成把 13 张小图（约 104KB）**以 base64 内嵌进 app.js**
  （`MODEL_THUMBS`），不再依赖本地 HTTP 请求，也不再 `loading="lazy"`；两处 `<img>` 都用内嵌图。
- **小组件外观同步诊断**：
  - `Native.widgetLook(model, paint, manual, cb)` 支持回调：写入成功后 `小组件外观` 界面底部显示
    「已写入」；如果当前签名没有 App Group，会显示「写入失败：当前签名没有 App Group，小组件读不到
    App 的数据」。
  - 新增同步桥 `Native.widgetGroup()`（`widgetGroup` 返回 `1/0`），打开界面时先探测。
  - 原生 `applyWidgetAppearance` 不再在 `CarGroup.available == false` 时静默返回：会写
    `bridge.log` 的「小组件外观 xxx 写入失败：App Group 不可用」。

### v1.21 (44)
- **回滚可配置小组件，修桌面灰色占位（只有灰色块）**：v1.20 把车况小组件改成 iOS 17+ 的
  `AppIntentConfiguration`（长按编辑选车型/车漆）后，真机桌面组件只显示 WidgetKit 的灰色
  placeholder。恢复 v1.19 的 `StaticConfiguration` 直接注册（`CarStatusWidget` + `CarQuickWidget`），
  去掉 `CarWidgetConfigIntent` / `WidgetCarModelChoice` / `WidgetCarPaintChoice` /
  `CarStatusIntentProvider` / `CarStatusWidgetConfigurable`。
- **手动小组件外观改到 App 内**：更多 → 车辆设置 → **小组件外观**，可手动选 13 车型 × 6 车漆，或点
  「跟随 App」；不影响 App 内 3D 车模。网页 `Native.widgetLook(model, paint, manual)` 第三个参数标明
  手动模式，原生写进 App Group 独立 key + `icar.widgetManualOn` 标记；手动模式下 `syncWidget` /
  `syncWidgetAppearance` 不再用 App 车模/车漆覆盖小组件外观。
- 小组件二次确认保留（v1.20 的 `WidgetCommandIntent` + 组件内确认条 确认/取消 + 90 秒过期）。

### v1.20 (43)
- **小组件可手动选车模/车漆（iOS 17+）**：长按「车况」小组件 → 编辑小组件 → 多出「车型」「车漆」
  两个选项（跟随 App / 具体车型 / 六种颜色）。配置由系统通过 `AppIntentConfiguration` 传给组件，
  不依赖 App→App Group 同步，选了就一定显示所选外观。iOS 16 保持原来的静态小组件。
- **小组件二次确认**：App 里「操作二次确认」开关镜像到 App Group（默认开）；iOS 17+ 小组件按钮
  改用 `WidgetCommandIntent`——开关开着时先不执行，组件里盖一层「确认 XXX？ [取消] [确认]」，
  点确认才真正下发、点取消清掉，90 秒不确认自动过期；开关关掉则和以前一样直接执行。
  `Native.widgetConfirm(on)` 在切换开关/页面加载时主动同步，不依赖 kvSet 送达。
- **页面加载时主动同步外观**：`bindApp()` 里调用 `notifyWidgetLook(currentModelKey(), paintKey())`，
  把当前车模/车漆直接推给原生写 App Group，不再只靠点击事件和 kvSet 消息。

### v1.19 (42)
- **修网页→原生同步车模/车漆时的旧值问题**：`choosePaint` 直接传新选的 `p.k`、`chooseModel`
  直接传选的车型 key（自动识别时用 `detectModelKey(api.state().seriesCode)` 算好），不再在
  `Native.kvSet` 之后立刻用 `Native.kvGet` 读回（kvSet 是异步消息，kvGet 可能还是旧值）。
  `Native.widgetLook(model, paint)` 拿到的就是最终新外观，立刻写 App Group 并刷新小组件。

### v1.18 (41)
- **修换车漆/车模小组件不同步**：网页 `choosePaint`/`chooseModel` 直接调新桥方法
  `Native.widgetLook(model, paint)`，原生立刻写 App Group 独立 key（`icar.widgetModel/icar.widgetPaint`）、
  同步快照并 `reloadAllTimelines()`；不再依赖 `kvSet` 落盘/车况刷新那条路。`chooseModel` 改为通知后
  延迟 250ms 再 `location.reload()`，避免消息还没送到页面就重载。
- **背景改回中性玻璃**：v1.16/1.17 的 `.containerBackground(.clear)` 在真机落回系统白底（纯白），
  公开 API 清不掉；改回自绘中性深灰蓝玻璃（白色高光 + 细亮边，无彩色光晕），白字清晰。
- **新增「小组件透明背景」（假透明，实验）**：设置 → 外观与首页 → 小组件透明背景；
  选一张同一页的空白桌面截图，拖动虚线框到 4×2 小组件位置，保存（JPEG 存 App Group
  `widget-bg.jpg`）；组件 `CarStatusEntry.bgData` 读它铺在内容底下。桌面壁纸的透明在 iOS 上公开
  API 做不到（扩展读不到壁纸、系统容器也不给清底），这用截图对齐做近似；iOS 26/27 若容器背景
  被系统替换则仍显示系统玻璃。桌面「透视缩放」建议关掉，壁纸/页面/位置变了要重截重裁。
- `iCar/WebHashes.swift` 已按新 `index.html`/`app.css`/`app.js` 回写。

### v1.17 (40)
- **再修「小组件车模/车漆不跟 App 变」**：
  - 车模/车漆改为在 `TimelineProvider` 里解析好写进 `CarStatusEntry`（`model` / `paint` 字段），
    SwiftUI 视图渲染时不再去读 App Group（渲染可能不在扩展进程，读不到时只会显示 fallback）。
  - App Group 每次写快照/车模车漆后先 `synchronize()` 落盘，再 `reloadAllTimelines()`，避免
    刷新请求和写入赛跑读到旧值。
  - 小组件车模资源补齐 13 车型 × 6 车漆共 78 张 PNG（另 13 张白漆 `<model>.png` 兜底），
    组件**优先 PNG**、WebP 只作旧资源兜底；`scripts/gen-widget-cars.js` 改为输出 PNG。
- 透明：沿用 v1.16 的 iOS 17+ `.containerBackground(.clear, for: .widget)`；iOS 26/27 桌面组件
  由系统套液态玻璃容器，公开 API 拿不掉（壁纸完全透出做不到，系统「清透」外观由用户在桌面定制里选）。

### v1.16 (39)
- **修小组件车模/车漆不跟 App 变**：
  - 车模/车漆从 `CarGroup.Snapshot` 里拆出来，改成 App Group 独立 key（`icar.widgetModel` / `icar.widgetPaint`）；
    小组件自己拉车况重写快照时不会再把它们盖回旧值；组件渲染时优先读这两个 key（没有就退回快照字段）。
  - 网页换车漆/车模的 `kvSet` 立即写独立 key 并强制刷新小组件；App 回前台再兜底同步一次
    （`NativeBridge.syncWidgetAppearanceFromStore()`），改完切后台太快也不丢。
  - 车况快照只在显示内容真的变了时才请求 reload（网页亮屏每 45 秒拉一次车况，避免无变化也刷新）；
    车模/车漆变化仍是独立 key 变了就立刻刷新。
- **小组件透明**：iOS 17+ 不再自绘任何背景渐变，直接 `.containerBackground(.clear, for: .widget)` —
  iOS 17–25 透出壁纸；iOS 26/27 由系统套液态玻璃容器（系统限制，公开接口拿不掉）。iOS 16 保留原玻璃兜底。

### v1.15 (38)
- **小组件车模改成 App 内同款 3D 车模**：用 `iCar/WebUI/js/viewer3d.js` + App 的 GLB 车模和 6 种车漆
  离线渲染小组件图（`CarWidget/car/<车型>_<车漆>.webp`，13 车型 × 6 车漆，统一相机角度与灯光），
  替换原来从安卓搬来的预渲染图；新增 `scripts/gen-widget-cars.js` 可重新生成（带透明底、统一裁切）。
- **小组件车漆 / 车型立即同步**：网页里换车漆或切车模时，`NativeBridge` 收到 `kvSet` 就立即更新
  App Group 快照并刷新小组件，不用等下一次车况刷新。
- **小组件背景改成透明液态玻璃**：去掉深蓝底和四角蓝/粉/青/紫光晕；改为透明底 + 中性白高光 +
  细亮边（iOS 17+ 用 `containerBackground` 交给系统，iOS 26 上按系统液态玻璃渲染）；iOS 16 仍保留
  14pt 内边距兜底。文字/按钮不变。

### v1.14 (37)
- **修 360 照片：主页缩略图能看、点开大图只有一个问号**
  - `absUrl` 补全协议处理：`//host/...` 协议相对地址补 `https:`（以前被当成 `/` 相对路径拼成
    `https://incallapi.changan.com.cn//host/...` → 404 → 裂图问号）；反斜杠转 `/`；无协议主机补 `https://`；
    其它协议（data:/file:）不走代理；
  - 点开大图的加载顺序改成和官方 App 一样：**先直连原图**（WKWebView 里 https 图能直接加载），
    失败再走本机 `__img` 代理，都失败才提示（并带上地址前 80 字符），不再只留一个问号；
  - 空地址时直接提示「照片地址为空」，不设空 src；
  - 照片代理超时 20 秒 → 60 秒（360 原图可能很大），拒绝非 http(s) 地址时写进 bridge.log。
- 若真机上仍失败：提示条会带出地址前缀，bridge.log 里也有「照片代理失败/拒绝」记录。

### v1.13 (36)
- **小组件车况自己拉（同官方 CarCore 的 CarService.refresh 做法）**：TimelineProvider 里快照超过 2 分钟
  或还没有快照时，用 App Group 里的登录态调 `/app2/api/car/data` 拉最新车况并写回快照；拉不到就用缓存；
  15 分钟兜底 + App 写快照时主动 reload。旧版只读 App 写的快照，App 不刷新小组件就一直旧。
- **执行后的小组件内反馈**（官方叫 ActionFeedbackBanner）：控车成功/失败会在小组件顶部显示
  「已下发：解锁」之类 45 秒，不弹系统通知（官方小组件也不发通知，只有主 App 有 UNUserNotificationCenter）。
- **小组件背景改成液态玻璃**（照安卓 liquid 主题）：深蓝底 #0A1024→#131C3C→#0A1024 + 四角蓝/粉/青/紫光晕
  + 玻璃斜反光 + 1px 亮边（圆角 22）。
- 仍锁 iOS 16.0；iOS 17+ 按钮 AppIntent 直接执行，iOS 16 只显示图标。

### v1.12 (35)
- **小组件按钮改成和官方一样直接操作，不启动 App**：
  - iOS 17+ 一律用 `Button(intent:)` 直接执行（不再走 `carremote://` 深链打开 App）；
  - iOS 16（系统不支持小组件交互按钮）显示图标，点整个小组件才会打开 App；
  - CI 打包前用 ad-hoc `codesign --entitlements` 把 App Group 带进 ipa，Sideloadly / TrollStore 重签后可保留；
  - App 回到前台时自动刷一次车况写快照（webview 加载之外多一层保障）。
- **没有快照时也显示安卓同款布局和车模**（默认车型图 + `--` + 「打开 App 同步车况」提示），不再是一块空文字。
- 仍锁 iOS 16.0。

### v1.11 (34)
- **修复「只有打开同步车况的小组件、没有控车小组件」**：
  - 恢复「快捷控车」小组件（2×2 四个按钮：解锁 / 锁车 / 空调 / 启动，深色毛玻璃同款皮肤）；
  - 免费签名拿不到 App Group 时，小组件显示车况的占位文案说明原因，并整块可点打开 App；
  - 新增 `carremote://` 深链：没 App Group 的包点小组件按钮 → 打开 App → 由 App 进程执行指令（App 里有 Keychain 登录态）；
    有 App Group + iOS 17 时仍直接 `AppIntent` 控车不跳 App；
  - 可用性改用 `FileManager.containerURL(forSecurityApplicationGroupIdentifier:)` 判断（没权限就是 nil，不再误判）；
  - iOS 16 的点按走深链（Link），能点。

### v1.10 (33)
- **小组件外观改成和安卓一致**（照安卓 `widget_car.xml` + `widget_bg.xml` 重做）：
  - 上半：左边油量大字 + % 小胶囊 + 续航，下面 120×4 进度条（#3D7BFF），再下面锁图标 + 已锁车/未锁车 · 时间；
    右边按车型 + 车漆显示车模（安卓预渲染的 `widget/car/*.webp` 整套搬过来，100 张，2.9MB）；
  - 下半：四个图标按钮（解锁 / 锁车 / 空调 / 启动，和安卓 `WidgetProvider.CMDS` 一致），每格 46pt 高、带分隔线；
  - 背景：深色渐变毛玻璃 + 顶部高光 + 1px 白边，圆角 22（安卓同款配色）；只保留 4×2 中号（安卓也是 4×2）；
  - App 写快照时带上车型 key（`icar.carModel` / seriesCode 自动识别）和车漆 key（`icar.paint`）；
  - iOS 17+ 按钮可点，iOS 16 只显示。

### v1.9 (32)
- **桌面小组件 CarWidget**（对照官方 长安控车 1.11.8 的 CarWidget/CarCore 做法：App Group 共享车况快照 + App Intents 直接控车）：
  - 车况小组件（小/中/锁屏圆形/锁屏矩形）：车名、锁车状态、油量、续航、里程、空调；
  - 快捷控车小组件（小/中）：四个按钮，默认 解锁 / 锁车 / 开空调 / 寻车；
  - **iOS 17+** 才能点按钮直接下发（iOS 16 只显示车况——可交互小组件是 iOS 17 的系统能力）；
  - App 每次拿到车况都会写快照到 App Group 并刷新小组件时间线，30 分钟兜底。
- **快捷指令（App Intents）**：控制车辆（可选 14 条指令）、锁车、解锁、一键锁车（关窗→关天窗→锁车）、
  开空调（带温度 18–32℃）、关空调、寻车、闪灯、刷新车况、获取车况（返回文字，可接朗读/通知）；
  Shortcuts App 里「岁岁长安」直接搜到，Siri 短语也已注册。
- 新增共享层 `iCar/Shared/`（CarGroup 快照存储、CarIntentEngine、CarIntents），App 与小组件共用；
  登录态（token / carId / pinCode 等）在 App Group 可用时会镜像一份给小组件读（App 仍以 Keychain 为主）；
  免费签名没有 App Group 时自动跳过镜像、不影响 App 本身。
- **签名要求**：小组件与共享登录态需要 App Group（`group.cn.icar.native`）——付费开发者账号；免费 Apple ID
  签出的包 App 与快捷指令可用，小组件会显示「需要付费账号签名」占位。
- 本版仍锁最低 iOS 16.0。

### v1.8 (31)
- **柔和主题**（从安卓 7.9.39 移植）：外观面板「主题」多一档「柔和」，内置 9 套莫兰迪配色
  （豆沙 / 雾霾蓝 / 鼠尾草 / 藕荷 / 燕麦 / 灰青 / 灰咖 / 拿铁 / 灰紫）——软陶结构、浅色底板、
  卡片浮起/按下凹陷，强调色跟配色走；从柔和切回自定义会把底色还原成深色。
- **多车切换**（对齐安卓）：点左上角车名弹出车辆列表（当前那辆打「当前」标记），选中即切；
  切车后 carId / 车型编码 / 车名 / vin 一起换，车模按新车型重新识别，控车码按车分开存
  （切走前存旧的、切回来自动取新的，不用重输）。
- **车辆名称自定义**：设置 → 车辆设置 → 车辆名称，可以给车起个本机名字（例如「小白」），
  顶栏立即显示；「恢复车型名」清掉自定义名。只在本机生效，不改服务器。
- 修：新拟态 / 柔和切回自定义时页面底色不还原的问题。

### v1.7 (30)
- **取数口径与安卓 7.9.39（长安控车 3.1.3）对齐**：
  - 删掉「数据来源」（服务器 / 本地计算 / 车端升数）和「数据校验」两个设置项，
    网页里 `dataSource / fuelRows / rangeRows / runCheck / useSource` 整块移除；
  - 油量：`fuelLeftover`（升）÷ 油箱容量，车端没给升数才回落 `remainingFuel` 百分比；
    **默认显示升数**，点油量卡切百分比；
  - 续航：直接用车端 `remainedOilMile`，不再本地按油耗估算；
  - 本次里程 / 本次油耗：车端 `igniteCumulativeMileage` / `igniteCumulativeOil` 优先，
    没给或给 25.5（车端除零兜底假值）时退回最近一条行程记录，再没有就显示 `--`；
  - 「更多」面板里不再挂「· 本地 / · 车端升数」这类来源标记。
- **空调开关判定**（对齐安卓 7.9.15）：`air.status` → 车况顶层 `airStatus` → 风量
  （`wind` / `windLevel` / `fanSpeed` 任一 >0）依次兜底，拿不到风量才判关；
  风量档位也用同一个实际值；「更多」里带 `acDebug` 判定依据，方便反馈对不上的车。
- **定位换官方新网关**（对齐安卓 7.9.7）：`POST /appserver/api/cardata/getCarLocation(AMap)`
  → `GET m.iov /app2/api/car/location?mapType=GCJ02`，返回 `address/city` 填地址、补 `heading`；
  以前字段名和坐标口径都跟官方不同，界面常显示「未知位置」。
- **亮屏 45 秒对一次车况**（对齐安卓 7.9.15）：页面可见且没有待回执指令时，最多 45 秒
  补一次车况，被别人/车机改过的空调、车门状态会自己纠回来；退后台立刻停。
- 新增无头自检 `scripts/check-web.js`：假 Native 桥 + 无头 chromium 跑首页，
  查 JS 异常、设置项已删、油量默认升数/点击切百分比、「更多」无来源标记（无手机也能验）。

### v1.6 (29)
- **最低系统降到 iOS 16.0**（原来写死 iOS 17.0，iOS 16 的机器在 Sideloadly 签名那一步就被拒）：
  - `project.yml` 的 `deploymentTarget.iOS` 改 `16.0`，生成的 Info.plist `MinimumOSVersion` 随之变 16.0；
  - 原生侧确认无 iOS 17 专属调用（全项目无 `#available(iOS 17`、无 SwiftUI 新 API、无 `viewIsAppearing`/
    `registerForTraitChanges`/`isInspectable`），`WebUI` 也没有 iOS 16 WebKit 不支持的 CSS/JS 特性，
    所以不是只改个数字硬降——16.0 编译与运行都成立；
  - 以后要引用 iOS 17+ API，必须包 `if #available(iOS 17, *)`，否则 iOS 16 设备会崩（已写进 HANDOFF §7）。
- 功能与 v1.5 完全一致，只是系统下限变了；iOS 17/18 机器装同一个包即可，不需要分版本。

### v1.5 (28)
- **空调改了（对齐安卓 7.8 的空调改动）**：
  - 卡片中间改成「设定温度」，两侧 − / ＋ 在 18–32℃ 之间调，记住上次设定（`icar.acTemp`）；
  - 开空调时把温度一起下发（开放平台 `mapArgsJson` 里带 `{"temperature":"24"}`），关空调仍传 `{}`；
  - 修「已关闭时点关闭被拦」：以前本地状态与要执行的一致就直接 return，现在一律下发，结果以车端回执为准；
  - 副标题改成「车内 9℃ · 车外 1℃ · 车端设定 26℃」，一眼分清三组温度。
- **新拟态主题**（从安卓 7.8 分支搬过来，按 iOS 的类名适配）：
  - 外观面板顶部加「主题：自定义 / 新拟态」，新拟态下自定义项（背景、卡片细项、字体/图标颜色）自动收起，只留强调色；
  - 三档拟态强度（柔和 / 增强 / 更强），只影响阴影深浅；
  - 整套浅色皮肤：卡片和白底同族色、靠白高光 + 蓝灰暗影浮起，按钮/开关/设置行按下变凹陷，
    弹层、提示条、二次确认卡、开关槽一并换浅色。

### v1.4 (27)
- **继续修 360 照片空白**（v1.3 之后还有人不显示）：
  - 图片地址先做归一：接口给相对地址就补成 `https://incallapi.changan.com.cn` 开头；`thumbnail` 为空时用原图顶替；
  - 加载失败会自动退回直连原地址再试一次，两条都失败才放弃；
  - 放弃时格子里会压一行红字「加载失败 · 域名」，能直接看出是哪个域名加载不出来；
  - 代理请求补 `Referer` / `Accept` / `Accept-Encoding: identity`，被 401/403/404 拒绝时自动去掉 Referer 重试一次，
    `bridge.log` 里会记「照片代理 … HTTP 403，去掉 Referer 重试」或「照片代理失败 …」。

### v1.3 (26)
- **空调卡片拆成「开启 / 关闭」两个按钮**（对齐安卓 6.43）：当前状态那个高亮、另一个灰着，
  点哪个执行哪个，不再靠一个按钮猜当前该点哪边；已在开启时点「开启」只提示一句，不重复下发。
- **修 360 照片显示空白**（能拍照、车端也回成功，但格子里的图加载不出来）：
  - 根因是 WKWebView 里的网页内容不受 `NSAllowsArbitraryLoads` 约束，照片 CDN 的图被 ATS 拦掉；
  - 补上 `NSAllowsArbitraryLoadsInWebContent`，同时**把照片统一走本机服务的 `__img?u=` 代理**
    （`CarWebServer` 用 URLSession 带 UA 去取、内存缓存，页面里 `img` 直接引用），
    这样即使以后 CDN 加防盗链也不受影响；
  - 图片加载失败时格子会显示「加载失败」，不再是一片空白；
  - 桥里加了照片列表日志（条数 + 字段名 + 第一张的地址），真机上能直接在 `bridge.log` 里核对。

### v1.2 (25)
- **设置页改成分类结构**（对齐安卓 7.3 的做法，只挑 iOS 有的项）：
  - 一级四类：外观与首页 / 车辆设置 / 操作与反馈 / 关于与支持，底部一栏显示版本号；
  - 二级页左上角「‹ 返回」回分类列表，标题居中；每次打开设置都从分类列表开始，不再一屏堆二十多项；
  - 捐赠二维码和作者抖音收进「关于与支持」；安卓专有的通知监听/后台常驻/语音控制不搬（系统不允许）。
  - 车模透明、点火熄火记录这些本次不做。
- **修二级弹层滑不动**：`.sheet-bd` 少了 `min-height:0`，flex 子项被内容撑高，弹层里根本滚不动，
  手势穿到主页去了。现在加了 `min-height:0` + `overscroll-behavior:contain`，
  并且有弹层时给 body 挂 `sheet-open` 锁住主页滚动（MutationObserver 自动跟随开关）。

### v1.1 (24)
- 点「车辆位置」能跳第三方地图了：
  - 装了**高德**（`iosamap://`）、**百度**（`baidumap://`）都给选项，三个都在就弹「用哪个地图导航」；
  - 苹果地图用 `maps://` 判断（卸载了就不会再出现），一个都没有时落到高德网页版；
  - Info.plist 加了 `LSApplicationQueriesSchemes`（iosamap / baidumap / maps），否则 `canOpenURL` 永远 false；
  - 中文名称先百分号转义（之前 `URL(string:)` 遇到「我的车」直接返回 nil，这就是点了没反应的原因）。
  - 坐标按 GCJ-02 传（高德 `dev=0`、百度 `coord_type=gcj02`）；如果实际有偏移，把高德改 `dev=1`、百度改 `coord_type=wgs84`。

### v1.0 (23)
- 版本号正式改为 **1.0**（功能与 v0.23 一致，无其他改动）。

### v0.23 (22)
- 设置页把「作者抖音主页」挪到「外观」上面（第一张卡片）。

### v0.22 (21)
- 设置页加「作者抖音主页」：标题下方写「点击去关注」，点整行直接跳抖音（`Native.openUrl`）。
- 捐赠二维码、免责声明里的抖音入口都保留（分享版也不删这些）。

### v0.21 (20)
轻量加固（不改变功能）：

- **构建期**：`-Osize`、whole-module 编译、`DEAD_CODE_STRIPPING`、`DEPLOYMENT_POSTPROCESSING`、
  `STRIP_INSTALLED_PRODUCT` + `STRIP_STYLE=all` 去符号、关闭 testability / NSAssert。
- **资源完整性自检**：构建时由 `scripts/gen-web-hashes.py` 把 `WebUI` 里 5 个关键文件
  （index.html / app.js / viewer3d.js / overlay.js / app.css）的 SHA-256 写进 `iCar/WebHashes.swift`；
  App 启动比对，改过就按安卓那套 C 方案：**界面照常，控车指令直接返回「执行失败，请稍后重试」**。
- **环境探测**：调试器附加（P_TRACED）、常见越狱路径——只写日志，不阻断（避免误伤正常用户）。

### v0.20 (19)
一次整体瘦身 + 稳一稳，功能没动：

- **删掉 1,844 行死代码**（占原有 Swift 的 52%）：`HomeView / LoginView / SettingsView / TripsView /
  PanoramaView / DetailSheet / CabinView / CarStageView / AppModel / Models / Update / Theme`。
  现在原生只剩：`ChangAnAPI / API+Features / NativeBridge / WebUIView / RootView / CarWebServer /
  DebugLog / Keychain / RSACrypto`。
- **删掉包里用不到的资源**：`CarWeb/js`（832K，旧 3D 页用）、`CarWeb/carview.html`、`CarWeb/textures`
  （网页用自己那份）。CarWeb 现在只剩 `3D/*.glb`。
- **WebView 不再白屏**：首次加载失败自动重试（最多 3 次），网页进程被系统回收后自动重新拉起；
  从后台切回来会让页面刷新一次车况。
- **键盘**：`keyboardDismissMode = .interactive`，输入时上滑即可收键盘。
- **缓存**：URLCache 提到内存 32M / 磁盘 256M，360 缩略图不再每次重下。
- **本地服务**：端口优先固定 `17822`（页面 localStorage 不再因端口变化失效），被占用才退回随机；
  3D 模型 25M 改成 64K 分块流式发送，不再整个读进内存。
- **偏好写盘防抖**：拖模糊/暗度滑块时不再每帧写 UserDefaults，攒 250ms 一次落盘，切后台强制刷一次。
- **日志落文件**：`Documents/bridge.log`（Files App 里能直接拿），记录每次网络请求和桥调用，
  超过 400KB 自动只留后半段。Info.plist 开了 `UIFileSharingEnabled`。
- 网页里安卓返回键的残留代码（`window.__back`）删掉。

### v0.19 (18)
- 360 拍照不再把已有照片「抹掉」：
  - 拍照返回空列表时保留拍照前的列表，并提示「车端还没上传新照片，先显示原来的」；
  - `loadPhotos` 接口临时回空/失败时也保留上一次结果，标题写「暂未取到（显示上次）」。
  - 说明：iOS 的拍照链路只「下发 photograph + 读列表」，删除只有一个入口
    （长按某张照片 → 删除 → 二次确认），不会因为拍照失败去删服务端的东西。
- 如果安卓也看不到旧照片，那是服务端那边的任务/列表变化（或账号会话），不是 iOS 删的。

### v0.18 (17)
- 修「车辆位置 定位失败 / 服务端返回 500」：iOS 之前所有 POST 都自动带了一个 `token=…`
  的表单 body，安卓那些接口是**空 body**（只有登录、PIN、下发才带表单）。现在改成和安卓一致：
  表单为空就不发 body、不设 Content-Type。定位、操作记录、360 照片列表都走这条路。
- 错误信息带上服务端原文：非 2xx 时提示变成「服务端返回 500：<响应前 120 字>」，不用再猜。
- 360 拍照：照片列表拉取失败时，提示里会附上原因（之前被 `try?` 吞掉，只看到「等车机端上传」）。

### v0.17 (16)
- **iOS 更新链接打通（不再需要手动填 url）**：`release-ios.sh` 现在出包后自动做两件事：
  1. 发 GitHub Release（tag `v0.xx`），资产固定命名 `iCar-unsigned.ipa`；
  2. 把 `update/version.json` 的 `code/version/url/note` 自动改成这次的新版本，
     `url` 固定指向 `https://github.com/mu12138/icar-ios/releases/latest/download/iCar-unsigned.ipa`，
     老版本打开 App 就会弹「有新版本 → 去下载」。
- `update/**` 和 `*.md` 的提交不再触发重新编译（workflow `paths-ignore`）。
- 拉取顺序调成 raw 优先、jsDelivr 兜底（raw 拿到的永远是最新，jsDelivr 给国内兜网速）。

### v0.16 (15)
- **公告功能加上，而且跟安卓完全分开**：
  - iOS 的版本/公告源改成自己仓库里的 `update/version.json`
    （`https://cdn.jsdelivr.net/gh/mu12138/icar-ios@main/update/version.json`，
    兜底 `https://raw.githubusercontent.com/mu12138/icar-ios/main/update/version.json`）。
    安卓还是 `mu12138s/icar-update`，两边各发各的，互不影响。
  - 网页这边补上公告条（`notice` / `notice_url` / `notice_btn`）和顶部浮层容器（`top-stack`），
    更新条和公告条会往下叠；公告关掉后按内容记 `icar.noticeSeen`，内容变了才再弹。
  - `Native.state().versionCode` 改回真实 build 号，配合 iOS 自己的 version.json 判断更新。
  - 页面顶栏/弹层头部补 `--sat` / `--sab`：加载完把 iOS 安全区高度塞进去，不再压状态栏。

**发 iOS 公告**：改仓库 `update/version.json` 的 `notice`（可选 `notice_url`、`notice_btn`），
提交推送即可；想同时推新版本就把 `code` 改成新 build、`version` 写版本号、`url` 填下载地址。

### v0.15 (14)
- **iOS 网页改成独立一套**：`iCar/WebUI/` 是 iOS 自己的分支，不再从安卓 `core/assets/web`
  同步覆盖；安卓改动不会自动过来，iOS 这边想加功能手动挑。
- 直接从 iOS 那份源码里删掉用不到的功能（不再是运行时藏）：
  - 设置页：通知触发、后台常驻、锁屏保护、通知使用权、通知记录、自启动、省电策略、
    「语音触发」标题和抖音按钮、「指令写法」列表、小组件自动刷新
  - 弹层：通知记录面板（`#ntf-sheet`）
  - JS：`openNtfLog / ntfOn / watchAuth / paintNtf`、通知使用权轮询、`Native.keepAlive`、
    指令写法复制、`#dy-home` 绑定
  - `app.js` 过了 `node --check`，全文已无这些 id/函数引用
- 顺带去掉上一版那段运行时隐藏的注入脚本（不再需要）。

### v0.14 (13)
- **自定义主题 / 背景在 iOS 上真能用了**（之前 `pickBg` 是空实现，点了没反应）：
  - 「选择背景图片」走系统 PHPicker，选完压到长边 1600 存成 `Documents/bg.jpg`，
    本地服务加了一条 `/__bg.jpg` 路由喂给页面，页面照安卓那套 `url("__bg.jpg?v=…")` 用。
  - 模糊、暗度、卡片样式（玻璃/清透）、圆角、阴影、卡片色、文字色、图标色、强调色
    全部落到 `kvGet/kvSet`（UserDefaults），换端口、重启 App 都不丢。
- **9 套预设主题一起带进来**：樱粉 / 暖砂 / 墨灰 / 晴空 / 宝石 / 藕粉 / 冬夜 / 青空 / 深海，
  用的就是安卓 `app.js` 里的 `THEMES` + `bg/*.jpg`（图片随 WebUI 打进包），
  点一下整套换（背景 + 强调色 + 图标色 + 暗度 + 模糊）。
- Info.plist 加 `NSPhotoLibraryUsageDescription`。

### v0.13 (12)
- 加应用图标：`iCar/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`，
  用的就是安卓那份「白色车侧影 + 黑底」图标（`/1000/AI/icar-mod/icon/final_icon_1024.png`），
  透明底先压成纯黑（iOS 图标不能带 alpha），单张 1024 通用尺寸。
- `project.yml` 设 `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`。

### v0.12 (11)
- **隐掉 iOS 上用不了的设置项**（网页是安卓共用那份，用注入 JS 藏，不改原文件）：
  通知触发、后台常驻、锁屏保护、通知使用权、通知记录、自启动、省电策略、「语音触发」标题和
  抖音主页按钮、「指令写法」列表、小组件自动刷新。
- **360 车外拍照改流程**：之前跟着指令轮询走，最多干等 20 秒才刷列表（界面一直「拍摄中…」）。
  现在下发完就先去拉照片，列表空就每 3 秒再拉一次（最多 4 次）；指令失败也照样刷新列表，
  并把失败原因带进提示里。
- ATS 打开 `NSAllowsArbitraryLoads`：长安的照片 CDN 有走 http 的，iOS 默认会拦成裂图。

### v0.11 (10)
- **主界面直接换成安卓那套网页界面**：`iCar/WebUI/` 放的就是安卓 `core/assets/web` 的
  `index.html / app.css / app.js / overlay.js / viewer3d.js`，iOS 只做两件事——
  起本地 HTTP 服务喂页面、用 `NativeBridge` 实现安卓那 38 个 `Native.*` 桥方法。
  这样两边 UI 天然一模一样，以后安卓改了网页，把文件复制过来就行（不用重写 SwiftUI）。
- 桥的两种通道：同步（`state / kvGet / version / pinCode / accepted …`）走
  `prompt("icar:{…}")` 当场返回；异步（`status / exec / trips / photos …`）走
  `window.webkit.messageHandlers.icar` + `window.__cb(id, ok, msg)` 回调。
- 车况 JSON 按安卓 `Ui.statusJson()` 逐字段搬过来（油量三档、门/窗/灯、胎压、发动机转速归一）。
- 3D 模型不重复存：网页里 `3D/*.glb` 由服务器映射到已有的 `CarWeb/3D/`。
- iOS 更新提示暂时关掉（`versionCode` 返回 0）：Gitee 上那份 version.json 是安卓 versionCode，
  拿它比 iOS build 会一直误报「有新版本」。等做 iOS 专用版本源再开。

### v0.10 (9)
- 修「操作成功后顶部还挂着等待车端确认」：把下发和等回执拆成两步——
  指令发出去（拿到 taskId）立刻显示「已下发 · 解锁，等车端回执」，车端回执到了再变「解锁 · 成功」。
  之前是下发+轮询一整段跑完才更新，中间那 20 秒只有一句「等待车端确认」，看着像卡住。
- 车端回执明确失败 / 超时 / 离线时立刻报错（带车端给的原因），不再干等 20 秒超时。
- 顶部提示只清自己那一条：旧定时器不会再把新提示提前抹掉。
- 网络慢时的提示改成「下发中，网络慢」，不再借用「等待车端确认」这种容易误读的说法。

### v0.9 (8)
- 二级页都能返回了：设置、我的轨迹、360 全景 右上角各加一个 X（`CloseButton`），
  之前这几页只能靠下滑关，进了就出不来；所有弹层同时显示拖拽指示条。
- 设置页底部版本号改成读 Info.plist，不再写死「0.3」。

### v0.8 (7)
- 修「车况为空」：`/app2/api/car/data` 服务端现在只收 **POST**，原来用 GET 会被回
  40005「请求方法不支持：GET」，`data` 拿不到 → 首页全空、顶部弹「车况为空」。
  改成 POST 并按安卓版带全参数（`ErrorAutoProjectile=false&toast=false&keys=*&isNev=0`），
  另外留一次 GET 兜底，免得服务端哪天又改回去。
- 错误提示带原因：车况失败时弹的是「车况为空（code msg）」，不再只有四个字，方便直接看出是
  token 过期、方法不支持还是车辆没绑定。
- `code` 兼容字符串：media 等接口把 code 回成 `"2"`，原来只认数字，导致 token 过期不自动刷新；
  现在统一按安卓 `optInt` 的习惯取整。

### v0.7 (6)
- 修 3D 车模加载不出来：WKWebView 用 file:// 打开时，three.js 的 GLTFLoader/RGBELoader
  走 fetch 会被 WebKit 拦掉，表现为「有背景、中间是空的」。改成内置本机 HTTP 服务
  （`CarWebServer`，Network.framework，127.0.0.1 随机端口）喂 three.js，和安卓同一套做法。
  Info.plist 加了 127.0.0.1 / localhost 的 ATS 例外。
- 控车指令加即时反馈：点下去立刻显示「正在下发 · 解锁」，5 秒没回来改「等待车端确认」，
  失败时明确显示「解锁 失败：原因」，不再出现点了没反应也没提示的情况。
- 指令全过程写进「调试信息」，方便排查。
- 修版本号：之前 Info.plist 里写死 0.3/1，导致更新提示一直误报；现在和 project.yml 同步。

### v0.5 (4)
- 内部测试版，版本号有误，已删除。

## 更新提示 / 公告（按需推送，不自动）

**默认不推**：`release-ios.sh` 出包只发 GitHub Release，不动 `update/version.json`，
所以装着的 App 不会弹「有新版本」。

要推的时候（用户给了下载链接再跑）：

```bash
./push-update.sh 0.18 17 https://下载链接 "说明文字"   # 推更新提示
./push-notice.sh "公告文字" [跳转链接] [按钮文字]        # 发公告（可与更新同时存在）
```

两个脚本只改 iOS 仓库里的 `update/version.json`（jsDelivr + raw 双源），
安卓的 `mu12138s/icar-update` 完全不动，发 iOS 的公告/更新不会影响安卓。

## 怎么编译

没有 Mac 也能编，用 GitHub Actions 的免费 macOS 机器。

### 1. 传到 GitHub

```bash
cd ios-native
git init
git add .
git commit -m "init"
git branch -M main
git remote add origin git@github.com:你的用户名/icar-ios.git
git push -u origin main
```

**仓库要设为 Public**，公开仓库的 macOS 构建额度是每月 2000 分钟免费。

### 2. 等它自动编译

推上去之后 Actions 会自动跑，大约 3-5 分钟。成功后：

```
Actions → 最新一次运行 → Artifacts → iCar-unsigned-ipa
```

下载得到一个 `iCar-unsigned.ipa`（**未签名**，还不能装）。

### 3. 自签名安装

**系统要求：iOS 16.0 及以上**（v1.6 起；v1.5 及更早要求 iOS 17.0，iOS 16 的机器装不上）。

用电脑上的 **Sideloadly**（Windows/Mac 都有，免费）：

1. 下载 https://sideloadly.io
2. 手机连电脑
3. 把 `iCar-unsigned.ipa` 拖进 Sideloadly
4. Apple ID 填你的（免费账号就行）
5. 点 Start，等它签名并安装

装完第一次打开会提示「不受信任的开发者」，去
**设置 → 通用 → VPN与设备管理** 里信任一下你的 Apple ID。

### 4. 7 天续签

免费 Apple ID 签的 App **7 天过期**，到期打不开。重新用 Sideloadly 走一遍第 3 步即可，不用重新编译。

## 代码结构

```
iCar/
├── iCarApp.swift       入口
├── AppModel.swift      状态管理（@MainActor ObservableObject）
├── ChangAnAPI.swift    接口层（登录、车况、下发指令、token 刷新）
├── RSACrypto.swift     RSA-OAEP(SHA-256) 加密 + SPKI 解析
├── Keychain.swift      Keychain 存储
├── Models.swift        车况模型 + 指令表
├── Theme.swift         玻璃主题（Backdrop / GlassCard / GlassButton / StatTile）
├── LoginView.swift     登录页
└── HomeView.swift      主界面 + 设置页
```

## 和 Android 版的关系

接口完全一致，逻辑是从 Android 版移植的：

| 项 | 说明 |
|---|---|
| 登录 | `/app2/api/oauth2login/token/stageOne` |
| 车辆列表 | `/app2/api/user/cars?type=0` |
| 车况 | `/app2/api/car/data?carId=…&keys=*` |
| 下发指令 | 取一次性码 → 取公钥 → RSA-OAEP 加密 → `/app2/api/v3/control/execute` → 轮询 `getControlInfo` |
| token 刷新 | `m.iov.changan.com.cn` 的 refresh_token |

## 注意

- 这个 App 用了逆向出来的非公开接口，仅自己使用
- 免费账号签名的 App 只有 7 天有效期
- 想长期用需要 $99/年的 Apple 开发者账号
