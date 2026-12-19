# 交接：岁岁长安 · iOS 原生版（2026-12-18）

> 当前版本：**1.32 (55)** ｜ 最低系统：**iOS 16.0** ｜ 仓库：`https://github.com/mu12138/icar-ios`（main，公开）
> 新会话先读这篇，再读同目录 `AGENTS.md`。用户沟通要短：先结论后证据。
> 更新日志（每个版本的改动）在 `README.md` 的「更新记录」，本文件只记**当前状态 + 接手须知**。

## 1. 一句话

iOS 客户端 = 原生 Swift 外壳（WKWebView）套安卓同款网页界面（`iCar/WebUI`）：
- 网页由 App 内的 `CarWebServer`（127.0.0.1:17822 优先）提供，`NativeBridge` 负责 JS↔Swift。
- 原生能力：登录/车况接口、3D 车模（three.js + GLB）、桌面小组件（CarWidget）、App Intents/Siri。
- 安卓参考实现在 `../localapp`（只作参考，两边分开改）。

## 2. 当前发布状态

| 项 | 值 |
|---|---|
| 当前版本 | **1.32 (55)**（`project.yml` 四个字段一起改，`release-ios.sh` 自动改） |
| 最新 ipa | `/1000/AI/icar-mod/分享/岁岁长安-iOS原生-v1.32-unsigned.ipa` |
| GitHub Release | `v1.32`（资产名固定 `iCar-unsigned.ipa`） |
| 更新提示 `update/version.json` | 最新线上仍是 `code=53`、`version=1.30`（note=「小组件车模车漆颜色同步，新增小组件二次确认开关，小组件背景颜色可选」）；**v1.31 的更新提示还没推**，用户说推才推 |
| 更新提示下载链接 | **固定网盘** `https://pan.quark.cn/s/99af162ad542`（用户定规：没说换链接就是它，别改成 GitHub） |
| 公告 notice | 保留原防倒卖公告（跳作者抖音） |
| 构建上传 | **不再自动传夸克**（用户要求）；出包用 `SKIP_QUARK=1 ./release-ios.sh <版本>`；ipa 只进 `分享/` + GitHub Release |
| 线上更新提示核验 | raw.githubusercontent 与 cdn.jsdelivr 两个源都返回 1.30/53 |

## 3. 这轮做完的事（2026-12-17，v1.15 → v1.30 的小组件线）

### 3.1 已解决：小组件车模 / 车漆同步（关键发现）
- **用户当前签名下 App Group 在扩展进程不可用（真机诊断 `g0 p- s-`）**：企业签/免费签不带 `group.cn.icar.native`，
  所以之前所有写 App Group 的小组件外观/车况共享都读不到（车况能显示是因为扩展自己用 **Keychain 里的 token** 请求接口）。
- **跨进程通道改用 Keychain**（`Store.set/get`，service=`cn.icar.native`，和 token 同一条通道；真机已确认生效）：
  | Keychain 键 | 内容 | 写方/读方 |
  |---|---|---|
  | `widgetCarModel` | c211…c281_p | App 写；小组件 `CarGroup.modelStyle` 优先读 |
  | `widgetCarPaint` | white/silver/grey/black/red/blue | App 写；小组件 `CarGroup.carPaint` 优先读 |
  | `widgetConfirm` | 1/0 | App 开关写；小组件 `confirmEnabled`（按钮二次确认）读 |
  | `widgetPendingCmd` / `widgetPendingAt` | 待确认指令/时间 | 小组件按钮 Intent 写/读，90 秒过期 |
  | `widgetLastActionText` / `widgetLastActionAt` | 操作反馈文字/时间 | 写/读 45 秒反馈条 |
  | `widgetBackdrop` | gray/color/white | App 写；小组件 `backdropStyle` 读 |
