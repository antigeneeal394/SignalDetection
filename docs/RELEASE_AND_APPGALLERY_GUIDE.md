# 清讯信号（SignalClear）— 鸿蒙 Release `.app` 打包与华为应用市场上架全流程指南

本指南适用于在 **Windows + DevEco Studio（HarmonyOS NEXT / 26.0+）** 环境下将本项目正式打包为 **Release 签名 `.app` 文件**，并提交至 **华为应用市场（AppGallery Connect, AGC）** 审核上架。

---

## 一、已完成的上架合规准备（代码层）

当前仓库已按华为应用市场（HarmonyOS NEXT）审核规范完成以下就绪项：

1. **纯离线架构**：`entry/src/main/module.json5` **无 `ohos.permission.INTERNET`**，零第三方 SDK，符合“纯本地运行单机应用”定义。
2. **首次启动隐私同意弹窗**：`Index.ets` 在用户点击「同意并进入」前**禁止一切硬件/网络/WiFi/定位采集**，拦截系统返回键防止绕过，点击「暂不同意并退出」直接调用 `terminateSelf()` 退出，且设置页内置常驻「隐私声明与权限使用说明」入口。
3. **偏好持久化**：使用鸿蒙内置 `PersistentStorage` 持久化隐私同意状态、采样间隔、深浅色模式、隐私遮罩与屏幕常亮开关（已移除全部模拟演示数据，确保 100% 正式真机采集）。
4. **发布级图标素材**：
   - 分层图标：`AppScope/resources/base/media/{background,foreground}.png`（`1024×1024`）
   - 启动页图标：`entry/src/main/resources/base/media/startIcon.png`（`512×512`）
   - 应用市场商店图标：`store_assets/app_icon_1024.png`（`1024×1024` 24位不透明方形 PNG，可直接上传 HarmonyOS 开发者中心；另附 `512×512` 备用版 `store_assets/app_icon_512.png`）
5. **设备类型收口**：`entry/src/main/module.json5` 已设为 `deviceTypes: ["phone"]`，避免因未专项适配平板横屏分屏导致审核驳回。
6. **Release 混淆安全配置**：`entry/build-profile.json5` 中 `release` 的 `obfuscation` 已保持关闭，避免 ArkGuard 误混淆接口属性导致真机运行异常。
7. **隐私政策网页就绪**：`docs/privacy_policy.html` 可一键通过 GitHub Pages 发布为公开 HTTPS 链接。

---

## 二、真机上架前验收清单（Mate 90 Pro）

在开始正式签名打包前，建议先拉取最新代码并在 Mate 90 Pro 上用 Debug 跑一遍完整验收：

```powershell
Set-Location E:\DevEcoStudio\workspace\SignalDetection; git pull origin main
```

在 DevEco Studio 点击 ▶ 运行到 Mate 90 Pro，逐项确认：

- [ ] **首次启动隐私弹窗**：弹窗自动弹出；点击「暂不同意并退出」能正常退出；重新打开点击「同意并进入」后正常开始采样；彻底杀掉应用重启后**不再重复弹窗**。
- [ ] **蜂窝 Tab**：卡 1 / 卡 2 切换正常，显示运营商/制式/RSRP/RSRQ/SINR，60 秒趋势折线动态滚动；点击指标切换与「?」指南弹窗正常；「导出 TXT」能唤起系统文件选择器并成功保存。
- [ ] **WiFi Tab**：连接 WiFi 时显示拓扑卡片（IP / SSID / 速率 / 频率 / 信道 / BSSID）和 RSSI 趋势曲线；授予位置权限后可扫描周边热点、切换 2.4G/5G/6G 过滤与 AP/MAC 聚合。
- [ ] **位置 Tab**：室外空旷处授予位置权限后显示经纬度、精度、海拔、罗盘、星空图与实时 NMEA 报文弹窗（复制/清空正常）。
- [ ] **设备 Tab**：正常显示 Mate 90 Pro 机型、存储容量条、分辨率/DPI、电池电量温度电压、HarmonyOS 版本与 API 等级。
- [ ] **顶部工具栏与设置**：`隐`（隐私遮罩脱敏）、`锁`（冻结画面）、`夜/日`（深浅色主题且重启后保持）、`设`（采样频率、常亮、隐私声明再次查看）。
- [ ] **截取商店宣传截图（至少 3 张）**：建议在 Mate 90 Pro 上分别截取「蜂窝信号页」「WiFi 信道分析页」「卫星星空图页」「设备信息页」（截图前可点击顶部 `隐` 隐藏个人 IP/MAC/坐标，分辨率满足 ≥ `1280×720`）。

---

## 三、确认唯一包名（`bundleName`）与版本号

打开 `AppScope/app.json5`：

```json5
{
  "app": {
    "bundleName": "com.signaldetection.app",
    "vendor": "signalclear",
    "versionCode": 1000000,
    "versionName": "1.0.0",
    "icon": "$media:layered_image",
    "label": "$string:app_name"
  }
}
```

