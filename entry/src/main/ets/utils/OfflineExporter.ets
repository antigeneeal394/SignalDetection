import { pasteboard } from '@kit.BasicServicesKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import {
  AppSettings,
  BatteryInfoData,
  ConnectedWifiInfo,
  DeviceTabState,
  HardwareInfo,
  LocationTabState,
  NeighborCellInfo,
  ServingCellInfo,
  SimSlotState,
  SystemInfoData,
  WifiAccessPoint,
  WifiTabState
} from '../model/SignalModels';
import { SignalConverters } from './SignalConverters';

export interface ExportResult {
  success: boolean;
  message: string;
}

/**
 * Pure offline text diagnostic report builder & exporter (Pasteboard, local sandbox, DocumentViewPicker).
 */
export class OfflineExporter {
  static buildFullTextReport(
    simSlots: SimSlotState[],
    wifi: WifiTabState,
    location: LocationTabState,
    device: DeviceTabState,
    settings: AppSettings
  ): string {
    const privacy: boolean = settings.privacyMaskEnabled;
    const lines: string[] = [];

    lines.push('========================================');
    lines.push('      清讯信号 · 鸿蒙离线检测诊断报告');
    lines.push('========================================');
    lines.push(`生成时间: ${SignalConverters.formatDateTime(Date.now())}`);
    lines.push(`数据模式: ${settings.demoMode ? '离线演示数据' : '本机硬件实时采集（纯离线）'}`);
    lines.push(`隐私遮罩: ${privacy ? '已开启（敏感信息已脱敏）' : '未开启'}`);
    lines.push('');

    lines.push('【一、蜂窝移动网络信号】');
    for (let i = 0; i < simSlots.length; i++) {
      const slot: SimSlotState = simSlots[i];
      lines.push(`▶ 卡槽 ${slot.slotIndex + 1}: ${slot.carrierName} (MCC=${slot.mcc}, MNC=${slot.mnc})`);
      if (slot.hasSim) {
        const cell: ServingCellInfo = slot.servingCell;
        lines.push(`  数据网: ${cell.dataNetworkType} | 小区类型: ${cell.cellType} | 注册状态: ${slot.regStateLabel}`);
        lines.push(
          `  频段: ${cell.band} | 频点: ${cell.arfcn !== null ? cell.arfcn.toString() : '-'} | ` +
          `PCI: ${cell.pci !== null ? cell.pci.toString() : '-'} | ` +
          `TAC: ${SignalConverters.maskIfPrivate(cell.tac !== null ? cell.tac.toString() : '-', privacy)}`
        );
        lines.push(
          `  信号强度: RSRP=${cell.rsrp !== null ? `${cell.rsrp} dBm` : '-'} (${SignalConverters.qualityLabel(SignalConverters.gradeRsrp(cell.rsrp))}), ` +
          `RSRQ=${cell.rsrq !== null ? `${cell.rsrq} dB` : '-'}, ` +
          `SINR=${cell.sinr !== null ? `${cell.sinr.toFixed(1)} dB` : '-'}`
        );
        lines.push(`  邻小区数量: ${slot.neighborCells.length}`);
        const maxNc: number = Math.min(12, slot.neighborCells.length);
        for (let n = 0; n < maxNc; n++) {
          const nc: NeighborCellInfo = slot.neighborCells[n];
          lines.push(
            `    #${n + 1} [${nc.band}] ARFCN=${nc.arfcn !== null ? nc.arfcn.toString() : '-'} ` +
            `PCI=${nc.pci !== null ? nc.pci.toString() : '-'} ` +
            `RSRP=${nc.rsrp !== null ? nc.rsrp.toString() : '-'} ` +
            `RSRQ=${nc.rsrq !== null ? nc.rsrq.toString() : '-'}`
          );
        }
      } else {
        lines.push('  状态: 未检测到 SIM 卡');
      }
      lines.push('');
    }

    lines.push('【二、WiFi 无线信号】');
    const w: ConnectedWifiInfo = wifi.connected;
    if (w.isConnected) {
      lines.push(`  已连接 SSID: ${SignalConverters.maskIfPrivate(w.ssid, privacy, 3)}`);
      lines.push(`  信号强度: ${w.rssi !== null ? `${w.rssi} dBm` : '-'} (${SignalConverters.qualityLabel(SignalConverters.gradeWifiRssi(w.rssi))})`);
      lines.push(`  速率: ${w.linkSpeedMbps !== null ? `${w.linkSpeedMbps} Mbps` : '-'} | 频率: ${w.frequencyMhz !== null ? `${w.frequencyMhz} MHz` : '-'} | 信道: ${w.channel !== null ? w.channel.toString() : '-'}`);
      lines.push(`  标准: ${w.wifiStandardName} | 加密: ${w.securityType}`);
      lines.push(`  本机 IPv4: ${SignalConverters.maskIfPrivate(w.ipv4Address, privacy)} | 网关: ${SignalConverters.maskIfPrivate(w.gatewayIp, privacy)}`);
      lines.push(`  路由 MAC: ${SignalConverters.maskIfPrivate(w.bssid, privacy)} | DNS: ${SignalConverters.maskIfPrivate(w.dnsServers, privacy)}`);
      lines.push(`  子网掩码: ${w.subnetMask}`);
    } else {
      lines.push('  当前未连接 WiFi');
    }
    lines.push(`  周边热点总数: ${wifi.scanResults.length}`);
    const maxAp: number = Math.min(15, wifi.scanResults.length);
    for (let i = 0; i < maxAp; i++) {
      const ap: WifiAccessPoint = wifi.scanResults[i];
      const name: string = ap.ssid.trim().length > 0 ? SignalConverters.maskIfPrivate(ap.ssid, privacy, 3) : '<隐藏网络>';
      lines.push(
        `    #${i + 1} ${name} | ${SignalConverters.maskIfPrivate(ap.bssid, privacy)} | ${ap.rssi} dBm | ` +
        `${ap.frequencyMhz} MHz (CH ${ap.channel}, ${ap.bandwidthMhz}MHz, WiFi ${ap.wifiStandard})`
      );
    }
    lines.push('');

    lines.push('【三、位置与 GNSS 卫星】');
    let usedCount: number = 0;
    for (let i = 0; i < location.satellites.length; i++) {
      if (location.satellites[i].usedInFix) {
        usedCount++;
      }
    }
    lines.push(`  坐标系: ${location.coordinateType} | 定位方式: ${location.provider}`);
    lines.push(`  经度: ${SignalConverters.maskCoordinate(location.longitude, privacy)} | 纬度: ${SignalConverters.maskCoordinate(location.latitude, privacy)}`);
    lines.push(`  精度: ${location.accuracyMeters !== null ? `${location.accuracyMeters.toFixed(1)} m` : '-'} | 高度: ${location.altitudeMeters !== null ? `${location.altitudeMeters.toFixed(1)} m` : '-'}`);
    lines.push(`  方位: ${SignalConverters.bearingToCompass(location.bearingDeg)} | 硬件: ${location.gnssHardware}`);
    lines.push(`  卫星统计: 参与定位 ${usedCount} / 可见 ${location.satellites.length}`);
    lines.push('');

    lines.push('【四、设备与系统信息】');
    const hw: HardwareInfo = device.hardware;
    const bat: BatteryInfoData = device.battery;
    const sys: SystemInfoData = device.system;
    lines.push(`  机型: ${hw.brand} ${hw.marketName} (${hw.model})`);
    lines.push(`  硬件: ${hw.hardwareModel} | ABI: ${hw.abiList}`);
    lines.push(`  屏幕: ${hw.screenSizeInches} | ${hw.screenResolution} | ${hw.screenDensityDpi} | ${hw.maxRefreshRateHz}`);
    lines.push(`  存储: ${hw.storageUsedGb.toFixed(2)} / ${hw.storageTotalGb.toFixed(2)} GB`);
    lines.push(`  电池: ${bat.levelPercent.toFixed(0)}% (${bat.status}, ${bat.health}, ${bat.voltageVolts.toFixed(2)} V, ${bat.temperatureCelsius.toFixed(1)} °C)`);
    lines.push(`  系统: ${sys.distributionOSName} ${sys.distributionOSVersion} (API ${sys.sdkApiVersion}) | ${sys.osFullName}`);

    return lines.join('\n');
  }

