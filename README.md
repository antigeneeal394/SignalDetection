# 清讯信号 (SignalClear) — 鸿蒙原生离线手机信号检测软件

一款**纯离线、零联网权限**的 HarmonyOS NEXT 原生信号与硬件诊断应用（ArkTS + ArkUI Stage 模型），适配 **DevEco Studio 5.0 / 6.0 / 26.0+**，采用清新薄荷青 + 纯白通透卡片排版，支持 **跟随系统 / 浅色 / 深色** 外观切换。

## 核心功能模块

1. **蜂窝信号（双卡槽 1 / 2）**
   - 双卡运营商识别（移动 / 联通 / 电信 / 广电）、MCC / MNC、主数据卡与漫游状态、注册状态、5G SA/NSA 与 CA 状态
   - 服务小区参数卡片（数据网、小区类型、频段/频点/PCI/TAC/CI/组网状态及鸿蒙公共 API 说明）
   - RSRP / RSRQ / SINR 实时趋势曲线（最近 30 次采样，附 **最低 · 平均 · 最高** 统计；点击切换曲线 + 内置离线指标参考指南；未开放的 RSRQ/SINR 字段显示为 `-`）
   - 邻小区强度分级列表 + **当前状态导出（离线文本）**（系统文档选择器保存 TXT / 剪贴板复制）

2. **WiFi 信号与信道分析**
   - 已连接 WiFi 拓扑视图（本机 IPv4/IPv6 ⇄ SSID / 速率 / 频率 / 信道 / FSPL 估算距离 ⇄ 路由 Wi-Fi 标准 / 网关 / BSSID / 加密）+ 本地 DNS / 子网掩码 / 频宽 + 实时 RSSI 曲线（最近 30 次采样，附 **最低 · 平均 · 最高** 统计）
   - 2.4G / 5G / 6G / 全部信道占用曲线图（同信道热点聚类防重叠徽章 + **2.4G / 5G / 6G 信道拥挤度评分条 0–100 分**）
   - 周边热点列表（与当前频段筛选同步，支持 **SSID / MAC / 信道关键词搜索**、`AP` 同名聚合 / `MAC` 逐条切换与 FSPL 估算距离）

3. **位置与 GNSS 卫星定位**
   - 离线 WGS-84 经纬度、精度、高度、方位罗盘、速度、**定位模式（2D / 3D）、首次定位耗时（TTFF）、HDOP / PDOP** 与一键复制坐标
   - 实时 **NMEA-0183 原始报文**弹窗查看器（校验和验证解析 `$xxGSA` / `$xxGGA`，支持复制 / 清空）
   - **卫星星空图 / C/N0 信噪比柱状图**一键切换（GPS / 北斗 BDS / GLONASS / Galileo / QZSS / SBAS 星座统计与参与定位高亮）+ 卫星详细列表（**L1 / L5 / B1I / B1C / B2a / B2b / E1 / E5a / E5b / G1 / G2 / G3 频段标签**与全部 / 已使用筛选）

4. **设备硬件、电池与系统**
   - 机型与硬件型号、机身存储可视化进度条、ABI、屏幕尺寸 / 分辨率 / DPI / 刷新率
   - 电池电量、充放电状态、电压、温度、实时电流与健康度
   - HarmonyOS 发行版本、SDK API 版本、安全补丁与完整系统版本信息

5. **离线安全与实用工具**
   - **纯离线声明**：`entry/src/main/module.json5` 未申请 `ohos.permission.INTERNET`
   - **隐私同意与撤回**：首次启动隐私同意弹窗；设置页可随时查看声明或点击「撤回同意并退出」
   - **隐私遮罩（隐）**：一键脱敏经纬度、IP、MAC 与小区编号，方便安全截图
   - **锁定刷新（锁）**：一键暂停实时刷新定格页面

## 在 DevEco Studio 中打开与运行

1. 使用 **DevEco Studio** 直接选择仓库根目录 `SignalDetection` 打开即可自动识别工程（`build-profile.json5` + `oh-package.json5` + `hvigorfile.ts`）。
2. 如 IDE 提示同步（Sync），点击 **Sync Now** 即可（无第三方外网依赖，离线可同步）。
3. 真机运行：在 `File -> Project Structure -> Signing Configs` 配置签名后点击 ▶ 运行，即可在鸿蒙真机上实时采集蜂窝、WiFi、GNSS 与设备硬件数据。

## 自动化测试与上架文档

- **本地自动化测试与合规门禁**（零外部依赖，Node.js ≥ 22，覆盖单元测试、合规检查、采集器 Mock 运行态、UI 层级与 Z-order、`Index` 页面状态机逻辑与 Canvas 绘图回归）：
  ```bash
  node scripts/run_all_tests.mjs
  ```
- **隐私政策文档与托管网页**：[docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md) / [docs/privacy_policy.html](docs/privacy_policy.html)（GitHub Pages 在线访问：[https://antigeneeal394.github.io/SignalDetection/privacy_policy.html](https://antigeneeal394.github.io/SignalDetection/privacy_policy.html)）
- **华为应用市场（AppGallery Connect）正式打包与上架指南**：[docs/RELEASE_AND_APPGALLERY_GUIDE.md](docs/RELEASE_AND_APPGALLERY_GUIDE.md)
- **应用市场 1024×1024 商店图标素材**：`store_assets/app_icon_1024.png`（另附 512×512：`store_assets/app_icon_512.png`）