> **重要提醒**：`bundleName` 在华为应用市场必须**全球唯一**。如果在 AGC 创建应用时提示 `com.signaldetection.app` 已被他人占用，请将其改为你的专属反向域名（例如 `com.yourname.signalclear`），且保持 `AppScope/app.json5`、AGC 应用包名、以及发布 Profile（`.p7b`）三者**完全一致**。

---

## 四、生成正式发布证书（`.p12` / `.csr` / `.cer` / `.p7b`）

上架应用市场**必须使用手动 Release 签名**，不可使用自动调试签名（Auto Sign）。

### 第 1 步：在 DevEco Studio 生成密钥库（`.p12`）与证书请求文件（`.csr`）

1. 打开 DevEco Studio 顶部菜单：**`Build` → `Generate Key and CSR`**。
2. 在 **Key Store File** 右侧点击 **`New`**，选择一个安全目录保存（例如 `D:\HarmonySign\signalclear_release.p12`，**切勿提交到 Git 仓库！**）。
3. 设置密钥库密码（Password）与别名（Alias，如 `signalclear_key`）及别名密码，妥善备份记录。
4. 点击 **Next**，选择 CSR 保存路径（例如 `D:\HarmonySign\signalclear_release.csr`），点击 **Finish** 生成完成。

### 第 2 步：在华为开发者联盟 / AppGallery Connect 申请发布证书与 Profile