  static async copyToPasteboard(text: string): Promise<ExportResult> {
    try {
      const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      const sysBoard: pasteboard.SystemPasteboard = pasteboard.getSystemPasteboard();
      await sysBoard.setData(data);
      return { success: true, message: '已复制到系统剪贴板' };
    } catch (_err) {
      return { success: false, message: '复制剪贴板失败' };
    }
  }

  static buildFileName(): string {
    const d: Date = new Date();
    const pad = (n: number): string => n.toString().padStart(2, '0');
    return `SignalClear_${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}_${pad(d.getHours())}${pad(d.getMinutes())}${pad(d.getSeconds())}.txt`;
  }

  static saveToSandbox(filesDir: string, text: string): ExportResult {
    try {
      const fileName: string = OfflineExporter.buildFileName();
      const filePath: string = `${filesDir}/${fileName}`;
      const f: fileIo.File = fileIo.openSync(filePath, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(f.fd, text);
      fileIo.closeSync(f.fd);
      return { success: true, message: `已保存至应用目录: ${fileName}` };
    } catch (_err) {
      return { success: false, message: '保存本地文件失败' };
    }
  }

  static async saveWithPicker(context: common.UIAbilityContext, text: string): Promise<ExportResult> {
    try {
      const saveOptions: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [OfflineExporter.buildFileName()];
      saveOptions.fileSuffixChoices = ['.txt'];
      const docPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const uris: Array<string> = await docPicker.save(saveOptions);
      if (uris.length === 0) {
        return { success: false, message: '已取消保存' };
      }
      const targetUri: string = uris[0];
      const f: fileIo.File = fileIo.openSync(targetUri, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(f.fd, text);
      fileIo.closeSync(f.fd);
      return { success: true, message: '离线检测报告 TXT 保存成功' };
    } catch (_err) {
      const fallback: ExportResult = OfflineExporter.saveToSandbox(context.filesDir, text);
      if (fallback.success) {
        return fallback;
      }
      return { success: false, message: '文件导出失败，请尝试复制文本' };
    }
  }
}