- App Group 的文件/UserDefaults 通道代码仍保留兜底（`CarGroup.loadSettings` 等 + `.bin` 文件），但**真机目前只靠 Keychain**。
- 车模/车漆流程：
  - 网页 `chooseModel/choosePaint`、`bindApp` 启动、前台兜底、车况 `syncWidget` 都会调用
    `Native.widgetModel(model)` / `Native.widgetPaint(paint)`（`NativeBridge` → `CarGroup.setCarModelStyle/setCarPaint`）。
  - 机会：`CarGroup.modelStyle(snapshot:)` 读取顺序 Keychain → 纯文本 `suisui.carModel` → `Settings.carModelStyle` → 快照 → c211；
    `carPaint()`：Keychain → `Settings.carPaint` → white。
  - `CarStatusProvider` 把解析好的 `model/paint/backdrop` 放进 `CarStatusEntry`；视图不再读共享存储。
- **小组件车图**：`CarWidget/Assets.xcassets` 内 **91 个 imageset**（13 车型 × 6 车漆 78 张 + 13 张 `<model>` 白漆兜底），
  `scripts/gen-widget-cars.js` 可重新生成（headless Chromium + 网页 viewer3d + GLB）。取图：
  `UIImage(named: "<model>_<paint>") ?? UIImage(named: "<model>")`。
- 透明背景（假壁纸）需要 App Group，当前签名用不了 → **已删掉入口和 JS**，相关 App Group 文件代码保留但无用。
- 已删掉：小组件诊断角标（`debugTag`/`widgetDebugTag`）、「小组件车模」设置面板与 `Native.widgetLook/widgetStyle*`、
  `Native.widgetGroup/widgetDiag`、v1.20 的 `AppIntentConfiguration`（真机灰占位，回滚过别再上）。

### 3.2 v1.30 新增（待用户真机确认）
- **小组件按钮二次确认**独立开关：设置 → 操作与反馈 → **小组件按钮二次确认**（默认开，键 `icar.widgetConfirm`）。
  App 内的「操作二次确认」(`icar.confirm`) 只管 App 内操作。小组件侧由 `WidgetCommandIntent` 先写待确认，
  组件盖 `WidgetConfirmOverlay`（确认 `WidgetConfirmIntent` / 取消 `WidgetCancelIntent`）。
- **小组件背景三选一**：设置 → 外观与首页 → **小组件背景**：灰色（中性玻璃 `WidgetGlassBackdrop`）/
  彩色（旧 v1.13 深蓝底 + 四色光晕 `WidgetColorBackdrop`）/ 白色（`WidgetWhiteBackdrop` + 深色文字/图标调色板，
  车图带阴影）。车况与快捷控车都生效。存 Keychain `widgetBackdrop` + `Settings.backdrop`。
- 角标诊断字体已删（v1.30 起小组件不再显示调试小字）。

### 3.3 v1.31 新增（2026-12-18，触感 + 提示音）
- 设置 → 操作与反馈新增两个开关（默认都开，键 `icar.haptic` / `icar.sound`，只存在 App 本地网页偏好）：
  - **点击震动**：可点元素 `pointerdown` 委托轻震（`haptic('light')`）；指令成功 / 失败分别走 success / error 触感。
  - **操作提示音**：指令成功 / 失败响一声（`sound('ok')` / `sound('err')`）；`AVAudioSession` 用 `.ambient`，**跟随静音键**，
    不打断其它音乐。
- 网页 `toast(msg,'ok'|'err')` 自动触发触感 + 提示音；打开开关时立刻示范一次。
- 原生新增 `iCar/Feedback.swift`（`UINotificationFeedbackGenerator` / `UIImpactFeedbackGenerator` +
  `AVAudioPlayer` 播放运行时合成的 44.1kHz/16-bit 单声道 WAV：ok 上行两音 784→1175Hz，err 下行两音 392→294Hz）。
  桥新增 `Native.haptic(kind)` / `Native.sound(kind)`（shim → `handle` case `haptic`/`sound`）。
- `scripts/check-web.js` 的 mock 记录 `haptic/sound` 调用，新增 5 条断言全过。
- 其余小组件/网页逻辑未动。