1. 登录 [AppGallery Connect (AGC)](https://developer.huawei.com/consumer/cn/service/josp/agc/index.html)（需完成华为开发者实名认证）。
2. 进入 **「我的项目」** → 创建项目（或选择已有项目）→ 点击 **「添加应用」**：
   - 平台选择：**HarmonyOS**
   - 设备类型勾选：**手机**
   - 应用名称：`清讯信号`
   - 包名（`bundleName`）：与 `AppScope/app.json5` 完全一致
   - 应用分类：应用 → 实用工具
3. 进入 **「用户与访问」→「证书管理」→「新增证书」**：
   - 证书类型选择：**发布证书（Release）**
   - 上传刚才生成的 `signalclear_release.csr`
   - 提交后点击 **下载**，得到发布证书文件 `signalclear_release.cer`。
4. 进入 **「用户与访问」→「Profile 管理」→「添加」**：
   - 应用名称选择刚创建的 `清讯信号`
   - 类型选择：**发布（Release）**
   - 证书勾选刚创建的发布证书
   - 提交后点击 **下载**，得到发布 Profile 文件 `signalclear_release.p7b`。

### 第 3 步：在 DevEco Studio 配置 Release 签名

1. 打开 **`File` → `Project Structure` → `Project` → `Signing Configs`**。
2. **取消勾选** `Automatically generate signature`（自动签名）。
3. 勾选 `Support HarmonyOS`（如有），在签名配置中填入：
   - **Store file**：`D:\HarmonySign\signalclear_release.p12`
   - **Store password**：步骤 1 设置的密钥库密码
   - **Key alias**：`signalclear_key`
   - **Key password**：步骤 1 设置的别名密码
   - **Sign alg**：`SHA256withECDSA`
   - **Profile file**：`D:\HarmonySign\signalclear_release.p7b`
   - **Certpath file**：`D:\HarmonySign\signalclear_release.cer`
4. 点击 **Apply** → **OK**。

> 注意：`.gitignore` 已忽略 `*.p12 / *.cer / *.csr / *.p7b`，但 DevEco Studio 会把签名配置路径写入根 `build-profile.json5`，请勿将含个人密钥密码的 `build-profile.json5` 推送到公开仓库。

---

## 五、打包正式 Release `.app` 安装包

1. 在 DevEco Studio 右上角将 **Build Mode** 切换为 **`release`**（点击工具栏的 `Build Mode` 图标，或 `File -> Project Structure -> Build Mode` 确认 `release`）。
2. 点击顶部菜单：**`Build` → `Build Hap(s)/APP(s)` → `Build APP(s)`**。
3. 等待 Hvigor 编译打包完成，在项目根目录下查看产物：
   ```text
   E:\DevEcoStudio\workspace\SignalDetection\build\outputs\default\SignalDetection-default-signed.app
   ```
4. 确认产物文件名带 `-signed.app` 且构建日志无报错，这就是最终上传华为应用市场的正式包！

---

## 六、准备公开隐私政策 URL（GitHub Pages 一键托管）

华为应用市场要求即使纯离线应用也必须填写一个**可公网访问的 HTTPS 隐私政策网址**。当前仓库已内置 `docs/privacy_policy.html`，开启 GitHub Pages 只需 30 秒：

1. 打开 GitHub 仓库页面：`https://github.com/antigeneeal394/SignalDetection/settings/pages`
2. 在 **Build and deployment → Source** 选择 **`Deploy from a branch`**。
3. Branch 选择 **`main`**，目录选择 **`/docs`**，点击 **Save**。
4. 等待约 1 分钟后访问并验证以下链接能正常打开：
   ```text
   https://antigeneeal394.github.io/SignalDetection/privacy_policy.html
   ```
5. （可选）正式提交前，可在 `docs/privacy_policy.html` 末尾补充你的开发者联系邮箱。

---

## 七、在 AppGallery Connect 填写资料并提交审核

进入 AGC → **「我的应用」→「清讯信号」→「版本信息（待提交）」**：

### 1. 软件版本上传
- 上传第 5 节生成的 `SignalDetection-default-signed.app`。

### 2. 应用商店基础文案（可直接复制）
- **应用名称**：`清讯信号`
- **一句话简介**：`纯离线鸿蒙手机蜂窝、WiFi 信道与北斗卫星信号检测工具`
- **应用介绍**：
  > 「清讯信号（SignalClear）」是一款专为 HarmonyOS NEXT 打造的纯离线手机信号与硬件诊断工具，未申请联网权限，所有检测数据仅在手机本地实时展示，零广告、零上传。
  >
  > 【核心功能】
  > 1. 蜂窝网络检测（双卡）：实时查看 4G/5G 制式、运营商、频段、PCI、TAC 及 RSRP / RSRQ / SINR 60 秒动态曲线与邻小区列表，支持离线导出 TXT 报告。
  > 2. WiFi 信号与信道分析：直观展示当前连接拓扑、速率、频率、信道与 60 秒 RSSI 曲线，支持 2.4G/5G/6G 信道占用图与 2.4G 最优空闲信道本地推荐。
  > 3. 位置与 GNSS 卫星定位：离线查看 WGS-84 经纬度、精度、海拔、方位罗盘、多星座（GPS/北斗/GLONASS/Galileo/QZSS）极坐标星空图及 NMEA-0183 原始报文。
  > 4. 设备与电池信息：清晰呈现机型、存储空间、屏幕分辨率/刷新率、电池健康/电压/温度及 HarmonyOS 系统参数。
  > 5. 隐私与护眼设计：清新薄荷浅色与深青夜间双主题一键切换，内置「隐」一键隐私脱敏遮罩与「锁」画面冻结功能，截图分享更安心。
- **新版本特性（v1.0.0）**：
  > 首个正式版本发布：支持双卡蜂窝信号检测、WiFi 2.4G/5G/6G 信道分析、GNSS 卫星星空图与 NMEA 报文查看、设备硬件状态检测及离线 TXT 诊断报告导出。
- **应用分类**：实用工具（或 系统工具）
- **应用图标**：上传仓库中的 `store_assets/app_icon_1024.png`（1024×1024 24位不透明 PNG）。
- **应用截图**：上传第 2 节在 Mate 90 Pro 上截取的 3–5 张实机界面图。

### 3. 隐私声明与隐私标签（重点，防驳回）
- **隐私声明（推荐方式）**：优先在 HarmonyOS 开发者中心启用 **「标准化隐私声明托管服务」**（在线勾选位置信息并生成官方托管链接，零 404 且审核更快）。
  - 备用自建公开链接（已开启 GitHub Pages）：`https://antigeneeal394.github.io/SignalDetection/privacy_policy.html`
- **隐私标签信息录入（⚠️ 必须与实际权限一致）**：
  - 华为审核将应用本地读取位置权限判定为收集位置信息，**切勿勾选「否（未收集）」**。
  - 应选择 **「是（收集数据）」**，在 **位置信息** 中勾选 **「其他大致位置信息」** 与 **「其他精确位置信息」**：
    - 使用目的勾选：**应用功能**
    - 是否关联用户身份：**否**
    - 是否用于追踪：**否**
- **权限申请理由（如审核页要求补充说明）**：
  - `ohos.permission.APPROXIMATELY_LOCATION` / `ohos.permission.LOCATION`：仅在用户主动授权后，于设备本地离线读取大致位置信息与精确位置信息，用于展示 GNSS 卫星星空图、经纬度坐标、NMEA 原始报文及扫描周边 WiFi 信道占用情况，数据绝不上传。

### 4. 关于工信部 APP 备案（ICP 备案）说明
- 根据工信部及华为应用市场规则，**纯本地运行、无需联网（未申请 `INTERNET` 权限且无后端域名/服务器）的单机工具应用无需办理工信部 APP 备案**。在 AGC 提交页面若遇到备案选项，按页面指引选择**“单机/无需联网应用”**（或提交纯离线无联网权限说明）即可。

### 5. 提交审核
- 核对所有必填项无红色提示后点击 **「提交审核」**。
- 通常 1–3 个工作日内完成审核（可在 AGC 控制台随时查看审核进度与反馈意见）。