### 3.4 v1.32 新增（2026-12-19）
- **删掉「小组件共享不可用：当前签名没有 App Group」弹窗**：`NativeBridge.warnWidgetGroupOnce()` 不再 `toastJS`，
  只 `DebugLog` 记一次（跨进程已走 Keychain，该提示纯打扰）。其它 toast（车系/车漆同步成功）未动。

## 4. 关键文件

```
ios-native/
├─ project.yml                 # 版本号 4 个字段 + target 配置（iOS 16.0、CarWidget、entitlements）
├─ release-ios.sh              # 升版本/commit/push/等 CI/下载 ipa/发 Release；SKIP_QUARK=1 跳过夸克
├─ publish-ios.sh              # 旧一条龙（会传夸克 + 打 zip）；现在别默认用，出包用 release-ios.sh
├─ push-update.sh              # 推 update/version.json；不传链接默认网盘（用户定规）
├─ push-notice.sh              # 推公告（notice/notice_url/notice_btn）
├─ update/version.json         # iOS 专用更新/公告源（与安卓 icar-update 隔离）
├─ README.md                   # 更新记录（每次改版本必写）
├─ CarWidget/
│  ├─ CarWidget.swift          # 两个小组件：CarStatusWidget(4×2) + CarQuickWidget(2×2/4×2) + 确认覆盖层
│  ├─ Assets.xcassets/         # 91 个车图 imageset（13×6 + 13 兜底）
│  ├─ CarWidget.entitlements   # group.cn.icar.native（真机签名可能带不进）
├─ scripts/
│  ├─ gen-widget-cars.js       # 生成 13×6 车图 → CarWidget/Assets.xcassets
│  ├─ gen-web-hashes.py        # 改 WebUI 后必跑（写 iCar/WebHashes.swift，否则防篡改会拦控车）
│  └─ check-web.js             # 网页无头自检（--shot 可截图）
├─ iCar/
│  ├─ iCarApp.swift / RootView.swift / WebUIView.swift
│  ├─ NativeBridge.swift       # JS 桥：kvSet/kvGet、status→syncWidget、widgetModel/widgetPaint/widgetBackdrop、widgetConfirm、exec…
│  ├─ Feedback.swift           # 触感（UINotificationFeedbackGenerator / UIImpact…）+ 提示音（AVAudioPlayer 合成 WAV，.ambient）
│  ├─ CarWebServer.swift       # 本机 HTTP 服务（WebUI + CarWeb/3D）
│  ├─ Shared/CarGroup.swift    # App↔小组件数据：App Group 文件(.bin) + Keychain 双通道、Settings、快照、待确认…
│  ├─ Shared/CarIntents.swift  # WidgetCommandIntent / ConfirmWidgetCommandIntent / 取消 + Siri 快捷指令
│  ├─ Shared/CarIntentEngine.swift # 小组件右下的测；refreshSnapshotQuiet 自己拉车况
│  ├─ ChangAnAPI.swift / API+Features.swift / Keychain.swift(Store) / RSACrypto.swift / DebugLog.swift / Hardening.swift
│  └─ WebUI/                   # 网页界面（index.html / css/app.css / js/app.js / 3D / assets…）
```

## 5. 出包流程（当前有效）

```bash
cd /1000/AI/icar-mod/ios-native
SKIP_QUARK=1 ./release-ios.sh 1.33      # 自动改版本号+1 build、commit、push、等 CI、下载 ipa 到 分享/、建 Release
```

- CI 跑 `.github/workflows/build.yml`（macos-15）。**push 偶发 GnuTLS 失败**：`git -c http.version=HTTP/1.1 push origin main`
  重试；若脚本在 push 处退出：手动推 → 查 `gh run list --json databaseId,headSha` → `gh run download <id> -n iCar-unsigned-ipa`
  → 复制到 `/1000/AI/icar-mod/分享/岁岁长安-iOS原生-v<版本>-unsigned.ipa` → `gh release create/upload`。
- 出完包核对 ipa：`iCar.app` 与 `CarWidget.appex` 的 `CFBundleShortVersionString` / `CFBundleVersion` / `MinimumOSVersion=16.0`。
- 需要推更新提示时（用户明确说才推）：
  ```bash
  ./push-update.sh 1.32 55 "更新说明"     # 不传链接时默认网盘 https://pan.quark.cn/s/99af162ad542
  # 只有用户明确说换链接才把新链接当第 3 个参数传入
  ```
  推完 purge jsDelivr；`raw.githubusercontent.com/.../main/update/version.json` 和 jsDelivr 两个源都验证。
- 产物 chown 1001:1001；不要自动传夸克（只有用户说「传夸克」才传）。
- 取消快捷指令分组、Android 等其它路径别动。

## 6. 已知限制 / 待办
1. **App Group 不可用**（用户签名）：透明背景做不了（入口已删）；任何新的跨进程小组件字段都必须走 Keychain（`Store`）。
   以后如果换成带 App Group 的签名，App Group 文件/UserDefaults 兜底代码还在，但请真机确认。
2. **等用户真机验证 v1.30 / v1.31 / v1.32**：小组件按钮二次确认开关是否生效（设置 → 操作与反馈）、三种背景色（重点看白色主题文字/图标对比）；
   v1.31 的「点击震动」「操作提示音」是否生效（真机 Taptic 与喇叭；静音键打开时提示音按设计不响）；
   v1.32 的「小组件共享不可用」弹窗已不再出现。
3. 白色背景下如果车图/文字看不清，微调 `CarStatusEntryView` 里 `cText/cSub/cDim/cFaint/...` 调色板与车图阴影。
4. 网页缩略图（车型选择）是 base64 内嵌 `MODEL_THUMBS`（避免 WKWebView 本地 HTTP 丢失）；改 `3D/thumbs` 后要重生成 app.js 内嵌图。
5. 网页层 `iCar/WebUI` 是独立分支，不直接照搬安卓仓库。

## 7. 用户约定（沟通/改动）
- 回复短：先结论后证据；真机验证归用户，不要替他点。
- 每次改动：升版本号（+1 build）+ 写 README 更新记录；包发 GitHub Release + 本地 `分享/`（上传夸克仅在用户明确要求时）。
- 不主动发通知/推送（IM、站内都算），只有用户说才发。
- 更新提示默认下载链接固定网盘（见 §2），没说换链接不要改。
- 不要泄露/改动 `/1000/AI/icar-mod/keys`（安卓签名证书）；ios 仓库公开是更新提示来源，不能改私有。
- 系统最低 iOS 16.0 不许上调；iOS 17+ API 必须 `if #available(iOS 17.0, *)`；`AppIntentConfiguration` 在真机导致小组件灰占位，别再引入。

## 8. 相关项目：Scriptable 脚本包（`/1000/AI/icar-mod/ios/`）—— 另一条腿，别混淆
- 状态：**v1.9**；包 `iCar-脚本包-v1.9.zip`（`iCar-脚本包.zip` 同版）；`icar.js` 主控 + `scripts/` 17 个脚本（含新增 `空调调温.js`）。
- 车控接口与安卓一致；空调走开放平台 `open.iov.changan.com.cn/.../car-control/openAir|closeAir`，开空调带温度：
  `mapArgsJson` = `{"temperature":"24"}`（字符串，18–32℃；关空调 `{}`）。
- 调温 UX：记住默认温度 `state.acTemp`（默认 24℃）；
  - 「开空调」脚本不弹窗，按记住温度开；
  - 「空调调温」脚本弹窗选 18/20/22/24/26/28/30 或「自定义」18–32（选完记住并开空调）；
  - 快捷指令可传 `26` / `26℃` / `openAir=26` / `调温 26` 直达（不弹窗）；`空调调温` 脚本名映射 `__acTemp`。
- 测试：`node test/harness.js`（校验默认 24 与指定 26 的 mapArgsJson）。脚本项目改后压缩 zip + 文档 `使用说明-Scriptable版.md` 同步。
- 新会话如果要动 Scriptable，先看该目录 `使用说明-Scriptable版.md` 与 `icar.js` 的 `openExec/exec/acTempFlow` 注释。
